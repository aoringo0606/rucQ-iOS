import Foundation
import Observation

enum PendingOp: Codable, Hashable, Sendable {
    case roomStatus(campId: Int, roomId: Int, status: RoomStatus)
    case reaction(campId: Int, rollCallId: Int, content: String)
    case answers(campId: Int, groupId: Int, answers: [AnswerRequest])
    case registration(campId: Int, register: Bool)

    var target: String {
        switch self {
        case let .roomStatus(_, roomId, _): "room-\(roomId)"
        case let .reaction(_, rollCallId, _): "reaction-\(rollCallId)"
        case let .answers(_, groupId, _): "answers-\(groupId)"
        case let .registration(campId, _): "registration-\(campId)"
        }
    }
}

struct QueueItem: Codable, Hashable, Sendable {
    var op: PendingOp
    var attempts = 0
    var mismatches = 0
    var notBefore: Date = .distantPast
}

@MainActor @Observable
final class SendQueue {
    static let shared = SendQueue()

    private(set) var items: [QueueItem] = []
    var failureMessage: String?

    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var sleeper: Task<Void, Error>?
    @ObservationIgnored private let storeKey = "rucq.sendQueue"
    private var store: Store { .shared }

    init() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let saved = try? JSONDecoder().decode([QueueItem].self, from: data) {
            items = saved
        }
        NetworkMonitor.shared.observe { [weak self] online in
            guard online, let self else { return }
            self.sleeper?.cancel()
            self.kick()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }

    func pendingRoomStatus(_ roomId: Int) -> RoomStatus? {
        for i in items { if case let .roomStatus(_, r, s) = i.op, r == roomId { return s } }
        return nil
    }

    func pendingReaction(_ rollCallId: Int) -> String? {
        for i in items { if case let .reaction(_, r, c) = i.op, r == rollCallId { return c } }
        return nil
    }

    func pendingAnswers(_ groupId: Int) -> [AnswerRequest]? {
        for i in items { if case let .answers(_, g, a) = i.op, g == groupId { return a } }
        return nil
    }

    func pendingRegistration(_ campId: Int) -> Bool? {
        for i in items { if case let .registration(c, r) = i.op, c == campId { return r } }
        return nil
    }

    func enqueue(_ op: PendingOp) {
        applyLocally(op)
        if let idx = items.firstIndex(where: { $0.op.target == op.target }) {
            items[idx] = QueueItem(op: op)
        } else {
            items.append(QueueItem(op: op))
        }
        persist()
        sleeper?.cancel()
        kick()
    }

    private func applyLocally(_ op: PendingOp) {
        switch op {
        case let .roomStatus(campId, roomId, status):
            setRoomStatus(campId: campId, roomId: roomId, status: status)
        case let .registration(campId, register):
            if !register { store.me(campId).set(MeState(registered: false, dashboard: nil)) }
        case let .reaction(campId, rollCallId, _):
            store.activities(campId).update { list in
                for i in list.indices where list[i].rollCallId == rollCallId && list[i].type == .rollCallCreated {
                    list[i].answered = true
                }
            }
        case let .answers(campId, groupId, _):
            store.activities(campId).update { list in
                for i in list.indices where list[i].questionGroupId == groupId && list[i].type == .questionCreated {
                    list[i].needsResponse = false
                }
            }
        }
    }

    private func setRoomStatus(campId: Int, roomId: Int, status: RoomStatus) {
        store.roomGroups(campId).update { groups in
            for g in groups.indices {
                for r in groups[g].rooms.indices where groups[g].rooms[r].id == roomId {
                    groups[g].rooms[r].status = status
                }
            }
        }
        store.me(campId).update { me in
            if let d = me.dashboard, var room = d.room, room.id == roomId {
                room.status = status
                me = MeState(registered: me.registered, dashboard: Dashboard(id: d.id, payment: d.payment, room: room))
            }
        }
    }

    func kick() {
        guard worker == nil, !items.isEmpty else { return }
        worker = Task { await run(); worker = nil }
    }

    private func run() async {
        while let item = items.min(by: { $0.notBefore < $1.notBefore }) {
            guard NetworkMonitor.shared.isOnline, !Session.shared.needsLogin else { return }
            let wait = item.notBefore.timeIntervalSinceNow
            if wait > 0 {
                let t = Task { try await Task.sleep(for: .seconds(wait)) }
                sleeper = t
                _ = try? await t.value
                sleeper = nil
                continue
            }
            let outcome = await process(item)
            guard let idx = items.firstIndex(where: { $0.op.target == item.op.target }) else { continue }
            let current = items[idx]
            switch outcome {
            case .done:
                if current.op == item.op { items.remove(at: idx) }
            case let .retry(mismatch):
                if current.op == item.op {
                    var next = current
                    next.attempts += 1
                    if mismatch { next.mismatches += 1 }
                    let delay = min(pow(2, Double(next.attempts - 1)), 60)
                    next.notBefore = mismatch ? .distantPast : Date.now.addingTimeInterval(delay)
                    items[idx] = next
                }
            case .authExpired:
                persist()
                Session.shared.requireLogin()
                return
            case let .failed(message):
                if current.op == item.op {
                    items.remove(at: idx)
                    failureMessage = message
                    await revert(item.op)
                }
            }
            persist()
        }
    }

    private enum Outcome { case done, retry(mismatch: Bool), authExpired, failed(String) }

    private func process(_ item: QueueItem) async -> Outcome {
        do throws(APIError) {
            switch item.op {
            case let .roomStatus(campId, roomId, status):
                return try await sendRoomStatus(campId: campId, roomId: roomId, status: status)
            case let .reaction(campId, rollCallId, content):
                return try await sendReaction(campId: campId, rollCallId: rollCallId, content: content, item: item)
            case let .answers(campId, groupId, answers):
                return try await sendAnswers(campId: campId, groupId: groupId, answers: answers, item: item)
            case let .registration(campId, register):
                return try await sendRegistration(campId: campId, register: register, item: item)
            }
        } catch {
            return classify(error)
        }
    }

    private func classify(_ error: APIError) -> Outcome {
        switch error {
        case .authExpired: return .authExpired
        case .offline, .unknownDelivery, .decoding: return .retry(mismatch: false)
        case let .http(status, message):
            if status >= 500 { return .retry(mismatch: false) }
            return .failed(message.isEmpty ? "送信に失敗しました（\(status)）" : message)
        }
    }

    private func sendRoomStatus(campId: Int, roomId: Int, status: RoomStatus) async throws(APIError) -> Outcome {
        try await APIClient.shared.noContent("PUT", "/api/rooms/\(roomId)/status", body: status)
        if pendingRoomStatus(roomId) == status { setRoomStatus(campId: campId, roomId: roomId, status: status) }
        return .done
    }

    private func sendReaction(campId: Int, rollCallId: Int, content: String, item: QueueItem) async throws(APIError) -> Outcome {
        guard let me = Session.shared.userId else { return .retry(mismatch: false) }
        let reactions = store.reactions(rollCallId)
        do throws(APIError) {
            if let mine = reactions.value?.first(where: { $0.userId == me }) {
                if mine.content == content { return .done }
                let r: RollCallReaction = try await APIClient.shared.json("PUT", "/api/reactions/\(mine.id)", body: ["content": content])
                upsertReaction(rollCallId, r)
            } else {
                let r: RollCallReaction = try await APIClient.shared.json("POST", "/api/roll-calls/\(rollCallId)/reactions", body: ["content": content])
                upsertReaction(rollCallId, r)
            }
            return .done
        } catch {
            guard error == .unknownDelivery || error.status == 409 else { throw error }
            await reactions.refresh()
            guard reactions.phase != .failed, let list = reactions.value else { return .retry(mismatch: false) }
            if list.first(where: { $0.userId == me })?.content == content { return .done }
            if item.mismatches >= 1 { return .failed("点呼の回答を送信できませんでした") }
            return .retry(mismatch: true)
        }
    }

    private func upsertReaction(_ rollCallId: Int, _ r: RollCallReaction) {
        let remote = store.reactions(rollCallId)
        if remote.value == nil { remote.set([r]); return }
        remote.update { list in
            if let i = list.firstIndex(where: { $0.id == r.id || $0.userId == r.userId }) { list[i] = r } else { list.append(r) }
        }
    }

    private func sendAnswers(campId: Int, groupId: Int, answers: [AnswerRequest], item: QueueItem) async throws(APIError) -> Outcome {
        let mine = store.myAnswers(groupId)
        if mine.value == nil { await mine.refresh() }
        guard let existing = mine.value else { return .retry(mismatch: false) }
        let byQuestion: [Int: Answer] = Dictionary(existing.map { ($0.questionId, $0) }, uniquingKeysWith: { a, _ in a })
        let posts = answers.filter { byQuestion[$0.questionId] == nil }
        let puts = answers.compactMap { req -> (Int, AnswerRequest)? in
            guard let a = byQuestion[req.questionId], a.value != req.value else { return nil }
            return (a.id, req)
        }
        do throws(APIError) {
            if !posts.isEmpty {
                let created: [Answer] = try await APIClient.shared.json("POST", "/api/question-groups/\(groupId)/answers", body: posts)
                mine.update { list in
                    list.removeAll { a in created.contains { $0.questionId == a.questionId } }
                    list.append(contentsOf: created)
                }
            }
            for (answerId, req) in puts {
                let updated: Answer = try await APIClient.shared.json("PUT", "/api/answers/\(answerId)", body: req)
                mine.update { list in
                    if let i = list.firstIndex(where: { $0.id == updated.id }) { list[i] = updated } else { list.append(updated) }
                }
            }
            return .done
        } catch {
            let needsCheck = error == .unknownDelivery || error.status == 409 || (error.status == 500 && !posts.isEmpty)
            guard needsCheck else { throw error }
            await mine.refresh()
            guard mine.phase != .failed, let now = mine.value else { return .retry(mismatch: false) }
            let ok = answers.allSatisfy { req in now.first { $0.questionId == req.questionId }?.value == req.value }
            if ok { return .done }
            if item.mismatches >= 1 { return .failed("回答を保存できませんでした") }
            return .retry(mismatch: true)
        }
    }

    private func sendRegistration(campId: Int, register: Bool, item: QueueItem) async throws(APIError) -> Outcome {
        let me = store.me(campId)
        do throws(APIError) {
            if register {
                try await APIClient.shared.noContent("POST", "/api/camps/\(campId)/register")
                await me.refresh()
                let groups = store.questionGroups(campId)
                if groups.value == nil { await groups.refresh() }
            } else {
                try await APIClient.shared.noContent("DELETE", "/api/camps/\(campId)/register")
                me.set(MeState(registered: false, dashboard: nil))
            }
            return .done
        } catch {
            let needsCheck = error == .unknownDelivery || error.status == 409 || (!register && error.status == 500)
            guard needsCheck else { throw error }
            await me.refresh()
            guard let state = me.value, me.phase != .failed else { return .retry(mismatch: false) }
            if state.registered == register { return .done }
            if item.mismatches >= 1 { return .failed(register ? "参加登録できませんでした" : "参加を取り消せませんでした") }
            return .retry(mismatch: true)
        }
    }

    private func revert(_ op: PendingOp) async {
        switch op {
        case let .roomStatus(campId, _, _):
            await store.roomGroups(campId).refresh()
        case let .reaction(campId, rollCallId, _):
            await store.reactions(rollCallId).refresh()
            await store.activities(campId).refresh()
        case let .answers(campId, groupId, _):
            await store.myAnswers(groupId).refresh()
            await store.activities(campId).refresh()
        case let .registration(campId, _):
            await store.me(campId).refresh()
        }
    }
}
