import SwiftUI

struct RollCallView: View {
    let camp: Camp
    let rollCallId: Int
    let onClose: () -> Void

    @State private var live: RollCallLive
    @State private var respondents: Respondents?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    private var store: Store { .shared }

    struct Respondents: Identifiable {
        let title: String
        let ids: [String]
        var id: String { title }
    }

    init(camp: Camp, rollCallId: Int, onClose: @escaping () -> Void) {
        self.camp = camp
        self.rollCallId = rollCallId
        self.onClose = onClose
        _live = State(initialValue: RollCallLive(rollCallId: rollCallId))
    }

    private var rollCall: RollCall? { store.rollCalls(camp.id).value?.first { $0.id == rollCallId } }
    private var me: String { Session.shared.userId ?? "" }
    private var isSubject: Bool { rollCall?.subjects.contains(me) ?? false }

    private var reactions: [RollCallReaction] {
        var list = live.reactions
        if let pending = SendQueue.shared.pendingReaction(rollCallId) {
            if let i = list.firstIndex(where: { $0.userId == me }) {
                list[i].content = pending
            } else {
                list.append(RollCallReaction(id: -1, userId: me, content: pending))
            }
        }
        return list
    }

    private var myChoice: String? { reactions.first { $0.userId == me }?.content }

    private var grouped: (unanswered: [String], options: [(name: String, ids: [String])]) {
        guard let rollCall else { return ([], []) }
        var options = rollCall.options.map { (name: $0, ids: [String]()) }
        var answered = Set<String>()
        for r in reactions {
            if let i = options.firstIndex(where: { $0.name == r.content }) {
                options[i].ids.append(r.userId)
                answered.insert(r.userId)
            }
        }
        return (rollCall.subjects.filter { !answered.contains($0) }, options)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                BackgroundPattern(variant: .light)
                ScrollView {
                    if let rollCall {
                        VStack(spacing: 20) {
                            hero(rollCall, screen: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
                            options
                        }
                        .padding(.bottom, 32)
                    } else if store.rollCalls(camp.id).showsRetry {
                        RetryView { Task { await store.rollCalls(camp.id).load(force: true) } }
                            .padding(.top, 140)
                    } else {
                        LoadingWithText(message: "点呼を読み込み中…").padding(.top, 140)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .refreshable { await live.remote.refresh() }

                GlassIconButton(systemName: "xmark", action: onClose)
                    .padding(.leading, 16)
                    .accessibilityIdentifier("closeRollCall")
            }
        }
        .task {
            await store.rollCalls(camp.id).load(campEnded: camp.isEnded())
            live.start(campEnded: camp.isEnded())
        }
        .onDisappear { live.stop() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: live.start(campEnded: camp.isEnded())
            case .background: live.stop()
            default: break
            }
        }
        .sheet(item: $respondents) { r in
            RespondentsSheet(title: r.title, ids: r.ids)
        }
    }

    private func hero(_ rollCall: RollCall, screen: CGFloat) -> some View {
        let fg: Color = isSubject ? .white : .black
        return VStack(spacing: 10) {
            Text(rollCall.name).font(.mplus(20, .bold)).tracking(4)
            Text(rollCall.description).font(.mplus(12)).multilineTextAlignment(.center)
            VStack(spacing: 10) {
                Text("未回答").font(.mplus(14, .bold))
                let ids = ordered(grouped.unanswered)
                if !ids.isEmpty { avatarRow(ids, title: "未回答") }
                Text("\(ids.count)人").font(.mplus(14, .bold))
            }
            .padding(.top, 20)
            .padding(.bottom, 12)
            Button { openURL(AppConfig.traQChannelURL) } label: {
                HStack(spacing: 6) {
                    Image("traq").resizable().frame(width: 18, height: 18)
                    Text("traQ で連絡する").font(.mplus(13, .bold)).foregroundStyle(.black)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.white, in: RoundedRectangle(cornerRadius: 4))
                .cardShadow()
            }
            .buttonStyle(.plain)
            if !isSubject {
                Text("点呼の対象外です")
                    .font(.mplus(14, .bold))
                    .tracking(1.4)
                    .foregroundStyle(RucQColor.primary)
                    .padding(.top, 12)
            }
        }
        .foregroundStyle(fg)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 118)
        .padding(.bottom, 24)
        .frame(minHeight: 420, alignment: .top)
        .background(alignment: .top) {
            BackgroundPattern(variant: isSubject ? .primary : .light)
                .frame(height: screen)
                .frame(maxHeight: .infinity, alignment: .top)
                .clipped()
        }
        .clipped()
    }

    private var options: some View {
        VStack(spacing: 16) {
            ForEach(grouped.options, id: \.name) { opt in
                let selected = myChoice == opt.name
                let fg: Color = selected ? .white : .black
                HStack(spacing: 0) {
                    ZStack {
                        Circle().stroke(selected ? .white : RucQColor.gray666, lineWidth: 2).frame(width: 18, height: 18)
                        if selected { Circle().fill(.white).frame(width: 10, height: 10) }
                    }
                    .frame(width: 20, height: 20)
                    .opacity(isSubject ? 1 : 0.4)
                    Spacer(minLength: 8)
                    VStack(spacing: 8) {
                        Text(opt.name).font(.mplus(15, .bold)).tracking(1.5)
                        let ids = ordered(opt.ids)
                        if !ids.isEmpty { avatarRow(ids, title: opt.name) }
                        Text("\(ids.count)人").font(.mplus(13, .bold))
                    }
                    .foregroundStyle(fg)
                    Spacer(minLength: 28)
                }
                .padding(16)
                .background(selected ? RucQColor.primary : .white, in: RoundedRectangle(cornerRadius: 6))
                .cardShadow()
                .contentShape(Rectangle())
                .onTapGesture { choose(opt.name) }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("option-\(opt.name)")
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { choose(opt.name) }
            }
        }
        .padding(.horizontal, 16)
    }

    private func ordered(_ ids: [String]) -> [String] {
        ids.contains(me) ? [me] + ids.filter { $0 != me } : ids
    }

    @ViewBuilder
    private func avatarRow(_ ids: [String], title: String) -> some View {
        let row = HStack(spacing: 8) {
            ForEach(ids.prefix(8), id: \.self) { id in
                Avatar(userId: id, size: 30, border: id == me ? .white : nil)
            }
        }
        if ids.count >= 7 {
            row.contentShape(Rectangle())
                .onTapGesture { respondents = Respondents(title: title, ids: ids) }
        } else {
            row
        }
    }

    private func choose(_ content: String) {
        guard isSubject, myChoice != content else { return }
        SendQueue.shared.enqueue(.reaction(campId: camp.id, rollCallId: rollCallId, content: content))
    }
}

struct RespondentsSheet: View {
    let title: String
    let ids: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                GlassIconButton(systemName: "xmark") { dismiss() }
                Text(title).font(.mplus(16, .bold)).frame(maxWidth: .infinity)
            }
            .padding(.leading, 16)
            .padding(.trailing, 64)
            .padding(.top, 14)
            .padding(.bottom, 6)
            ScrollView {
                FlowAvatars(ids: ids, size: 36, spacing: 9)
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
            }
        }
        .padding(.top, 16)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
    }
}
