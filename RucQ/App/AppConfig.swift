import Foundation

enum AppConfig {
    static var baseURL: URL {
        if let s = ProcessInfo.processInfo.environment["RUCQ_BASE_URL"], let u = URL(string: s) { return u }
        let s = Bundle.main.object(forInfoDictionaryKey: "RucQBaseURL") as? String ?? "https://rucq.trap.jp"
        return URL(string: s)!
    }

    static var traQChannelURL: URL {
        let path = Bundle.main.object(forInfoDictionaryKey: "RucQTraQChannelPath") as? String ?? ""
        return URL(string: "https://q.trap.jp/channels/\(path)")!
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }
}
