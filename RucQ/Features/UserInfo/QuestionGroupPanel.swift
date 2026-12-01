import SwiftUI

struct QuestionGroupPanel: View {
    let camp: Camp
    let group: QuestionGroup
    let registered: Bool

    @State private var editing: Bool?
    @State private var draft: [Int: AnswerValue] = [:]
    @State private var showAnswers = false
    @FocusState private var focused: Int?
    private var store: Store { .shared }

    private var savedValues: [Int: AnswerValue] {
        if let pending = SendQueue.shared.pendingAnswers(group.id) {
            return Dictionary(pending.map { ($0.questionId, $0.value) }, uniquingKeysWith: { a, _ in a })
        }
        var map: [Int: AnswerValue] = [:]
        for a in store.myAnswers(group.id).value ?? [] { if let v = a.value { map[a.questionId] = v } }
        return map
    }

    private var isAnswered: Bool { !savedValues.isEmpty }
    private var isOperable: Bool { store.isOperable(camp) }
    private var isEditable: Bool { isOperable && group.questions.contains { $0.isOpen } }
    private var isReady: Bool { !registered || store.myAnswers(group.id).value != nil }
    private var inEditMode: Bool { editing ?? (isReady && !isAnswered && isOperable) }

    private var allChecked: Bool {
        group.questions.allSatisfy { draftValue($0) != nil }
    }

    private var hasPublicQuestions: Bool { group.questions.contains { $0.isPublic } }

    var body: some View {
        VStack(spacing: 0) {
            if inEditMode { editor } else { viewer }
        }
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .cardShadow()
        .sheet(isPresented: $showAnswers) {
            AnswersSheet(questions: group.questions.filter(\.isPublic))
        }
        .onChange(of: inEditMode, initial: true) { _, editing in
            if editing { resetDraft() }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if focused != nil {
                    Spacer()
                    Button("完了") { focused = nil }
                }
            }
        }
    }

    private var viewer: some View {
        VStack(spacing: 0) {
            HStack {
                Text(group.name).font(.mplus(17, .bold)).tracking(1.7).foregroundStyle(RucQColor.primary)
                Spacer()
                Button { editing = true } label: {
                    MDIIcon("square-edit-outline", size: 22, color: RucQColor.primary)
                }
                .buttonStyle(.plain)
                .disabled(!isEditable)
                .opacity(isEditable ? 1 : 0.5)
                .accessibilityIdentifier("editQuestionGroup-\(group.id)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(RucQColor.primaryLight)

            VStack(spacing: 0) {
                ForEach(Array(units.enumerated()), id: \.offset) { _, unit in
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(unit, id: \.id) { q in showField(q) }
                    }
                }
                if hasPublicQuestions { answersLink.padding(.top, 14) }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
    }

    private func showField(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(q.title).font(.mplus(12)).foregroundStyle(RucQColor.label)
            Text(isReady ? display(q, savedValues[q.id]) : " ")
                .font(.mplus(16))
                .frame(minHeight: 20, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(RucQColor.grayBorder).frame(height: 1) }
    }

    private func display(_ q: Question, _ v: AnswerValue?) -> String {
        switch v {
        case let .text(s): return s
        case let .number(n): return NumberText.format(n)
        case let .single(id): return q.options?.first { $0.id == id }?.content ?? ""
        case let .multiple(ids): return (q.options ?? []).filter { ids.contains($0.id) }.map(\.content).joined(separator: ", ")
        case .none: return ""
        }
    }

    private var editor: some View {
        VStack(spacing: 0) {
            HStack {
                Text(group.name).font(.mplus(17, .bold)).tracking(1.7).foregroundStyle(.white)
                Spacer()
                if isAnswered {
                    Button { editing = false } label: { MDIIcon("close", size: 22, color: .white) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("closeQuestionGroup-\(group.id)")
                } else {
                    HStack(spacing: 6) {
                        Text(DateText.day(DateText.jstDate(group.due))).font(.reddit(15, .bold))
                        MDIIcon("calendar-clock", size: 22, color: .white)
                    }
                    .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(RucQColor.primary)

            VStack(alignment: .leading, spacing: 0) {
                if let d = group.description, !d.isEmpty {
                    MarkdownView(d).padding(.top, 4)
                }
                ForEach(Array(units.enumerated()), id: \.offset) { _, unit in
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(unit, id: \.id) { q in editField(q) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)

            VStack(spacing: 14) {
                if hasPublicQuestions { answersLink }
                Button { save() } label: {
                    HStack(spacing: 6) {
                        Text("保存").font(.mplus(15, .bold)).tracking(1.5)
                        MDIIcon("check", size: 18, color: .white)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(allChecked ? RucQColor.primary : Color(hex: 0xFFB06B), in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(FlatButtonStyle())
                .disabled(!allChecked)
                .accessibilityIdentifier("saveAnswers-\(group.id)")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private func editField(_ q: Question) -> some View {
        let value = draft[q.id]
        VStack(alignment: .leading, spacing: 4) {
            Group {
                switch q.type {
                case .freeText:
                    let text = Binding<String>(
                        get: { if case let .text(s) = draft[q.id] { s } else { "" } },
                        set: { draft[q.id] = .text($0) }
                    )
                    floating(q, hasValue: !(text.wrappedValue.isEmpty)) {
                        TextField(q.title, text: text).font(.mplus(16))
                            .accessibilityIdentifier("answer-\(q.id)")
                    }
                case .freeNumber:
                    let text = Binding<String>(
                        get: { if case let .number(n) = draft[q.id] { NumberText.format(n) } else { "" } },
                        set: { s in draft[q.id] = Double(s).map(AnswerValue.number) }
                    )
                    floating(q, hasValue: value != nil) {
                        TextField(q.title, text: text).font(.mplus(16)).keyboardType(.decimalPad)
                            .focused($focused, equals: q.id)
                            .accessibilityIdentifier("answer-\(q.id)")
                    }
                case .single:
                    Menu {
                        Picker(q.title, selection: Binding<Int?>(
                            get: { if case let .single(id) = draft[q.id] { id } else { nil } },
                            set: { draft[q.id] = $0.map(AnswerValue.single) }
                        )) {
                            ForEach(q.options ?? []) { Text($0.content).tag(Optional($0.id)) }
                        }
                    } label: {
                        floating(q, hasValue: value != nil, chevron: true) {
                            Text(display(q, value)).font(.mplus(16)).foregroundStyle(.black)
                        }
                    }
                    .buttonStyle(.plain)
                case .multiple:
                    Menu {
                        ForEach(q.options ?? []) { opt in
                            let selected: [Int] = { if case let .multiple(ids) = draft[q.id] { ids } else { [] } }()
                            Toggle(opt.content, isOn: Binding(
                                get: { selected.contains(opt.id) },
                                set: { on in
                                    var ids = selected
                                    if on { ids.append(opt.id) } else { ids.removeAll { $0 == opt.id } }
                                    let order = (q.options ?? []).map(\.id)
                                    draft[q.id] = .multiple(order.filter { ids.contains($0) })
                                }
                            ))
                        }
                    } label: {
                        floating(q, hasValue: !display(q, value).isEmpty, chevron: true) {
                            Text(display(q, value)).font(.mplus(16)).foregroundStyle(.black)
                        }
                    }
                    .menuActionDismissBehavior(.disabled)
                    .buttonStyle(.plain)
                }
            }
            .disabled(!q.isOpen)
            .opacity(q.isOpen ? 1 : 0.5)
            if let d = q.description, !d.isEmpty {
                Text(d).font(.mplus(11)).foregroundStyle(RucQColor.label)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func floating<C: View>(_ q: Question, hasValue: Bool, chevron: Bool = false, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if hasValue { Text(q.title).font(.mplus(12)).foregroundStyle(RucQColor.label) }
            HStack {
                if hasValue || q.type == .freeText || q.type == .freeNumber {
                    content()
                } else {
                    Text(q.title).font(.mplus(16)).foregroundStyle(RucQColor.label)
                }
                Spacer(minLength: 0)
                if chevron { Text("▼").font(.system(size: 9)).foregroundStyle(RucQColor.gray666) }
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(RucQColor.fieldBorder).frame(height: 1) }
        .contentShape(Rectangle())
    }

    private var answersLink: some View {
        HStack {
            Spacer()
            Button { showAnswers = true } label: {
                Text("参加者の回答を見る").font(.mplus(12)).foregroundStyle(RucQColor.link)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("showAnswers-\(group.id)")
        }
    }

    private var units: [[Question]] {
        var units: [(size: Int, qs: [Question])] = []
        for q in group.questions {
            if q.type == .freeText || q.type == .multiple {
                units.append((2, [q]))
            } else if let last = units.last, last.size == 1 {
                units[units.count - 1].qs.append(q)
            } else {
                units.append((1, [q]))
            }
        }
        var i = units.count - 1
        while i >= 0 {
            if units[i].size == 1, units[i].qs.count % 2 == 1 {
                let q = units[i].qs.removeLast()
                units.insert((2, [q]), at: i + 1)
                if units[i].qs.isEmpty { units.remove(at: i) }
            }
            i -= 1
        }
        return units.flatMap { u -> [[Question]] in
            u.size == 2 ? [u.qs] : stride(from: 0, to: u.qs.count, by: 2).map { Array(u.qs[$0..<min($0 + 2, u.qs.count)]) }
        }
    }

    private func draftValue(_ q: Question) -> AnswerValue? {
        switch q.type {
        case .freeText: return draft[q.id] ?? .text("")
        case .multiple: return draft[q.id] ?? .multiple([])
        default: return draft[q.id]
        }
    }

    private func resetDraft() {
        draft = savedValues
    }

    private func save() {
        let answers = group.questions.compactMap { q -> AnswerRequest? in
            draftValue(q).map { AnswerRequest(type: q.type, questionId: q.id, value: $0) }
        }
        SendQueue.shared.enqueue(.answers(campId: camp.id, groupId: group.id, answers: answers))
        editing = false
    }
}
