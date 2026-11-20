import Foundation
import Observation

@MainActor @Observable
final class Session {
    static let shared = Session()

    var needsLogin = false

    var userId: String? {
        didSet { UserDefaults.standard.set(userId, forKey: "rucq.userId") }
    }

    init() {
        userId = UserDefaults.standard.string(forKey: "rucq.userId")
    }

    func requireLogin() {
        needsLogin = true
    }

    func ensureUserId() async {
        if userId != nil { return }
        do {
            let (user, _) = try await APIClient.shared.get("/api/me", as: User.self)
            userId = user.id
        } catch {
            if error == .authExpired { requireLogin() }
        }
    }
}
