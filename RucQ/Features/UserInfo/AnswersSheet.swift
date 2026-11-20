import SwiftUI

struct AnswersSheet: View {
    let questions: [Question]
    @Environment(\.dismiss) private var dismiss
    @State private var expanded: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GlassIconButton(systemName: "xmark") { dismiss() }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 6)
                .accessibilityIdentifier("closeAnswers")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(questions.enumerated()), id: \.element.id) { i, q in
                        QuestionAnswersRow(question: q, isExpanded: expanded == q.id, isFirst: i == 0) {
                            withAnimation(.easeInOut(duration: 0.25)) { expanded = expanded == q.id ? nil : q.id }
                        }
                    }
                }
            }
        }
        .padding(.top, 16)
        .onAppear { if expanded == nil { expanded = questions.first?.id } }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
    }
}

private struct QuestionAnswersRow: View {
    let question: Question
    let isExpanded: Bool
    let isFirst: Bool
    let onToggle: () -> Void
    private var remote: Remote<[Answer]> { Store.shared.questionAnswers(question.id) }

    private var grouped: [(String, [String])] {
        var order: [String] = []
        var map: [String: [String]] = [:]
        if question.type == .single || question.type == .multiple {
            for o in question.options ?? [] { order.append(o.content); map[o.content] = [] }
        }
        for a in remote.value ?? [] where a.type == question.type {
            for c in a.displayContents {
                if map[c] == nil { order.append(c); map[c] = [] }
                map[c]!.append(a.userId)
            }
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onToggle) {
                HStack {
                    Text(question.title)
                        .font(.mplus(14))
                        .foregroundStyle(isExpanded ? RucQColor.primary : .black)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    MDIIcon(isExpanded ? "chevron-up" : "chevron-down", size: 22, color: isExpanded ? RucQColor.primary : RucQColor.secondary)
                }
                .padding(.leading, 24)
                .padding(.trailing, 16)
                .padding(.vertical, isExpanded ? 16 : 14)
                .background(isExpanded ? RucQColor.primaryLight : .white)
                .overlay(alignment: .top) {
                    if !isExpanded && !isFirst { Rectangle().fill(RucQColor.grayBorder).frame(height: 1) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(spacing: 0) {
                    if remote.value == nil && remote.phase == .failed {
                        RetryView { Task { await remote.load(force: true) } }
                    } else if remote.value == nil {
                        ProgressView().padding(20)
                    }
                    ForEach(grouped, id: \.0) { text, ids in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(text).font(.mplus(15))
                            FlowAvatars(ids: ids, size: 26, spacing: 7)
                                .frame(minHeight: 26)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 12)
                        .padding(.bottom, 10)
                        .overlay(alignment: .bottom) { Rectangle().fill(RucQColor.grayBorder).frame(height: 1) }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 8)
                .task { await remote.load() }
            }
        }
    }
}
