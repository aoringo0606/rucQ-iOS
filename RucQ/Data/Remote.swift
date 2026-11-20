import Foundation
import Observation
import os

private let log = Logger(subsystem: "jp.trap.rucq", category: "remote")

enum TTL: Equatable {
    case seconds(TimeInterval)
    case always

    static let short = TTL.seconds(30)
    static let medium = TTL.seconds(300)
}

final class ResponseCache: @unchecked Sendable {
    static let shared = ResponseCache()

    private struct Entry: Codable { let fetchedAt: Date; let data: Data }
    private let dir: URL
    private let lock = NSLock()

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = base.appending(path: "responses", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func file(_ key: String) -> URL {
        let safe = key.replacingOccurrences(of: "/", with: "_")
        return dir.appending(path: safe + ".json")
    }

    func read(_ key: String) -> (Data, Date)? {
        lock.lock(); defer { lock.unlock() }
        guard let raw = try? Data(contentsOf: file(key)),
              let e = try? JSONDecoder().decode(Entry.self, from: raw) else { return nil }
        return (e.data, e.fetchedAt)
    }

    func write(_ key: String, data: Data, fetchedAt: Date) {
        lock.lock(); defer { lock.unlock() }
        if let raw = try? JSONEncoder().encode(Entry(fetchedAt: fetchedAt, data: data)) {
            try? raw.write(to: file(key), options: .atomic)
        }
    }
}

@MainActor @Observable
final class Remote<T: Codable & Sendable> {
    enum Phase: Equatable { case idle, loading, failed }

    let key: String
    let ttl: TTL
    private let fetcher: () async throws(APIError) -> T

    private(set) var value: T?
    private(set) var fetchedAt: Date?
    private(set) var phase: Phase = .idle
    private(set) var lastFetchFailed = false
    private var inFlight: Task<Void, Never>?
    @ObservationIgnored private var writeVersion = 0

    init(key: String, ttl: TTL, fetch: @escaping () async throws(APIError) -> T) {
        self.key = key
        self.ttl = ttl
        fetcher = fetch
        restore()
    }

    private func restore() {
        if let (data, at) = ResponseCache.shared.read(key), let v = try? JSON.decoder.decode(T.self, from: data) {
            value = v
            fetchedAt = at
        }
    }

    var isExpired: Bool {
        guard let fetchedAt else { return true }
        switch ttl {
        case let .seconds(s): return Date.now.timeIntervalSince(fetchedAt) >= s
        case .always: return true
        }
    }

    func load(force: Bool = false, campEnded: Bool = false) async {
        let shouldFetch: Bool
        if force {
            shouldFetch = true
        } else if campEnded {
            shouldFetch = value == nil
        } else {
            shouldFetch = isExpired
        }
        guard shouldFetch else { return }
        await refresh()
    }

    func refresh() async {
        if let inFlight { await inFlight.value; return }
        let task = Task { await performFetch() }
        inFlight = task
        await task.value
        inFlight = nil
    }

    private func performFetch() async {
        phase = .loading
        let version = writeVersion
        do {
            let v = try await fetcher()
            if version == writeVersion { store(v, fetchedAt: .now) } else { log.debug("discard \(self.key)") }
            lastFetchFailed = false
            phase = .idle
        } catch {
            log.debug("fetch failed \(self.key) \(String(describing: error))")
            lastFetchFailed = true
            phase = .failed
            if error == .authExpired { Session.shared.requireLogin() }
        }
    }

    func set(_ v: T, fetchedAt at: Date = .now) {
        writeVersion += 1
        store(v, fetchedAt: at)
    }

    private func store(_ v: T, fetchedAt at: Date) {
        value = v
        fetchedAt = at
        if let data = try? JSON.encoder.encode(v) {
            ResponseCache.shared.write(key, data: data, fetchedAt: at)
        }
    }

    func update(_ transform: (inout T) -> Void) {
        guard var v = value else { return }
        transform(&v)
        set(v, fetchedAt: fetchedAt ?? .now)
    }

    var showsRetry: Bool { value == nil && phase == .failed }
    var showsStale: Bool { value != nil && lastFetchFailed }
}
