import SwiftUI

struct GuidebookView: View {
    let camp: Camp

    var body: some View {
        let blocks = MarkdownParser.parse(camp.guidebook)
        let headings = MarkdownParser.headings(blocks)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("目次").font(.mplus(14, .bold))
                        Rectangle().fill(RucQColor.tocDivider).frame(height: 1)
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(headings, id: \.id) { h in
                                Button {
                                    withAnimation { proxy.scrollTo("heading-\(h.id)", anchor: .center) }
                                } label: {
                                    Text(String(MarkdownParser.inline(h.text).characters))
                                        .font(.mplus(h.level == 1 ? 14 : 13, h.level == 1 ? .medium : .regular))
                                        .foregroundStyle(h.level == 1 ? Color.black : RucQColor.gray666)
                                        .padding(.leading, CGFloat(h.level - 1) * 12)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.leading, 4)
                        .padding(.top, 14)
                    }
                    Spacer().frame(height: 44)
                    MarkdownView(blocks: blocks)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
    }
}
