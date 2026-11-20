import SwiftUI

struct UserInfoView: View {
    let camp: Camp
    @State private var confirmRegister = false
    @State private var confirmUnregister = false
    private var store: Store { .shared }
    private var queue: SendQueue { .shared }

    private var registered: Bool? {
        if let pending = queue.pendingRegistration(camp.id) { return pending }
        return store.me(camp.id).value?.registered
    }

    var body: some View {
        let me = store.me(camp.id)
        let groups = store.questionGroups(camp.id)
        ScrollView {
            VStack(spacing: 0) {
                if me.showsStale || groups.showsStale { StaleBadge(fetchedAt: me.fetchedAt) }
                if me.showsRetry || groups.showsRetry {
                    RetryView { Task { await load(force: true) } }
                } else if let registered {
                    if camp.isRegistrationOpen {
                        registrationCard(registered: registered)
                    }
                    if registered {
                        if let room = me.value?.dashboard?.room {
                            roomSection(room)
                        } else {
                            PaymentInfo(payment: me.value?.dashboard?.payment)
                        }
                    } else {
                        Spacer().frame(height: 180)
                    }
                    Text("合宿オプション")
                        .font(.mplus(16, .bold))
                        .tracking(2.4)
                        .padding(.bottom, 14)
                    VStack(spacing: 16) {
                        ForEach(groups.value ?? []) { group in
                            QuestionGroupPanel(camp: camp, group: group, registered: registered)
                        }
                    }
                } else {
                    LoadingWithText(message: "読み込み中…")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .refreshable { await load(force: true) }
        .task { await load(force: false) }
        .alert("合宿への参加確認", isPresented: $confirmRegister) {
            Button("キャンセル", role: .cancel) {}
            Button("参加する") { queue.enqueue(.registration(campId: camp.id, register: true)) }
        } message: {
            Text("この合宿に参加しますか？")
        }
        .alert("参加取り消しの確認", isPresented: $confirmUnregister) {
            Button("キャンセル", role: .cancel) {}
            Button("参加を取り消す", role: .destructive) { queue.enqueue(.registration(campId: camp.id, register: false)) }
        } message: {
            Text("この合宿への参加を取り消しますか？")
        }
    }

    private func load(force: Bool) async {
        let ended = camp.isEnded()
        await store.me(camp.id).load(force: force, campEnded: ended)
        await store.questionGroups(camp.id).load(force: force, campEnded: ended)
        if store.me(camp.id).value?.registered == true {
            await withTaskGroup(of: Void.self) { group in
                for g in store.questionGroups(camp.id).value ?? [] {
                    group.addTask { await Store.shared.myAnswers(g.id).load(force: force, campEnded: ended) }
                }
            }
        }
    }

    private func registrationCard(registered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Avatar(userId: Session.shared.userId ?? "", size: 30)
                Text("合宿への参加").font(.mplus(20, .bold))
            }
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    if registered {
                        MDIIcon("check-circle-outline", size: 18, color: RucQColor.green)
                        Text("参加登録済み").font(.mplus(15))
                    } else {
                        MDIIcon("close-circle-outline", size: 18, color: RucQColor.secondary)
                        Text("未登録").font(.mplus(15))
                    }
                }
                Spacer()
                if registered {
                    Button { confirmUnregister = true } label: {
                        Text("参加を取り消す")
                            .font(.mplus(12, .bold))
                            .foregroundStyle(RucQColor.danger)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 3).stroke(RucQColor.danger))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("unregister")
                } else {
                    Button { confirmRegister = true } label: {
                        Text("合宿に参加する")
                            .font(.mplus(12, .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(RucQColor.primary, in: RoundedRectangle(cornerRadius: 3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("register")
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 6))
        .cardShadow()
    }

    private func roomSection(_ room: Room) -> some View {
        let me = Session.shared.userId ?? ""
        let others = room.members.map(\.id).filter { $0 != me }
        return VStack(spacing: 14) {
            Text(room.name).font(.reddit(30, .bold)).tracking(3)
            HStack(spacing: 9) {
                ForEach([me] + others, id: \.self) { Avatar(userId: $0, size: 36) }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
    }
}

private struct PaymentInfo: View {
    let payment: Payment?

    var body: some View {
        Group {
            if let payment {
                let amount = NumberText.grouped(payment.amount)
                if payment.amount == payment.amountPaid {
                    banner("check-circle-outline", "¥ \(amount) 支払い済みです", RucQColor.green)
                } else {
                    banner("alert-circle-outline", "¥ \(amount) の支払いが完了していません", EventColor.orange.color)
                }
            } else {
                banner("information-outline", "支払いに関する登録情報はありません", RucQColor.blue)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }

    private func banner(_ icon: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 14) {
            MDIIcon(icon, size: 24, color: .white)
            Text(text).font(.mplus(14)).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(color, in: RoundedRectangle(cornerRadius: 6))
    }
}
