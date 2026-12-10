import SwiftUI

struct WrappingLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = max(1, proposal.width ?? 600)
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let measured = measuredSize(for: subview, maxWidth: width)
            if x > 0, x + measured.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += measured.width + spacing
            rowHeight = max(rowHeight, measured.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = max(1, bounds.width)
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let measured = measuredSize(for: subview, maxWidth: width)
            if x > bounds.minX, x + measured.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(measured))
            x += measured.width + spacing
            rowHeight = max(rowHeight, measured.height)
        }
    }

    private func measuredSize(for subview: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let natural = subview.sizeThatFits(.unspecified)
        if natural.width <= maxWidth {
            return natural
        }
        let constrained = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
        return CGSize(width: min(constrained.width, maxWidth), height: constrained.height)
    }
}
