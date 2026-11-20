import Foundation

enum APIError: Error, Equatable {
    case authExpired
    case http(Int, String)
    case offline
    case unknownDelivery
    case decoding(String)

    var status: Int? { if case let .http(s, _) = self { s } else { nil } }
}

private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        nil
    }
}

final class APIClient: Sendable {
    static let shared = APIClient()

    let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = .shared
        config.httpShouldSetCookies = true
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }

    func url(_ path: String) -> URL {
        AppConfig.baseURL.appending(path: path)
    }

    func send(_ method: String, _ path: String, body: Data? = nil) async throws(APIError) -> (Data, Int) {
        var req = URLRequest(url: url(path))
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch let e as URLError {
            switch e.code {
            case .notConnectedToInternet, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed,
                 .internationalRoamingOff, .dataNotAllowed, .cancelled:
                throw .offline
            default:
                throw method == "GET" ? .offline : .unknownDelivery
            }
        } catch {
            throw method == "GET" ? .offline : .unknownDelivery
        }
        guard let http = response as? HTTPURLResponse else { throw .unknownDelivery }
        let status = http.statusCode
        if (300..<400).contains(status) || status == 401 { throw .authExpired }
        if !(200..<300).contains(status) {
            let message = (try? JSONDecoder().decode([String: String].self, from: data))?["message"] ?? ""
            throw .http(status, message)
        }
        if status != 204, !data.isEmpty {
            let type = http.value(forHTTPHeaderField: "Content-Type") ?? ""
            if !type.contains("json") { throw .authExpired }
        }
        return (data, status)
    }

    func get<T: Decodable>(_ path: String, as: T.Type = T.self) async throws(APIError) -> (T, Data) {
        let (data, _) = try await send("GET", path)
        do {
            return (try JSON.decoder.decode(T.self, from: data), data)
        } catch {
            throw .decoding(String(describing: error))
        }
    }

    func json<T: Decodable, B: Encodable>(_ method: String, _ path: String, body: B, as: T.Type = T.self) async throws(APIError) -> T {
        let bodyData: Data
        do { bodyData = try JSON.encoder.encode(body) } catch { throw .decoding("encode") }
        let (data, _) = try await send(method, path, body: bodyData)
        do { return try JSON.decoder.decode(T.self, from: data) } catch { throw .decoding(String(describing: error)) }
    }

    func noContent<B: Encodable>(_ method: String, _ path: String, body: B?) async throws(APIError) {
        var bodyData: Data?
        if let body {
            do { bodyData = try JSON.encoder.encode(body) } catch { throw .decoding("encode") }
        }
        _ = try await send(method, path, body: bodyData)
    }

    func noContent(_ method: String, _ path: String) async throws(APIError) {
        _ = try await send(method, path, body: nil)
    }
}
