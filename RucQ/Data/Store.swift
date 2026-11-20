import Foundation
import Observation

struct MeState: Codable, Hashable, Sendable {
    let registered: Bool
    let dashboard: Dashboard?
}

@MainActor @Observable
final class Store {
    static let shared = Store()

    let camps: Remote<[Camp]>
    @ObservationIgnored private var registry: [String: AnyObject] = [:]

    init() {
        camps = Remote(key: "camps", ttl: .medium) { () async throws(APIError) -> [Camp] in
            try await APIClient.shared.get("/api/camps", as: [Camp].self).0
        }
    }

    var publishedCamps: [Camp] {
        (camps.value ?? []).filter { !$0.isDraft }.sorted { $0.startDate > $1.startDate }
    }

    var latestCamp: Camp? { publishedCamps.first }

    private func remote<T: Codable & Sendable>(_ key: String, _ ttl: TTL, _ fetch: @escaping () async throws(APIError) -> T) -> Remote<T> {
        if let r = registry[key] as? Remote<T> { return r }
        let r = Remote(key: key, ttl: ttl, fetch: fetch)
        registry[key] = r
        return r
    }

    private func get<T: Decodable & Sendable>(_ path: String) -> () async throws(APIError) -> T {
        { () async throws(APIError) -> T in try await APIClient.shared.get(path, as: T.self).0 }
    }

    func me(_ campId: Int) -> Remote<MeState> {
        remote("camp-\(campId)-me", .medium) { () async throws(APIError) -> MeState in
            do throws(APIError) {
                let (d, _) = try await APIClient.shared.get("/api/camps/\(campId)/me", as: Dashboard.self)
                return MeState(registered: true, dashboard: d)
            } catch {
                if error.status == 404 { return MeState(registered: false, dashboard: nil) }
                throw error
            }
        }
    }

    func events(_ campId: Int) -> Remote<[CampEvent]> {
        remote("camp-\(campId)-events", .medium, get("/api/camps/\(campId)/events"))
    }

    func participants(_ campId: Int) -> Remote<[User]> {
        remote("camp-\(campId)-participants", .medium, get("/api/camps/\(campId)/participants"))
    }

    func questionGroups(_ campId: Int) -> Remote<[QuestionGroup]> {
        remote("camp-\(campId)-question-groups", .medium, get("/api/camps/\(campId)/question-groups"))
    }

    func myAnswers(_ groupId: Int) -> Remote<[Answer]> {
        remote("me-question-group-\(groupId)-answers", .medium, get("/api/me/question-groups/\(groupId)/answers"))
    }

    func questionAnswers(_ questionId: Int) -> Remote<[Answer]> {
        remote("question-\(questionId)-answers", .always, get("/api/questions/\(questionId)/answers"))
    }

    func roomGroups(_ campId: Int) -> Remote<[RoomGroup]> {
        remote("camp-\(campId)-room-groups", .short, get("/api/camps/\(campId)/room-groups"))
    }

    func statusLogs(_ roomId: Int) -> Remote<[RoomStatusLog]> {
        remote("room-\(roomId)-status-logs", .always, get("/api/rooms/\(roomId)/status-logs"))
    }

    func activities(_ campId: Int) -> Remote<[Activity]> {
        remote("camp-\(campId)-activities", .short, get("/api/camps/\(campId)/activities"))
    }

    func rollCalls(_ campId: Int) -> Remote<[RollCall]> {
        remote("camp-\(campId)-roll-calls", .short, get("/api/camps/\(campId)/roll-calls"))
    }

    func reactions(_ rollCallId: Int) -> Remote<[RollCallReaction]> {
        remote("roll-call-\(rollCallId)-reactions", .always, get("/api/roll-calls/\(rollCallId)/reactions"))
    }

    func isOperable(_ camp: Camp) -> Bool {
        guard latestCamp?.id == camp.id, !camp.isEnded() else { return false }
        return me(camp.id).value?.registered == true
    }

    func prefetch() async {
        guard let camp = latestCamp, !camp.isEnded() else { return }
        async let a: Void = me(camp.id).load()
        async let b: Void = roomGroups(camp.id).load()
        async let c: Void = rollCalls(camp.id).load()
        async let d: Void = events(camp.id).load()
        async let e: Void = activities(camp.id).load()
        _ = await (a, b, c, d, e)
    }
}
