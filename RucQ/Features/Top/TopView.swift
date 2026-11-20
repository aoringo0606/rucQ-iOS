import SwiftUI

struct TopView: View {
    let onOpen: (Camp) -> Void
    let onRetry: () -> Void
    private let store = Store.shared

    var body: some View {
        ZStack {
            BackgroundPattern(variant: .primary)
            ScrollView {
                VStack(spacing: 0) {
                    Image("logo-white")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 273, height: 104)
                    content
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.vertical, 64)
                .containerRelativeFrame(.vertical, alignment: .center) { h, _ in h }
            }
            .scrollBounceBehavior(.basedOnSize)
            .refreshable { await store.camps.load(force: true) }
        }
        .overlay(alignment: .bottom) {
            Text("rucQ-iOS v\(AppConfig.version)")
                .font(.mplus(15))
                .foregroundStyle(.white)
                .padding(.bottom, 4)
        }
    }

    @ViewBuilder private var content: some View {
        if let latest = store.latestCamp {
            HStack(spacing: 0) {
                Button { onOpen(latest) } label: {
                    HStack(spacing: 0) {
                        Text(latest.name)
                            .font(.mplus(17, .bold))
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text("\(DateText.dayNoPad(latest.startDate)) - \(DateText.dayNoPad(latest.endDate))")
                            .font(.mplus(15))
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("latestCamp")
                Menu {
                    ForEach(store.publishedCamps.filter { !$0.isEnded() }) { camp in
                        Button { onOpen(camp) } label: {
                            Text(camp.name)
                            Text("\(DateText.dayNoPad(camp.startDate)) - \(DateText.dayNoPad(camp.endDate))")
                        }
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.leading, 10)
                        .padding(.trailing, 12)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("campMenu")
            }
            .foregroundStyle(Color(hex: 0x1A1A1A))
            .padding(.leading, 12)
            .frame(width: 315, height: 40)
            .background(.white, in: RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(0.2), radius: 3, x: 0, y: 2)
            .padding(.top, 30)

            let archives = Array(store.publishedCamps.dropFirst())
            if !archives.isEmpty {
                Text("合宿アーカイブ")
                    .font(.mplus(17, .bold))
                    .foregroundStyle(.white)
                    .padding(.top, 34)
                VStack(spacing: 12) {
                    ForEach(archives) { camp in
                        Button { onOpen(camp) } label: {
                            HStack {
                                Text(camp.name).font(.mplus(17)).lineLimit(1)
                                Spacer(minLength: 8)
                                Text("\(DateText.dayNoPad(camp.startDate)) - \(DateText.dayNoPad(camp.endDate))")
                                    .font(.mplus(15))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 15)
                            .frame(width: 315, height: 40)
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(.white, lineWidth: 2))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 32)
            }
        } else if store.camps.value != nil {
            HStack(spacing: 14) {
                Image("mdi-close-circle").resizable().frame(width: 24, height: 24)
                Text("最新の合宿が見つかりませんでした。\n管理者にお問い合わせください")
                    .font(.mplus(14))
                    .lineSpacing(7)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(width: 358)
            .background(RucQColor.errorBanner, in: RoundedRectangle(cornerRadius: 6))
            .padding(.top, 32)
        } else if store.camps.showsRetry {
            Button(action: onRetry) {
                Text("再試行")
                    .font(.mplus(15, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20).padding(.vertical, 8)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(.white, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .padding(.top, 32)
        } else {
            ProgressView().tint(.white).padding(.top, 32)
        }
    }
}
