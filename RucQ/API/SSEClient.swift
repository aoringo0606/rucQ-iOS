import Foundation
import Network

enum SSEEvent: Sendable {
    case open(status: Int)
    case line(String)
}

final class SSEClient: @unchecked Sendable {
    private let url: URL
    private let queue = DispatchQueue(label: "rucq.sse")

    init(url: URL) { self.url = url }

    func stream() -> AsyncThrowingStream<SSEEvent, Error> {
        AsyncThrowingStream { continuation in start(continuation) }
    }

    private func start(_ continuation: AsyncThrowingStream<SSEEvent, Error>.Continuation) {
        guard let host = url.host else { continuation.finish(throwing: URLError(.badURL)); return }
        let tls = url.scheme == "https"
        let port = url.port ?? (tls ? 443 : 80)
        let conn = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(integerLiteral: UInt16(port)),
                                using: tls ? .tls : .tcp)
        continuation.onTermination = { _ in conn.cancel() }
        let parser = Parser(continuation: continuation)

        conn.stateUpdateHandler = { state in
            switch state {
            case .failed(let e), .waiting(let e): continuation.finish(throwing: e)
            case .cancelled: continuation.finish()
            default: break
            }
        }
        conn.viabilityUpdateHandler = { viable in
            if !viable { continuation.finish(throwing: URLError(.networkConnectionLost)) }
        }
        conn.betterPathUpdateHandler = { better in
            if better { continuation.finish(throwing: URLError(.networkConnectionLost)) }
        }
        conn.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 20) {
            if !parser.headersDone { continuation.finish(throwing: URLError(.timedOut)) }
        }

        var path = url.path(percentEncoded: true)
        if path.isEmpty { path = "/" }
        if let q = url.query(percentEncoded: true) { path += "?\(q)" }
        var request = "GET \(path) HTTP/1.1\r\n"
        request += "Host: \(host)\(url.port.map { ":\($0)" } ?? "")\r\n"
        request += "Accept: text/event-stream\r\nCache-Control: no-cache\r\nConnection: keep-alive\r\n"
        if let cookies = HTTPCookieStorage.shared.cookies(for: url), !cookies.isEmpty {
            request += "Cookie: \(cookies.map { "\($0.name)=\($0.value)" }.joined(separator: "; "))\r\n"
        }
        request += "\r\n"
        conn.send(content: Data(request.utf8), completion: .contentProcessed { error in
            if let error { continuation.finish(throwing: error) }
        })

        func receive() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
                if let data, !data.isEmpty { parser.feed(data) }
                if let error { continuation.finish(throwing: error); return }
                if isComplete { continuation.finish(); return }
                receive()
            }
        }
        receive()
    }

    private final class Parser {
        let continuation: AsyncThrowingStream<SSEEvent, Error>.Continuation
        private var buffer = Data()
        private(set) var headersDone = false
        private var chunked = false
        private var lineBuffer = Data()

        init(continuation: AsyncThrowingStream<SSEEvent, Error>.Continuation) { self.continuation = continuation }

        func feed(_ data: Data) {
            buffer.append(data)
            if !headersDone {
                guard let r = buffer.range(of: Data("\r\n\r\n".utf8)) else { return }
                let head = String(decoding: buffer[..<r.lowerBound], as: UTF8.self)
                buffer.removeSubrange(..<r.upperBound)
                headersDone = true
                let lines = head.components(separatedBy: "\r\n")
                let status = lines.first.flatMap { Int($0.split(separator: " ").dropFirst().first ?? "") } ?? 0
                chunked = lines.contains { $0.lowercased().hasPrefix("transfer-encoding:") && $0.lowercased().contains("chunked") }
                continuation.yield(.open(status: status))
            }
            if chunked { decodeChunks() } else { emit(buffer); buffer.removeAll() }
        }

        private enum ChunkState { case size, data(Int), crlf }
        private var chunkState = ChunkState.size

        private func decodeChunks() {
            while true {
                switch chunkState {
                case .size:
                    guard let r = buffer.range(of: Data("\r\n".utf8)) else { return }
                    let sizeLine = String(decoding: buffer[..<r.lowerBound], as: UTF8.self)
                    buffer.removeSubrange(..<r.upperBound)
                    let size = Int(sizeLine.split(separator: ";").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? "", radix: 16) ?? 0
                    if size == 0 { continuation.finish(); return }
                    chunkState = .data(size)
                case let .data(remaining):
                    if buffer.isEmpty { return }
                    let n = min(remaining, buffer.count)
                    emit(Data(buffer.prefix(n)))
                    buffer.removeFirst(n)
                    chunkState = remaining - n > 0 ? .data(remaining - n) : .crlf
                case .crlf:
                    guard buffer.count >= 2 else { return }
                    buffer.removeFirst(2)
                    chunkState = .size
                }
            }
        }

        private func emit(_ data: Data) {
            lineBuffer.append(data)
            while let nl = lineBuffer.firstIndex(of: 0x0A) {
                var lineData = lineBuffer[lineBuffer.startIndex..<nl]
                if lineData.last == 0x0D { lineData = lineData.dropLast() }
                lineBuffer.removeSubrange(lineBuffer.startIndex...nl)
                continuation.yield(.line(String(decoding: lineData, as: UTF8.self)))
            }
        }
    }
}
