import SwiftUI
import UIKit

struct MarkdownEditor: View {
    @Binding var text: String
    let color: Color
    @State private var isPreview = false
    @State private var controller = EditorController()

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if isPreview {
                ScrollView {
                    MarkdownView(text)
                        .padding(.vertical, 4)
                }
            } else {
                LineNumberedTextView(text: $text, color: UIColor(color), controller: controller)
            }
            VStack(spacing: 18) {
                Button { isPreview.toggle() } label: {
                    MDIIcon(isPreview ? "square-edit-outline" : "eye", size: 22, color: color)
                }
                .accessibilityIdentifier("previewToggle")
                if !isPreview {
                    Button { controller.enclose("**") } label: { MDIIcon("format-bold", size: 22) }
                    Button { controller.enclose("*") } label: { MDIIcon("format-italic", size: 22) }
                    Button { controller.enclose("~~") } label: { MDIIcon("format-strikethrough", size: 22) }
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

@MainActor
final class EditorController {
    weak var textView: UITextView?
    var onChange: ((String) -> Void)?

    func enclose(_ symbol: String) {
        guard let tv = textView else { return }
        tv.becomeFirstResponder()
        let ns = tv.text as NSString
        let r = tv.selectedRange
        var s = ns.replacingCharacters(in: NSRange(location: r.location + r.length, length: 0), with: symbol)
        s = (s as NSString).replacingCharacters(in: NSRange(location: r.location, length: 0), with: symbol)
        tv.text = s
        let cursor = r.length == 0 ? r.location + symbol.utf16.count : r.location + r.length + 2 * symbol.utf16.count
        tv.selectedRange = NSRange(location: cursor, length: 0)
        onChange?(s)
        tv.delegate?.textViewDidChange?(tv)
    }
}

private struct LineNumberedTextView: UIViewRepresentable {
    @Binding var text: String
    let color: UIColor
    let controller: EditorController

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> GutterTextView {
        let v = GutterTextView()
        v.text = text
        v.font = RucQFont.uiFont(.mplus, 15, weight: 400)
        v.delegate = context.coordinator
        v.accentColor = color
        v.accessibilityIdentifier = "eventDescription"
        controller.textView = v
        controller.onChange = { context.coordinator.parent.text = $0 }
        return v
    }

    func updateUIView(_ v: GutterTextView, context: Context) {
        context.coordinator.parent = self
        if v.text != text { v.text = text }
        v.accentColor = color
        v.setNeedsLayout()
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: LineNumberedTextView
        init(_ p: LineNumberedTextView) { parent = p }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            textView.setNeedsLayout()
        }
    }
}

final class GutterTextView: UITextView {
    var accentColor: UIColor = .systemOrange { didSet { gutter.color = accentColor; gutter.setNeedsDisplay() } }
    private let gutter = GutterView()
    private static let gutterWidth: CGFloat = 26

    init() {
        super.init(frame: .zero, textContainer: nil)
        backgroundColor = .clear
        textContainerInset = UIEdgeInsets(top: 0, left: Self.gutterWidth + 10, bottom: 16, right: 0)
        textContainer.lineFragmentPadding = 0
        gutter.backgroundColor = .clear
        gutter.isUserInteractionEnabled = false
        gutter.textView = self
        addSubview(gutter)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        gutter.frame = CGRect(x: 0, y: contentOffset.y, width: Self.gutterWidth + 1, height: bounds.height)
        gutter.setNeedsDisplay()
    }

    final class GutterView: UIView {
        weak var textView: UITextView?
        var color: UIColor = .systemOrange

        override func draw(_ rect: CGRect) {
            guard let tv = textView else { return }
            let ctx = UIGraphicsGetCurrentContext()
            ctx?.setStrokeColor(color.cgColor)
            ctx?.setLineWidth(1)
            ctx?.setLineDash(phase: 0, lengths: [3, 3])
            ctx?.move(to: CGPoint(x: bounds.maxX - 0.5, y: 0))
            ctx?.addLine(to: CGPoint(x: bounds.maxX - 0.5, y: bounds.maxY))
            ctx?.strokePath()

            let font = RucQFont.uiFont(.reddit, 13, weight: 400)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
            let ns = tv.text as NSString
            let layout = tv.layoutManager
            var line = 1
            var location = 0
            let offsetY = tv.contentOffset.y
            repeat {
                let paragraph = ns.length == 0 ? NSRange(location: 0, length: 0) : ns.paragraphRange(for: NSRange(location: location, length: 0))
                var y: CGFloat = 0
                if ns.length > 0, paragraph.location < ns.length {
                    let glyph = layout.glyphIndexForCharacter(at: paragraph.location)
                    y = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
                } else if ns.length > 0 {
                    y = layout.extraLineFragmentRect.minY
                }
                y += tv.textContainerInset.top - offsetY
                let label = "\(line)" as NSString
                let size = label.size(withAttributes: attrs)
                if y > -20, y < bounds.height {
                    label.draw(at: CGPoint(x: bounds.maxX - 8 - size.width, y: y + 1), withAttributes: attrs)
                }
                line += 1
                location = NSMaxRange(paragraph)
                if paragraph.length == 0 { break }
            } while location < ns.length || (location == ns.length && ns.hasSuffix("\n") && location > 0 && { () -> Bool in
                let g = layout.extraLineFragmentRect.minY + tv.textContainerInset.top - offsetY
                let label = "\(line)" as NSString
                let size = label.size(withAttributes: attrs)
                label.draw(at: CGPoint(x: bounds.maxX - 8 - size.width, y: g + 1), withAttributes: attrs)
                return false
            }())
        }
    }
}
