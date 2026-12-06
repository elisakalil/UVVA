import DesignSystem
import SwiftUI

/// A wine a friend sent (FRI-R11c), as a glass ticket in the "Sent to you" strip: its match with the user's map in
/// large on the left, then the wine's whole name, on more lines when it needs them, and "from Marina" under it.
/// Its glass keeps it apart from the friends' rows.
struct ReceivedWineCard: View {
    var resources: FriendsResourcesUIModel
    var row: ReceivedWineRowUIModel
    var onOpen: () -> Void
    var onDismiss: () -> Void

    /// Past this a name goes onto another line rather than stretching the ticket across the screen.
    static let maxTextWidth: CGFloat = 170

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 16) {
                if let match = row.matchText {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(match)
                            .font(UVVAFont.sans(26, .ultraLight))
                            .monospacedDigit()
                        Text(resources.matchText)
                            .font(UVVAFont.sans(10, .thin))
                            .opacity(0.6)
                    }
                    .fixedSize()
                }
                WidthUpTo(Self.maxTextWidth) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.wineName)
                            .font(UVVAFont.sans(15))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(row.fromText)
                            .font(UVVAFont.sans(11.5))
                            .opacity(0.6)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.leading, 20)
            .padding(.trailing, 22)
            .padding(.vertical, 14)
            .frame(maxHeight: .infinity)
            .background { FrostedGlass(radius: UVVARadius.card) }
            .contentShape(RoundedRectangle(cornerRadius: UVVARadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.title)
        .accessibilityValue([row.wineName, row.matchText.map { "\($0) \(resources.matchText)" }]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(resources.seeOnYourMapText)
        .padding(.top, 16)
        .padding(.trailing, 6)
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: resources.dismissIcon)
                    .font(.system(size: 12, weight: .light))
                    .frame(width: 24, height: 24)
                    .background { FrostedGlass(radius: 12).clipShape(Circle()) }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(resources.removeReceivedText)
        }
    }
}

/// Its content as wide as it wants up to `maxWidth`, and wrapped onto more lines past it. In a horizontal scroll
/// nothing offers a width, so a plain `frame(maxWidth:)` would leave the text on one line, cut.
private struct WidthUpTo: Layout {
    var maxWidth: CGFloat

    init(_ maxWidth: CGFloat) { self.maxWidth = maxWidth }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        return content.sizeThatFits(ProposedViewSize(width: width(of: content, proposal), height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let content = subviews.first else { return }
        content.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                      proposal: ProposedViewSize(width: bounds.width, height: nil))
    }

    private func width(of content: LayoutSubview, _ proposal: ProposedViewSize) -> CGFloat {
        min(content.sizeThatFits(.unspecified).width, maxWidth, proposal.width ?? .infinity)
    }
}
