import SwiftUI

struct ActivitiesView: View {
    let camp: Camp
    let onOpenRollCall: (Int) -> Void
    private var store: Store { .shared }

    var body: some View {
        let remote = store.activities(camp.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if remote.showsStale { StaleBadge(fetchedAt: remote.fetchedAt) }
                if remote.showsRetry {
                    RetryView { Task { await remote.load(force: true) } }
                } else if let list = remote.value {
                    if list.isEmpty {
                        EmptyStateView(icon: "email-outline", message: "\(camp.name)のアクティビティはまだありません")
                    }
                    ForEach(days(list), id: \.0) { day, items in
                        Text(DateText.monthDayNoPad(day))
                            .font(.reddit(18, .bold))
                            .padding(.top, 8)
                        ForEach(items) { activity in
                            ActivityRow(activity: activity, onOpenRollCall: onOpenRollCall)
                        }
                    }
                } else {
                    LoadingWithText(message: "アクティビティを読み込み中…")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .refreshable { await remote.load(force: true) }
        .task { await remote.load(campEnded: camp.isEnded()) }
    }

    private func days(_ list: [Activity]) -> [(Date, [Activity])] {
        let grouped = Dictionary(grouping: list) { DateText.startOfDayJST($0.time) }
        return grouped.keys.sorted(by: >).map { key in (key, grouped[key]!.sorted { $0.time > $1.time }) }
    }
}

private struct ActivityRow: View {
    let activity: Activity
    let onOpenRollCall: (Int) -> Void

    private var style: (color: Color, pale: Color?, icon: String) {
        switch activity.type {
        case .roomCreated: (RucQColor.pink, nil, "view-grid")
        case .paymentCreated, .paymentAmountChanged, .paymentPaidChanged: (RucQColor.green, nil, "currency-jpy")
        case .rollCallCreated: (RucQColor.primary, RucQColor.primaryLight, "hand-back-left-outline")
        case .questionCreated: (RucQColor.blue, RucQColor.blueLight, "format-list-checks")
        }
    }

    private var isActive: Bool {
        switch activity.type {
        case .rollCallCreated: activity.isSubject ?? false
        case .questionCreated: activity.needsResponse ?? false
        default: true
        }
    }

    var body: some View {
        let s = style
        let leadBG = isActive ? s.color : (s.pale ?? s.color)
        let leadFG = isActive ? Color.white : s.color
        HStack(spacing: 0) {
            VStack(spacing: 2) {
                Text(DateText.timeNoPad(activity.time)).font(.reddit(10, .bold))
                MDIIcon(s.icon, size: 22, color: leadFG)
            }
            .foregroundStyle(leadFG)
            .padding(.vertical, 6)
            .frame(width: 40, height: 60, alignment: .top)
            .background(leadBG)

            HStack(spacing: 12) {
                content(s.color)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        }
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .cardShadow()
    }

    @ViewBuilder private func content(_ color: Color) -> some View {
        switch activity.type {
        case .roomCreated:
            plain("部屋情報が公開されました", color)
        case .paymentCreated:
            plain("\(NumberText.grouped(activity.amount ?? 0)) 円の支払いが作成されました", color)
        case .paymentAmountChanged:
            plain("支払い金額が \(NumberText.grouped(activity.amount ?? 0)) 円に変更されました", color)
        case .paymentPaidChanged:
            plain("合宿係が \(NumberText.grouped(activity.amount ?? 0)) 円の振込を確認しました", color)
        case .rollCallCreated:
            let subject = activity.isSubject ?? false
            let answered = activity.answered ?? false
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.name ?? "").font(.mplus(14)).foregroundStyle(color)
                if subject && answered {
                    caption("check", RucQColor.green, "回答済み")
                } else if subject {
                    caption("alert-circle-outline", RucQColor.red, "未回答")
                } else {
                    caption("minus-circle-outline", RucQColor.grey, "対象外")
                }
            }
            Spacer(minLength: 0)
            let needsAnswer = subject && !answered
            Button { if let id = activity.rollCallId { onOpenRollCall(id) } } label: {
                Text(needsAnswer ? "回答する" : "確認する")
                    .font(.mplus(13, .bold))
                    .tracking(1.3)
                    .foregroundStyle(needsAnswer ? .white : RucQColor.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, needsAnswer ? 7 : 6)
                    .background(needsAnswer ? RucQColor.primary : .clear, in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(needsAnswer ? .clear : RucQColor.primary))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("rollCall-\(activity.rollCallId ?? 0)")
        case .questionCreated:
            let needs = activity.needsResponse ?? false
            VStack(alignment: .leading, spacing: 2) {
                Text("回答項目「\(activity.name ?? "")」").font(.mplus(14)).foregroundStyle(color)
                if needs {
                    caption("alert-circle-outline", RucQColor.red, "未回答")
                } else {
                    caption("check", RucQColor.green, "回答済み")
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Text(DateText.monthDayNoPad(DateText.jstDate(activity.due ?? ""))).font(.reddit(14, .bold))
                MDIIcon("clock-time-four-outline", size: 15, color: needs ? RucQColor.red : RucQColor.blue)
            }
            .foregroundStyle(needs ? RucQColor.red : RucQColor.blue)
        }
    }

    private func plain(_ text: String, _ color: Color) -> some View {
        Text(text).font(.mplus(15)).foregroundStyle(color).lineSpacing(4)
    }

    private func caption(_ icon: String, _ color: Color, _ text: String) -> some View {
        HStack(spacing: 3) {
            MDIIcon(icon, size: 13, color: color)
            Text(text).font(.mplus(10, .bold)).foregroundStyle(.black)
        }
    }
}
