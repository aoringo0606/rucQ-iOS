import SwiftUI

enum MarkdownBlock: Hashable {
    case heading(level: Int, text: String, id: Int)
    case paragraph(String)
    case list(ordered: Bool, items: [String])
    case code(String)
    case quote(String)
    case table(header: [String], rows: [[String]])
    case rule
}

enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var listItems: [String] = []
        var listOrdered = false
        var quote: [String] = []
        var table: [[String]] = []
        var inCode = false
        var code: [String] = []
        var headingCount = 0

        func flushParagraph() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))); paragraph = [] }
        }
        func flushList() {
            if !listItems.isEmpty { blocks.append(.list(ordered: listOrdered, items: listItems)); listItems = [] }
        }
        func flushQuote() {
            if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: "\n"))); quote = [] }
        }
        func flushTable() {
            guard !table.isEmpty else { return }
            if table.count >= 2, isTableSeparator(table[1]) {
                blocks.append(.table(header: table[0], rows: Array(table.dropFirst(2))))
            } else {
                paragraph += table.map { "|" + $0.joined(separator: "|") + "|" }
                flushParagraph()
            }
            table = []
        }
        func flushAll() { flushParagraph(); flushList(); flushQuote(); flushTable() }

        for rawLine in source.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let line = rawLine
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCode {
                    blocks.append(.code(code.joined(separator: "\n"))); code = []; inCode = false
                } else {
                    flushAll(); inCode = true
                }
                continue
            }
            if inCode { code.append(line); continue }
            if trimmed.isEmpty { flushAll(); continue }
            if trimmed.hasPrefix("|") {
                if table.isEmpty { flushAll() }
                table.append(tableCells(trimmed))
                continue
            }
            flushTable()
            if let h = heading(trimmed) {
                flushAll()
                headingCount += 1
                blocks.append(.heading(level: h.0, text: h.1, id: headingCount))
                continue
            }
            if trimmed == "---" || trimmed == "***" || trimmed == "___" { flushAll(); blocks.append(.rule); continue }
            if trimmed.hasPrefix(">") {
                flushParagraph(); flushList()
                quote.append(String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces))
                continue
            }
            if let item = listItem(trimmed) {
                flushParagraph(); flushQuote()
                if !listItems.isEmpty, listOrdered != item.0 { flushList() }
                listOrdered = item.0
                listItems.append(item.1)
                continue
            }
            if !listItems.isEmpty, line.hasPrefix("  ") {
                listItems[listItems.count - 1] += "\n" + trimmed
                continue
            }
            flushList(); flushQuote()
            paragraph.append(trimmed)
        }
        if inCode { blocks.append(.code(code.joined(separator: "\n"))) }
        flushAll()
        return blocks
    }

    private static func heading(_ s: String) -> (Int, String)? {
        var level = 0
        for c in s { if c == "#" { level += 1 } else { break } }
        guard (1...6).contains(level) else { return nil }
        let rest = s.dropFirst(level)
        guard rest.first == " " else { return nil }
        return (level, rest.trimmingCharacters(in: .whitespaces))
    }

    private static func tableCells(_ s: String) -> [String] {
        var body = s.dropFirst()
        if body.hasSuffix("|") { body = body.dropLast() }
        return body.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func isTableSeparator(_ cells: [String]) -> Bool {
        cells.allSatisfy { c in !c.isEmpty && c.allSatisfy { $0 == "-" || $0 == ":" } && c.contains("-") }
    }

    private static func listItem(_ s: String) -> (Bool, String)? {
        for marker in ["- ", "* ", "+ "] where s.hasPrefix(marker) { return (false, String(s.dropFirst(2))) }
        if let dot = s.firstIndex(of: "."), s[..<dot].allSatisfy(\.isNumber), !s[..<dot].isEmpty,
           s[s.index(after: dot)...].hasPrefix(" ") {
            return (true, String(s[s.index(dot, offsetBy: 2)...]))
        }
        return nil
    }

    static func inline(_ s: String) -> AttributedString {
        var a = (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(s)
        for run in a.runs {
            if run.link != nil {
                a[run.range].foregroundColor = RucQColor.link
            }
            if let intent = run.inlinePresentationIntent, intent.contains(.code) {
                a[run.range].font = .code(13, .medium)
                a[run.range].backgroundColor = Color(hex: 0xF0F0F0)
            }
        }
        return a
    }

    static func headings(_ blocks: [MarkdownBlock]) -> [(level: Int, text: String, id: Int)] {
        blocks.compactMap { if case let .heading(l, t, id) = $0 { (l, t, id) } else { nil } }
    }
}

struct MarkdownView: View {
    let blocks: [MarkdownBlock]
    var bodySize: CGFloat = 14
    var lineHeight: CGFloat = 1.4

    init(_ source: String, bodySize: CGFloat = 14, lineHeight: CGFloat = 1.4) {
        blocks = MarkdownParser.parse(source)
        self.bodySize = bodySize
        self.lineHeight = lineHeight
    }

    init(blocks: [MarkdownBlock]) { self.blocks = blocks }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.black)
    }

    private var spacing: CGFloat { bodySize * (lineHeight - 1) }

    @ViewBuilder private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case let .heading(level, text, id):
            let size: CGFloat = [30, 22, 18, 16, 14, 13][level - 1]
            Text(MarkdownParser.inline(text))
                .font(.mplus(size, .bold))
                .tracking(size * 0.05)
                .id("heading-\(id)")
        case let .paragraph(text):
            Text(MarkdownParser.inline(text)).font(.mplus(bodySize)).lineSpacing(spacing)
        case let .list(ordered, items):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(ordered ? "\(i + 1)." : "•")
                        Text(MarkdownParser.inline(item)).lineSpacing(spacing)
                    }
                    .font(.mplus(bodySize))
                }
            }
            .padding(.leading, 6)
        case let .code(text):
            Text(text)
                .font(.code(13, .medium))
                .foregroundStyle(Color(hex: 0xF0F0F0))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0x222222), in: RoundedRectangle(cornerRadius: 4))
        case let .quote(text):
            Text(MarkdownParser.inline(text))
                .font(.mplus(bodySize))
                .foregroundStyle(Color(hex: 0x888888))
                .padding(.leading, 10)
                .overlay(alignment: .leading) { Rectangle().fill(RucQColor.grayBorder).frame(width: 4) }
        case let .table(header, rows):
            let cols = max(header.count, rows.map(\.count).max() ?? 0)
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                tableRow(header, cols: cols, bold: true, background: RucQColor.primaryLight)
                ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                    tableRow(row, cols: cols, bold: false, background: Color(hex: i.isMultiple(of: 2) ? 0xFAFAFA : 0xF0F0F0))
                }
            }
            .font(.mplus(bodySize))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        case .rule:
            Rectangle().fill(Color(hex: 0xCCCCCC)).frame(height: 1).padding(.vertical, 4)
        }
    }

    private func tableRow(_ cells: [String], cols: Int, bold: Bool, background: Color) -> some View {
        SwiftUI.GridRow {
            ForEach(0..<cols, id: \.self) { i in
                Text(MarkdownParser.inline(i < cells.count ? cells[i] : ""))
                    .fontWeight(bold ? .bold : nil)
                    .lineSpacing(spacing)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: bold ? .center : .leading)
                    .background(background)
            }
        }
    }
}
