import SwiftUI

struct EventEditorSheet: View {
    let camp: Camp
    let event: DurationEvent?
    @Environment(\.dismiss) private var dismiss

    enum EditorTab { case settings, description }

    @State private var tab: EditorTab = .settings
    @State private var name = ""
    @State private var location = ""
    @State private var color: EventColor = .orange
    @State private var organizerId = ""
    @State private var dayNum = 0
    @State private var startMinute: Int?
    @State private var endMinute: Int?
    @State private var description = ""
    @State private var pickingStart: Bool?
    @State private var confirmDelete = false
    @State private var errorMessage: String?
    @State private var sending = false
    @State private var initialized = false

    private var store: Store { .shared }

    private var isValid: Bool {
        guard !name.isEmpty, !location.isEmpty, !organizerId.isEmpty,
              let s = startMinute, let e = endMinute, s < e else { return false }
        return true
    }

    private var days: [(Int, String)] {
        var result: [(Int, String)] = []
        var d = camp.startDate
        var i = 0
        while d <= camp.endDate {
            result.append((i, "\(i + 1)日目 (\(DateText.dayNoPad(d)))"))
            d = DateText.jstCalendar.date(byAdding: .day, value: 1, to: d)!
            i += 1
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                GlassIconButton(systemName: "xmark") { dismiss() }
                    .accessibilityIdentifier("closeEditor")
                Spacer()
                ProminentIconButton(systemName: "checkmark", color: color.color, enabled: isValid && !sending) {
                    Task { await save() }
                }
                .accessibilityIdentifier("saveEvent")
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)

            HStack(spacing: 0) {
                tabButton("設 定", .settings)
                tabButton("概 要", .description)
            }

            switch tab {
            case .settings: settings
            case .description:
                MarkdownEditor(text: $description, color: color.color)
            }
        }
        .padding(.top, 16)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
        .task { await setUp() }
        .sheet(item: Binding(get: { pickingStart.map(PickerTarget.init) }, set: { pickingStart = $0?.isStart })) { target in
            TimePickerSheet(
                title: target.isStart ? "開始時刻を設定" : "終了時刻を設定",
                color: color.color,
                minute: (target.isStart ? startMinute : endMinute) ?? (target.isStart ? (endMinute.map { max($0 - 60, 0) } ?? 12 * 60) : (startMinute.map { min($0 + 60, 23 * 60 + 59) } ?? 13 * 60))
            ) { value in
                if target.isStart { startMinute = value } else { endMinute = value }
            }
        }
        .alert("イベントを削除", isPresented: $confirmDelete) {
            Button("戻る", role: .cancel) {}
            Button("削除", role: .destructive) { Task { await deleteEvent() } }
        } message: {
            Text("続行しますか？ この操作は取り消せません")
        }
        .alert(errorMessage ?? "", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private struct PickerTarget: Identifiable {
        let isStart: Bool
        var id: Bool { isStart }
    }

    private func tabButton(_ title: String, _ value: EditorTab) -> some View {
        Button { tab = value } label: {
            Text(title)
                .font(.mplus(13, .bold))
                .tracking(3.9)
                .foregroundStyle(color.color)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
                .padding(.bottom, 12)
                .overlay(alignment: .bottom) {
                    if tab == value { Rectangle().fill(color.color).frame(height: 2) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var settings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                UnderlinedField(label: "タイトル", hasValue: true) {
                    TextField("", text: $name).font(.mplus(16)).accessibilityIdentifier("eventTitle")
                }
                UnderlinedField(label: "場所", icon: "map-marker-outline", hasValue: true) {
                    TextField("", text: $location).font(.mplus(16)).accessibilityIdentifier("eventLocation")
                }
                Menu {
                    Picker("開催日", selection: $dayNum) {
                        ForEach(days, id: \.0) { Text($0.1).tag($0.0) }
                    }
                } label: {
                    UnderlinedField(label: "開催日", icon: "calendar-blank", hasValue: true, showsChevron: true) {
                        Text(days.first { $0.0 == dayNum }?.1 ?? "").font(.mplus(16)).foregroundStyle(.black)
                    }
                }
                .buttonStyle(.plain)
                HStack(alignment: .bottom, spacing: 14) {
                    timeField("開始時刻", startMinute) { pickingStart = true }
                        .accessibilityIdentifier("startTime")
                    timeField("終了時刻", endMinute) { pickingStart = false }
                        .accessibilityIdentifier("endTime")
                }
                Menu {
                    Picker("主催者", selection: $organizerId) {
                        ForEach(organizerCandidates, id: \.self) { id in
                            Text(id).tag(id)
                        }
                    }
                } label: {
                    UnderlinedField(label: "主催者", icon: "crown-outline", hasValue: true, showsChevron: true) {
                        Text(organizerId).font(.mplus(16)).foregroundStyle(.black)
                    }
                }
                .buttonStyle(.plain)
                HStack(spacing: 12) {
                    ForEach(Array(EventColor.allCases.enumerated()), id: \.offset) { i, c in
                        Button { color = c } label: {
                            Text("\(i + 1)")
                                .font(.reddit(13, .bold))
                                .foregroundStyle(color == c ? .white : c.color)
                                .frame(width: 32, height: 32)
                                .background(color == c ? c.color : c.color.opacity(0.15), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                if event != nil {
                    Button { confirmDelete = true } label: {
                        Text("イベントを削除する").font(.mplus(14)).foregroundStyle(RucQColor.red)
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("deleteEvent")
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
    }

    private func timeField(_ label: String, _ minute: Int?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            UnderlinedField(label: label, icon: "clock-outline", hasValue: minute != nil) {
                Text(minute.map { String(format: "%02d:%02d", $0 / 60, $0 % 60) } ?? "")
                    .font(.mplus(16)).foregroundStyle(.black)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private var organizerCandidates: [String] {
        var ids = store.participants(camp.id).value?.map(\.id) ?? []
        if !organizerId.isEmpty, !ids.contains(organizerId) { ids.insert(organizerId, at: 0) }
        return ids
    }

    private func setUp() async {
        if !initialized {
            initialized = true
            if let event {
                name = event.name
                location = event.location
                color = event.displayColor
                organizerId = event.organizerId
                description = event.description
                let c = DateText.jstCalendar.dateComponents([.hour, .minute], from: event.timeStart)
                startMinute = c.hour! * 60 + c.minute!
                let e = DateText.jstCalendar.dateComponents([.hour, .minute], from: event.timeEnd)
                endMinute = e.hour! * 60 + e.minute!
                dayNum = DateText.daysBetweenJST(camp.startDate, event.timeStart)
            } else {
                organizerId = Session.shared.userId ?? ""
                color = EventColor.allCases.randomElement() ?? .orange
            }
        }
        await store.participants(camp.id).load()
    }

    private func date(minute: Int) -> Date {
        let base = DateText.jstCalendar.date(byAdding: .day, value: dayNum, to: camp.startDate)!
        return DateText.jstCalendar.date(byAdding: .minute, value: minute, to: base)!
    }

    private func save() async {
        guard let s = startMinute, let e = endMinute else { return }
        sending = true
        defer { sending = false }
        let body = DurationEventRequest(
            name: name, description: description, location: location,
            timeStart: DateText.isoJST(date(minute: s)), timeEnd: DateText.isoJST(date(minute: e)),
            organizerId: organizerId, displayColor: color
        )
        let remote = store.events(camp.id)
        do {
            if let event {
                let updated: CampEvent = try await APIClient.shared.json("PUT", "/api/events/\(event.id)", body: body)
                remote.update { list in
                    if let i = list.firstIndex(where: { $0.id == updated.id }) { list[i] = updated }
                }
            } else {
                let created: CampEvent = try await APIClient.shared.json("POST", "/api/camps/\(camp.id)/events", body: body)
                if remote.value == nil { remote.set([created]) } else { remote.update { $0.append(created) } }
            }
            dismiss()
        } catch {
            handle(error, event == nil ? "イベントの作成に失敗しました" : "イベントの更新に失敗しました")
        }
    }

    private func deleteEvent() async {
        guard let event else { return }
        do {
            try await APIClient.shared.noContent("DELETE", "/api/events/\(event.id)")
            store.events(camp.id).update { $0.removeAll { $0.id == event.id } }
            dismiss()
        } catch {
            handle(error, "イベントの削除に失敗しました")
        }
    }

    private func handle(_ error: Error, _ message: String) {
        if let e = error as? APIError, e == .authExpired { Session.shared.requireLogin(); return }
        errorMessage = message
    }
}

struct TimePickerSheet: View {
    let title: String
    let color: Color
    let onDone: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date

    init(title: String, color: Color, minute: Int, onDone: @escaping (Int) -> Void) {
        self.title = title
        self.color = color
        self.onDone = onDone
        let base = DateText.jstCalendar.startOfDay(for: .now)
        _date = State(initialValue: DateText.jstCalendar.date(byAdding: .minute, value: minute, to: base)!)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                GlassIconButton(systemName: "xmark") { dismiss() }
                Text(title).font(.mplus(16, .bold))
                Spacer()
                ProminentIconButton(systemName: "checkmark", color: color) {
                    let c = DateText.jstCalendar.dateComponents([.hour, .minute], from: date)
                    onDone(c.hour! * 60 + c.minute!)
                    dismiss()
                }
                .accessibilityIdentifier("confirmTime")
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)
            DatePicker("", selection: $date, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "ja_JP"))
                .environment(\.timeZone, DateText.jst)
                .padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .padding(.top, 16)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
