import SwiftUI

struct ScheduleView: View {
    let camp: Camp
    @State private var detail: CampEvent?
    @State private var editing: EditorTarget?
    private var store: Store { .shared }

    struct EditorTarget: Identifiable {
        let id = UUID()
        let event: DurationEvent?
    }

    var body: some View {
        let remote = store.events(camp.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if remote.showsStale { StaleBadge(fetchedAt: remote.fetchedAt) }
                if store.isOperable(camp) {
                    Button { editing = EditorTarget(event: nil) } label: {
                        VStack(spacing: 6) {
                            MDIIcon("plus", size: 56)
                            Text("新規イベント作成").font(.mplus(14, .bold)).foregroundStyle(.black)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .padding(.bottom, 30)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("newEvent")
                }
                if remote.showsRetry {
                    RetryView { Task { await remote.load(force: true) } }
                } else if let events = remote.value {
                    let days = EventLayout.layout(events: events, camp: camp)
                    ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Day \(i + 1) - \(DateText.dayNoPad(day.date))")
                                .font(.reddit(22, .bold))
                                .padding(.bottom, 14)
                            ForEach(Array(day.groups.enumerated()), id: \.offset) { g, group in
                                let next = day.groups[(g + 1)...].lazy.flatMap(\.rows).map(\.time).first { t in
                                    group.rows.allSatisfy { t > $0.time }
                                }
                                EventGroupView(group: group, nextTime: next) { detail = $0 }
                            }
                        }
                        .padding(.bottom, 24)
                    }
                } else {
                    LoadingWithText(message: "スケジュールを読み込み中…")
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, 16)
            .padding(.top, 4)
        }
        .refreshable { await remote.load(force: true) }
        .task { await remote.load(campEnded: camp.isEnded()) }
        .sheet(item: $detail) { event in
            EventDetailSheet(event: event, canEdit: store.isOperable(camp)) {
                if case let .duration(d) = event {
                    detail = nil
                    Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        editing = EditorTarget(event: d)
                    }
                }
            }
        }
        .sheet(item: $editing) { target in
            EventEditorSheet(camp: camp, event: target.event)
        }
    }
}

private struct EventGroupView: View {
    let group: EventGroup
    let nextTime: Date?
    let onSelect: (CampEvent) -> Void

    private static let labelWidth: CGFloat = 40
    private static let blockInset: CGFloat = 46

    private var heights: [CGFloat] {
        group.rows.enumerated().map { i, row in
            let covered = row.events.contains { $0 != nil && !($0!.isMoment) }
            let next = group.rows[(i + 1)...].first { $0.time > row.time }?.time ?? nextTime
            let proportional: CGFloat = {
                guard covered, let next else { return 0 }
                return max(74, CGFloat(next.timeIntervalSince(row.time) / 3600) * 64 + 10)
            }()
            switch row.stampAlign {
            case .none: return max(8, proportional)
            case .center: return max(20, proportional)
            case .start:
                if covered { return proportional }
                return 20
            }
        }
    }

    var body: some View {
        let heights = heights
        var tops: [CGFloat] = [0]
        for h in heights { tops.append(tops.last! + h) }
        let total = tops.last!
        return GeometryReader { geo in
            let cols = max(group.columns, 1)
            let colWidth = (geo.size.width - Self.blockInset - CGFloat(cols - 1) * 4) / CGFloat(cols)
            ZStack(alignment: .topLeading) {
                ForEach(Array(group.rows.enumerated()), id: \.offset) { i, row in
                    rowView(row, top: tops[i], height: heights[i], width: geo.size.width)
                }
                ForEach(group.durationEvents, id: \.event.id) { pos in
                    let y = tops[pos.startRow] + 9
                    let h = max(tops[pos.endRow] - tops[pos.startRow] - 18, 40)
                    EventBlock(event: pos.event)
                        .frame(width: colWidth, height: h)
                        .offset(x: Self.blockInset + CGFloat(pos.column) * (colWidth + 4), y: y)
                        .onTapGesture { onSelect(pos.event) }
                }
            }
        }
        .frame(height: total)
    }

    @ViewBuilder
    private func rowView(_ row: GridRow, top: CGFloat, height: CGFloat, width: CGFloat) -> some View {
        switch row.stampAlign {
        case .none:
            EmptyView()
        case .start:
            HStack(spacing: 4) {
                timeLabel(row.time)
                DashedLine().stroke(RucQColor.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(height: 1)
            }
            .frame(width: width, height: 16)
            .offset(y: top - 8)
        case .center:
            if let first = row.events.first, let moment = first, moment.isMoment {
                HStack(spacing: 4) {
                    timeLabel(row.time)
                    Text(moment.name)
                        .font(.mplus(13, .medium))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                        .onTapGesture { onSelect(moment) }
                }
                .frame(width: width, height: height, alignment: .leading)
                .offset(y: top)
            }
        }
    }

    private func timeLabel(_ d: Date) -> some View {
        Text(DateText.timeNoPad(d))
            .font(.reddit(12, .bold))
            .foregroundStyle(.black)
            .frame(width: Self.labelWidth, alignment: .leading)
    }
}

private struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

struct EventBlock: View {
    let event: CampEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(event.name).font(.mplus(14, .bold))
            Text(event.location).font(.mplus(12, .bold))
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(event.color, in: RoundedRectangle(cornerRadius: 5))
        .shadow(color: .black.opacity(0.2), radius: 1.5, x: 0, y: 1)
        .contentShape(Rectangle())
    }
}
