import DesignSystem
import SwiftUI

/// The names of the levels, each under its dot of the "Your level" bar: the first and the last flush with the ends,
/// the others centred. The current level reads brightest; the ones passed, a little less; the ones ahead, faint.
/// Long names (pt-BR: "Intermediário", "Especialista") never touch: a name moves off its dot just enough to keep
/// its distance, and where even that cannot fit the letters close up.
struct LevelNames: View {
    let names: [String]
    /// The current level's place; `names.count` once every level is done, when the last one stays lit.
    let current: Int

    var body: some View {
        ViewThatFits(in: .horizontal) {
            labels(tracking: 1.4)
            labels(tracking: 0.5)
        }
    }

    private func labels(tracking: CGFloat) -> some View {
        UnderDotsLayout {
            ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                let lit = min(current, names.count - 1)
                Text(name.uppercased())
                    .font(UVVAFont.sans(8.5, index == lit ? .medium : .regular))
                    .tracking(tracking)
                    .lineLimit(1)
                    .fixedSize()
                    .opacity(index == lit ? 1 : (index < lit ? 0.6 : 0.4))
            }
        }
    }
}

/// Places each label under one of evenly spread dots, kept inside the row and `minGap` apart from its neighbours.
/// Without a width to fill it asks for the least that keeps them apart, so `ViewThatFits` can choose.
struct UnderDotsLayout: Layout {
    /// The least room between two names, so each reads as its own word.
    var minGap: CGFloat = 14

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let needed = sizes.map(\.width).reduce(0, +) + minGap * CGFloat(max(sizes.count - 1, 0))
        return CGSize(width: proposal.width ?? needed, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        for (subview, x) in zip(subviews, Self.positions(widths: widths, in: bounds.width, minGap: minGap)) {
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY), proposal: .unspecified)
        }
    }

    /// Where each label starts: centred under its dot and inside `width`, then nudged the least that keeps every
    /// pair `minGap` apart.
    static func positions(widths: [CGFloat], in width: CGFloat, minGap: CGFloat) -> [CGFloat] {
        let steps = CGFloat(max(widths.count - 1, 1))
        var xs = widths.enumerated().map { index, labelWidth in
            min(max(width * CGFloat(index) / steps - labelWidth / 2, 0), width - labelWidth)
        }
        // Left to right: each name clears the one before it.
        for index in xs.indices.dropFirst() {
            xs[index] = max(xs[index], xs[index - 1] + widths[index - 1] + minGap)
        }
        // Right to left: back inside the row, still clear of the one after it.
        for index in xs.indices.reversed() {
            let limit = index == xs.count - 1 ? width - widths[index] : xs[index + 1] - minGap - widths[index]
            xs[index] = min(xs[index], limit)
        }
        return xs
    }
}
