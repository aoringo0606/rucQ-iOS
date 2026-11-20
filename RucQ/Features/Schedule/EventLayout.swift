import Foundation

struct GridRow {
    enum Height { case narrow, wide }
    enum StampAlign { case none, start, center }
    var time: Date
    var events: [CampEvent?]
    var minHeight: Height
    var stampAlign: StampAlign
}

struct DurationEventPos {
    let column: Int
    let startRow: Int
    let endRow: Int
    let event: CampEvent
}

struct EventGroup {
    let columns: Int
    let rows: [GridRow]
    let durationEvents: [DurationEventPos]
}

struct DayEventGroups {
    let date: Date
    let groups: [EventGroup]
}

final class DayEventGrid {
    var rows: [GridRow]

    init(stamps: Set<Date>) {
        rows = stamps.sorted().map { GridRow(time: $0, events: [], minHeight: .wide, stampAlign: .start) }
    }

    func index(_ t: Date) -> Int? { rows.firstIndex { $0.time == t } }
    func lastIndex(_ t: Date) -> Int? { rows.lastIndex { $0.time == t } }

    func formatRows(durationStarts: Set<Date>, durationEnds: Set<Date>) {
        var i = rows.count - 1
        while i > 0 {
            let current = rows[i], previous = rows[i - 1]
            if previous.events.count == 1, current.events.isEmpty {
                rows.insert(GridRow(time: previous.time, events: [], minHeight: .narrow, stampAlign: .none), at: i)
            }
            if previous.events.isEmpty, current.events.count == 1 {
                rows[i - 1].minHeight = .narrow
            }
            i -= 1
        }
        i = rows.count - 1
        while i > 0 {
            let current = rows[i], previous = rows[i - 1]
            if previous.events.count == 1, current.events.count == 1 {
                if durationStarts.contains(previous.time) || durationEnds.contains(current.time) {
                    rows.insert(GridRow(time: previous.time, events: [], minHeight: .narrow, stampAlign: .none), at: i)
                }
            }
            i -= 1
        }
        if let first = rows.first, first.events.isEmpty {
            rows.insert(GridRow(time: Date(timeIntervalSince1970: 0), events: [], minHeight: .narrow, stampAlign: .none), at: 0)
        }
    }

    func addMoment(_ e: CampEvent) {
        guard let i = index(e.startTime), rows[i].events.isEmpty else { return }
        rows[i].events.append(e)
        rows[i].stampAlign = .center
    }

    func addDuration(_ e: CampEvent) {
        guard let s = lastIndex(e.startTime), let end = index(e.endTime), s < end else { return }
        var col = 0
        while true {
            var free = true
            for r in s..<end {
                while col >= rows[r].events.count { rows[r].events.append(nil) }
                if rows[r].events[col] != nil { free = false }
            }
            if free {
                for r in s..<end { rows[r].events[col] = e }
                return
            }
            col += 1
        }
    }

    func export() -> [EventGroup] {
        var groups: [EventGroup] = []
        var current: [GridRow] = []
        for (i, row) in rows.enumerated() {
            let separated = row.events.enumerated().allSatisfy { idx, ev in
                if i == 0 { return true }
                let prev = rows[i - 1].events
                guard let ev, idx < prev.count, let last = prev[idx] else { return true }
                return ev.id != last.id
            }
            if separated, !current.isEmpty {
                groups.append(exportGroup(current))
                current = []
            }
            current.append(row)
        }
        if !current.isEmpty { groups.append(exportGroup(current)) }
        return groups
    }

    private func exportGroup(_ rows: [GridRow]) -> EventGroup {
        let columns = rows.map(\.events.count).max() ?? 0
        var durations: [DurationEventPos] = []
        var seen = Set<Int>()
        for row in rows {
            for (col, ev) in row.events.enumerated() {
                guard let ev, !seen.contains(ev.id) else { continue }
                seen.insert(ev.id)
                if !ev.isMoment {
                    let start = rows.firstIndex { $0.events.count > col && $0.events[col]?.id == ev.id } ?? 0
                    let end = (rows.lastIndex { $0.events.count > col && $0.events[col]?.id == ev.id } ?? start) + 1
                    durations.append(DurationEventPos(column: col, startRow: start, endRow: end, event: ev))
                }
            }
        }
        return EventGroup(columns: columns, rows: rows, durationEvents: durations)
    }
}

enum EventLayout {
    static func layout(events: [CampEvent], camp: Camp) -> [DayEventGroups] {
        var days: [DayEventGroups] = []
        var date = camp.startDate
        while date <= camp.endDate {
            let dayEvents = events.filter { DateText.startOfDayJST($0.startTime) == date }
            days.append(DayEventGroups(date: date, groups: arrange(dayEvents)))
            date = DateText.jstCalendar.date(byAdding: .day, value: 1, to: date)!
        }
        return days
    }

    private static func arrange(_ events: [CampEvent]) -> [EventGroup] {
        let stamps = Set(events.map(\.startTime) + events.map(\.endTime))
        let grid = DayEventGrid(stamps: stamps)
        events.filter(\.isMoment).sorted { $0.startTime < $1.startTime }.forEach(grid.addMoment)
        let durations = events.filter { !$0.isMoment }
        grid.formatRows(durationStarts: Set(durations.map(\.startTime)), durationEnds: Set(durations.map(\.endTime)))
        let order: (CampEvent, CampEvent) -> Bool = {
            $0.startTime != $1.startTime ? $0.startTime < $1.startTime : $0.endTime < $1.endTime
        }
        durations.filter { if case .official = $0 { true } else { false } }.sorted(by: order).forEach(grid.addDuration)
        durations.filter { if case .duration = $0 { true } else { false } }.sorted(by: order).forEach(grid.addDuration)
        return grid.export()
    }
}
