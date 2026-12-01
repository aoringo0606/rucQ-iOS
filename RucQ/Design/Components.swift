import SwiftUI

struct BackgroundPattern: View {
    enum Variant { case light, primary }
    let variant: Variant

    var body: some View {
        let bg = variant == .primary ? RucQColor.primary : RucQColor.background
        let logo = variant == .primary ? RucQColor.patternOnPrimary : RucQColor.surface
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(bg))
            guard let symbol = context.resolveSymbol(id: 0) else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            context.translateBy(x: center.x + 2000, y: center.y + 2000)
            context.rotate(by: .degrees(-30))
            context.translateBy(x: -4000, y: -4000)
            let tileW: CGFloat = 1400, tileH: CGFloat = 1050
            let logoH: CGFloat = 1400 * 700 / 1700
            for layer in 0..<2 {
                let off = layer == 0 ? CGPoint.zero : CGPoint(x: 700, y: 525)
                var y = off.y - tileH
                while y < 8000 {
                    var x = off.x - tileW
                    while x < 8000 {
                        let rect = CGRect(x: x, y: y + (tileH - logoH) / 2, width: tileW, height: logoH)
                        context.draw(symbol, in: rect)
                        x += tileW
                    }
                    y += tileH
                }
            }
        } symbols: {
            Image("logo-bg")
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(logo)
                .frame(width: 1400, height: 1400 * 700 / 1700)
                .tag(0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct GlassIconButton: View {
    let systemName: String
    var color: Color = .black
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 48, height: 48)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassCircle()
    }
}

struct ProminentIconButton: View {
    let systemName: String
    var color: Color = RucQColor.primary
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(color, in: Circle())
                .shadow(color: Color(hex: 0xFF7300, alpha: 0.3), radius: 3, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.4)
        .disabled(!enabled)
    }
}

struct Avatar: View {
    let userId: String
    var size: CGFloat = 30
    var border: Color? = nil
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                RucQColor.avatarPlaceholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            if let border { Circle().stroke(border, lineWidth: 2).padding(-1) }
        }
        .task(id: userId) {
            image = await AvatarCache.shared.image(for: userId)
        }
        .accessibilityLabel("@\(userId)")
    }
}

struct NavHeader: View {
    let title: String
    let isArchived: Bool
    let onBackToTop: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Image(isArchived ? "camp-icon-archived" : "camp-icon")
                .resizable()
                .frame(width: 54, height: 54)
            Text(title)
                .font(.mplus(24, .bold))
                .foregroundStyle(isArchived ? RucQColor.archivedIcon : RucQColor.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
            Menu {
                Button("トップページに戻る", systemImage: "house", action: onBackToTop)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(RucQColor.primary)
                    .frame(width: 48, height: 48)
                    .contentShape(Circle())
            }
            .glassCircle()
            .accessibilityIdentifier("headerMenu")
        }
        .padding(.leading, 8)
        .padding(.trailing, 14)
        .frame(height: 54)
    }
}

struct RetryView: View {
    let action: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("読み込みに失敗しました")
                .font(.mplus(14, .bold))
            Button(action: action) {
                Text("再試行")
                    .font(.mplus(13, .bold))
                    .foregroundStyle(RucQColor.primary)
                    .padding(.horizontal, 16).padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(RucQColor.primary))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

struct StaleBadge: View {
    let fetchedAt: Date?

    var body: some View {
        if let fetchedAt {
            Text("最終更新 \(DateText.displayDate(fetchedAt))")
                .font(.mplus(11))
                .foregroundStyle(RucQColor.label)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 4)
        }
    }
}

struct LoadingWithText: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView().tint(RucQColor.primary)
            Text(message).font(.mplus(14)).foregroundStyle(RucQColor.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 300)
    }
}

struct EmptyStateView: View {
    let icon: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            MDIIcon(icon, size: 64)
            Text(message).font(.mplus(16, .bold)).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 400)
        .padding(.horizontal, 16)
    }
}

struct UnderlinedField<Content: View>: View {
    let label: String
    var icon: String? = nil
    var hasValue: Bool
    var labelSize: CGFloat = 11
    var showsChevron: Bool = false
    var dimmed: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if hasValue {
                Text(label).font(.mplus(labelSize)).foregroundStyle(RucQColor.label)
            }
            HStack(spacing: 8) {
                if let icon { MDIIcon(icon, size: 20, color: RucQColor.secondary) }
                if hasValue {
                    content()
                } else {
                    Text(label).font(.mplus(16)).foregroundStyle(RucQColor.label)
                }
                Spacer(minLength: 0)
                if showsChevron {
                    Text("▼").font(.system(size: 9)).foregroundStyle(RucQColor.gray666)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 6)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(RucQColor.fieldBorder).frame(height: 1)
        }
        .opacity(dimmed ? 0.5 : 1)
        .contentShape(Rectangle())
    }
}

struct FlatButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct FlowAvatars: View {
    let ids: [String]
    let size: CGFloat
    let spacing: CGFloat

    var body: some View {
        FlowLayout(spacing: spacing) {
            ForEach(ids, id: \.self) { Avatar(userId: $0, size: size) }
        }
    }
}

extension View {
    @ViewBuilder
    func glassCircle() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: .circle)
        } else {
            background(.ultraThinMaterial, in: Circle())
        }
    }

    @ViewBuilder
    func topBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .top, content: bar)
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                bar().background(.bar)
            }
        }
    }
}
