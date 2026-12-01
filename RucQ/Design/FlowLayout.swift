import SwiftUI

struct FlowLayout: Layout {
    var spacing: CGFloat
    var centered = false

    private func rows(_ subviews: Subviews, width: CGFloat) -> [(indices: Range<Int>, width: CGFloat, height: CGFloat)] {
        var rows: [(indices: Range<Int>, width: CGFloat, height: CGFloat)] = []
        var start = 0, x: CGFloat = 0, rowH: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            let size = s.sizeThatFits(.unspecified)
            if i > start, x + spacing + size.width > width {
                rows.append((start..<i, x, rowH))
                start = i; x = 0; rowH = 0
            }
            x += (i > start ? spacing : 0) + size.width
            rowH = max(rowH, size.height)
        }
        if start < subviews.count { rows.append((start..<subviews.count, x, rowH)) }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var x = bounds.minX + (centered ? (bounds.width - row.width) / 2 : 0)
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }
}
