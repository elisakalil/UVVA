import DesignSystem
import SwiftUI

/// A friend's card of wines, "Picks for [name]" (FRI-R11) and "Open this together" (FRI-R12), as the Home's
/// "Wines for your palate": the title in the brush lettering, then each wine and its producer, and under it only the
/// reading and how strong. Each wine opens Friend Wine. While the wines are worked out, the card keeps the room of
/// about three wines under the grape curtain, as the Home's cards (HOME-R10c).
struct FriendWinesCard: View {
    var title: String
    /// Nil while the wines are worked out.
    var rows: [WineCardRowUIModel]?
    var loadingText = ""
    var emptyText = ""
    var onOpen: (String) -> Void

    /// About three wines, so the card opens near the size it will have.
    static var loadingHeight: CGFloat { 228 }

    private var isLoading: Bool { rows == nil }

    var body: some View {
        FrostedCard(radius: UVVARadius.hero, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(UVVAFont.redGrapes(21))
                    .textCase(.uppercase)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, 26)
                    .padding(.trailing, 44)
                    .padding(.top, 18)
                    .padding(.bottom, 14)
                if let rows {
                    if rows.isEmpty {
                        note(Text(emptyText))
                    } else {
                        ForEach(rows) { row in
                            if row.id != rows.first?.id {
                                Rectangle().fill(Color.white.opacity(0.14)).frame(height: 0.5).padding(.horizontal, 26)
                            }
                            Button { onOpen(row.id) } label: { wine(row) }
                                .buttonStyle(.plain)
                        }
                    }
                } else {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.loadingHeight)
                }
            }
            .padding(.vertical, 8)
        }
        .environment(\.cardIsLoading, isLoading)
        // The content and the curtain are hidden from VoiceOver while the card loads: it reads what is happening.
        .overlay {
            if isLoading {
                Color.clear
                    .allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityLabel(loadingText)
            }
        }
    }

    private func wine(_ row: WineCardRowUIModel) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(row.title)
                    .font(UVVAFont.sans(14.5, .medium))
                    .fixedSize(horizontal: false, vertical: true)
                // Lighter than the Home's caption: the wine leads, the reading follows.
                Text(row.axisText.uppercased())
                    .font(UVVAFont.sans(8, .regular))
                    .tracking(2.6)
                    .opacity(0.8)
                    .padding(.top, 10)
            }
            Spacer(minLength: 0)
            if let match = row.match {
                Text("\(Text(match.percent, format: .number))\(Text(verbatim: "%").font(UVVAFont.sans(11, .ultraLight)))")
                    .font(UVVAFont.sans(19, .ultraLight))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(.white.opacity(0.9))
                    .accessibilityLabel(match.accessibilityLabel)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .light))
                .accessibilityHidden(true)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func note(_ content: some View) -> some View {
        content
            .font(UVVAFont.sans(12.5))
            .opacity(0.75)
            .padding(.horizontal, 26)
            .padding(.vertical, 16)
    }
}
