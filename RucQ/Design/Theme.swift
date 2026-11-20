import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

enum RucQColor {
    static let background = Color(hex: 0xF6F6F6)
    static let surface = Color.white
    static let primary = Color(hex: 0xFF7300)
    static let primaryLight = Color(hex: 0xFFE5C9)
    static let patternOnPrimary = Color(hex: 0xFF8200)
    static let secondary = Color(hex: 0x444444)
    static let line = Color(hex: 0xC0C0C0)
    static let link = Color(hex: 0x0066FF)
    static let archivedIcon = Color(hex: 0x8D8D8D)
    static let grayBorder = Color(hex: 0xE0E0E0)
    static let fieldBorder = Color(hex: 0x949494)
    static let label = Color(hex: 0x6B6B6B)
    static let avatarPlaceholder = Color(hex: 0xC7C7CC)
    static let errorBanner = Color(hex: 0xB00020)
    static let danger = Color(hex: 0xDE0000)
    static let green = Color(hex: 0x4CAF50)
    static let red = Color(hex: 0xF44336)
    static let grey = Color(hex: 0x9E9E9E)
    static let blue = Color(hex: 0x2196F3)
    static let blueLight = Color(hex: 0xBBDEFB)
    static let pink = Color(hex: 0xFF80AB)
    static let indigo = Color(hex: 0x3F51B5)
    static let gray666 = Color(hex: 0x666666)
    static let organizerBackground = Color(hex: 0xF2F2F7)
    static let organizerLabel = Color(hex: 0x6B6B73)
    static let tocDivider = Color(hex: 0xBFBFBF)
    static let tabTint = Color(hex: 0xFF8D28)
}

extension EventColor {
    var color: Color {
        switch self {
        case .orange: Color(hex: 0xFB8C00)
        case .green: Color(hex: 0x4CAF50)
        case .red: Color(hex: 0xF44336)
        case .blue: Color(hex: 0x2196F3)
        case .purple: Color(hex: 0x9C27B0)
        case .pink: Color(hex: 0xFF80AB)
        }
    }
}

extension CampEvent {
    var color: Color {
        switch self {
        case let .duration(e): e.displayColor.color
        case .official: RucQColor.indigo
        case .moment: .white
        }
    }
}

func roomStatusColor(_ type: RoomStatus.Kind?) -> Color {
    switch type {
    case .active: RucQColor.green
    case .inactive: RucQColor.red
    case nil: RucQColor.grey
    }
}

enum RucQFont {
    enum Family {
        case mplus, reddit, code

        var postScriptName: String {
            switch self {
            case .mplus: "MPLUS2-Thin"
            case .reddit: "RedditSans-Regular"
            case .code: "MPLUSCodeLatin-Regular"
            }
        }
    }

    nonisolated(unsafe) private static var cache: [String: UIFont] = [:]
    private static let lock = NSLock()

    static func uiFont(_ family: Family, _ size: CGFloat, weight: CGFloat) -> UIFont {
        let key = "\(family.postScriptName)-\(size)-\(weight)"
        lock.lock(); defer { lock.unlock() }
        if let f = cache[key] { return f }
        let wghtTag = 0x7767_6874
        let descriptor = UIFontDescriptor(fontAttributes: [
            .name: family.postScriptName,
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wghtTag: weight],
        ])
        let font = UIFont(descriptor: descriptor, size: size)
        cache[key] = font
        return font
    }
}

extension Font {
    static func mplus(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Font(RucQFont.uiFont(.mplus, size, weight: weight.numeric))
    }

    static func reddit(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Font(RucQFont.uiFont(.reddit, size, weight: weight.numeric))
    }

    static func code(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Font(RucQFont.uiFont(.code, size, weight: weight.numeric))
    }
}

extension Font.Weight {
    var numeric: CGFloat {
        switch self {
        case .ultraLight: 200
        case .thin: 100
        case .light: 300
        case .regular: 400
        case .medium: 500
        case .semibold: 600
        case .bold: 700
        case .heavy: 800
        case .black: 900
        default: 400
        }
    }
}

struct MDIIcon: View {
    let name: String
    var size: CGFloat = 24
    var color: Color = .black

    init(_ name: String, size: CGFloat = 24, color: Color = .black) {
        self.name = name
        self.size = size
        self.color = color
    }

    var body: some View {
        Image("mdi-\(name)")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
    }
}

extension View {
    func cardShadow() -> some View {
        shadow(color: .black.opacity(0.12), radius: 2, x: 0, y: 2)
    }
}
