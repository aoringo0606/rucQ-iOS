import Foundation

enum NumberText {
    static func format(_ n: Double) -> String {
        if n.rounded() == n, abs(n) < 1e15 { return String(Int(n)) }
        return String(n)
    }

    private static let groupedFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ja_JP")
        return f
    }()

    static func grouped(_ n: Int) -> String { groupedFormatter.string(from: NSNumber(value: n)) ?? String(n) }
}
