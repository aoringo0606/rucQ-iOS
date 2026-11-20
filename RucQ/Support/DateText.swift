import Foundation

enum DateText {
    static let jst = TimeZone(identifier: "Asia/Tokyo")!

    static let jstCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = jst
        c.locale = Locale(identifier: "ja_JP")
        return c
    }()

    static func jstDate(_ s: String) -> Date {
        let parts = s.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return .distantPast }
        return jstCalendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) ?? .distantPast
    }

    private static func comps(_ d: Date) -> DateComponents {
        jstCalendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: d)
    }

    static func timeNoPad(_ d: Date) -> String {
        let c = comps(d)
        return "\(c.hour!):\(String(format: "%02d", c.minute!))"
    }

    static func time(_ d: Date) -> String {
        let c = comps(d)
        return String(format: "%02d:%02d", c.hour!, c.minute!)
    }

    static func dayNoPad(_ d: Date) -> String {
        let c = comps(d)
        return "\(c.month!)/\(String(format: "%02d", c.day!))"
    }

    static func day(_ d: Date) -> String {
        let c = comps(d)
        return String(format: "%02d/%02d", c.month!, c.day!)
    }

    static func monthDayNoPad(_ d: Date) -> String {
        let c = comps(d)
        return "\(c.month!)/\(c.day!)"
    }

    static func weekday(_ d: Date) -> String {
        let symbols = ["日", "月", "火", "水", "木", "金", "土"]
        return symbols[comps(d).weekday! - 1]
    }

    static func historyStamp(_ d: Date) -> String {
        let c = comps(d)
        return "\(c.month!)/\(c.day!) \(time(d))"
    }

    static func displayDate(_ d: Date, now: Date = .now) -> String {
        let t = time(d)
        if jstCalendar.isDate(d, inSameDayAs: now) { return "今日 \(t)" }
        if let y = jstCalendar.date(byAdding: .day, value: -1, to: now), jstCalendar.isDate(d, inSameDayAs: y) {
            return "昨日 \(t)"
        }
        if comps(d).year == comps(now).year { return "\(day(d)) \(t)" }
        return "\(comps(d).year!)/\(day(d)) \(t)"
    }

    nonisolated(unsafe) private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.timeZone = jst
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func isoJST(_ d: Date) -> String { isoFormatter.string(from: d) }

    static func startOfDayJST(_ d: Date) -> Date { jstCalendar.startOfDay(for: d) }

    static func daysBetweenJST(_ a: Date, _ b: Date) -> Int {
        jstCalendar.dateComponents([.day], from: startOfDayJST(a), to: startOfDayJST(b)).day ?? 0
    }
}
