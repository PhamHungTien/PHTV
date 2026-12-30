import SwiftUI

/// A label on the left and its control on the right. A long label wraps; only
/// when too little is left of it does the control move below.
struct SettingsRowLayout: Layout {
    var spacing: CGFloat = 12
    var minimumLabelWidth: CGFloat = 180

    private func measurement(_ subviews: Subviews, width: CGFloat?) -> (label: CGSize, control: CGSize, stacked: Bool) {
        let label = subviews[0].sizeThatFits(.unspecified)
        let control = subviews[1].sizeThatFits(.unspecified)
        let available = max(0, width ?? (label.width + spacing + control.width))
        let beside = available - spacing - control.width
        let stacked = beside < min(label.width, minimumLabelWidth)
        let labelWidth = stacked ? available : beside
        return (
            subviews[0].sizeThatFits(ProposedViewSize(width: labelWidth, height: nil)),
            subviews[1].sizeThatFits(ProposedViewSize(width: min(available, control.width), height: nil)),
            stacked
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let (label, control, stacked) = measurement(subviews, width: proposal.width)
        return CGSize(
            width: proposal.width ?? (label.width + spacing + control.width),
            height: stacked ? label.height + spacing + control.height : max(label.height, control.height)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let (label, control, stacked) = measurement(subviews, width: bounds.width)
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: stacked ? bounds.minY : bounds.midY - label.height / 2),
            proposal: ProposedViewSize(label)
        )
        subviews[1].place(
            at: CGPoint(
                x: bounds.maxX - control.width,
                y: stacked ? bounds.minY + label.height + spacing : bounds.midY - control.height / 2
            ),
            proposal: ProposedViewSize(control)
        )
    }
}
