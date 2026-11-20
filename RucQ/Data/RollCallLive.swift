import Foundation
import Observation
import os

private let log = Logger(subsystem: "jp.trap.rucq", category: "rollcall")

@MainActor @Observable
final class RollCallLive {
    let rollCallId: Int
    let remote: Remote<[RollCallReaction]>

    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var sleeper: Task<Void, Error>?
    @ObservationIgnored private var networkToken: UUID?
    @ObservationIgnored private var buffering = true
    @ObservationIgnored private var buffer: [RollCallReactionEvent] = []

    init(rollCallId: Int) {
        self.rollCallId = rollCallId
        remote = Store.shared.reactions(rollCallId)
    }

    var reactions: [RollCallReaction] { remote.value ?? [] }

    func start(campEnded: Bool) {
        if campEnded {
            Task { await remote.load(campEnded: true) }
            return
        }
        if loop != nil { wake(); return }
        networkToken = NetworkMonitor.shared.observe { [weak self] online in
            if online { self?.wake() }
        }
        loop = Task { await runLoop() }
    }

    func stop() {
        loop?.cancel()
        loop = nil
        sleeper?.cancel()
        if let networkToken { NetworkMonitor.shared.remove(networkToken) }
        networkToken = nil
    }

    private func wake() { sleeper?.cancel() }

    private func sleep(_ seconds: Double) async {
        let t = Task { try await Task.sleep(for: .seconds(seconds)) }
        sleeper = t
        _ = try? await t.value
        if sleeper == t { sleeper = nil }
    }

    private func runLoop() async {
        var failures = 0
        while !Task.isCancelled {
            if !NetworkMonitor.shared.isOnline {
                await sleep(3600)
                failures = 0
                continue
            }
            if failures >= 3 {
                let until = Date.now.addingTimeInterval(60)
                while Date.now < until, !Task.isCancelled, NetworkMonitor.shared.isOnline {
                    await remote.refresh()
                    await sleep(15)
                }
                if Task.isCancelled { return }
                failures = 2
            }
            log.debug("connect failures=\(failures)")
            let becameLive = await runStream()
            if Task.isCancelled { return }
            failures = becameLive ? 1 : failures + 1
            if failures < 3 {
                await sleep(min(pow(2, Double(failures - 1)), 30))
            }
        }
    }

    private func runStream() async -> Bool {
        let client = SSEClient(url: APIClient.shared.url("/api/roll-calls/\(rollCallId)/reactions/stream"))
        let events = client.stream()
        buffering = true
        buffer = []
        let clock = StreamClock()
        let (openStream, openSignal) = AsyncStream<Int>.makeStream()
        let reader = Task { [weak self] () -> Void in
            do {
                for try await ev in events {
                    switch ev {
                    case let .open(status):
                        openSignal.yield(status)
                        openSignal.finish()
                    case let .line(line):
                        clock.touch(ping: line.hasPrefix(":"))
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        guard let data = payload.data(using: .utf8),
                              let ev = try? JSON.decoder.decode(RollCallReactionEvent.self, from: data) else { continue }
                        self?.receive(ev)
                    }
                }
            } catch {
                log.debug("stream error \(String(describing: error))")
            }
            openSignal.finish()
        }
        defer {
            reader.cancel()
        }
        var status: Int?
        for await s in openStream { status = s }
        guard let status, status == 200 else {
            if let status, status == 401 || (300..<400).contains(status) { Session.shared.requireLogin() }
            return false
        }
        await remote.refresh()
        guard remote.phase != .failed, !Task.isCancelled else { return false }
        buffering = false
        let pending = buffer
        buffer = []
        for ev in pending { apply(ev) }
        log.debug("live count=\(self.remote.value?.count ?? -1)")

        let watchdog = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if clock.isStale { break }
            }
        }
        await withTaskCancellationHandler {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await reader.value }
                group.addTask { await watchdog.value }
                await group.next()
                reader.cancel()
                watchdog.cancel()
            }
        } onCancel: {
            reader.cancel()
            watchdog.cancel()
        }
        return true
    }

    private func receive(_ ev: RollCallReactionEvent) {
        if buffering { buffer.append(ev) } else { apply(ev) }
    }

    private func apply(_ ev: RollCallReactionEvent) {
        if remote.value == nil { remote.set([]) }
        remote.update { list in
            switch ev.type {
            case .created:
                let entry = RollCallReaction(id: ev.id, userId: ev.userId, content: ev.content ?? "")
                if let i = list.firstIndex(where: { $0.userId == ev.userId }) { list[i] = entry } else { list.append(entry) }
            case .updated:
                if let i = list.firstIndex(where: { $0.id == ev.id }) {
                    list[i] = RollCallReaction(id: ev.id, userId: ev.userId, content: ev.content ?? "")
                }
            case .deleted:
                list.removeAll { $0.id == ev.id }
            }
        }
    }
}

private final class StreamClock: @unchecked Sendable {
    private let lock = NSLock()
    private var last = Date.now
    private var sawPing = false

    func touch(ping: Bool) {
        lock.lock(); defer { lock.unlock() }
        last = .now
        if ping { sawPing = true }
    }

    var isStale: Bool {
        lock.lock(); defer { lock.unlock() }
        return sawPing && Date.now.timeIntervalSince(last) > 45
    }
}
