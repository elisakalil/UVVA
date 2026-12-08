import DesignSystem
import SwiftUI

/// "The perfect dinner" (FRI-R15): what it is, the menu on its glass card, and the three ways to share it (FRI-R21).
struct TableMenuSection: View {
    var resources: TableResourcesUIModel
    /// Nil: the title alone, as in the table sheet of a friend (FRI-R15a).
    var intro: String?
    /// "You & Marina", "The 4 of you".
    var guests: String
    var footer: String
    var bottles: [TableBottleUIModel]?
    var canShare: Bool
    /// The shape the share screen opens on.
    var onShare: (ShareFormat) -> Void
    /// The title in the brush lettering, as every part of a friend's Compatibility (FRI-R12).
    var brushTitle = false
    /// The shares under the card; the table sheet puts them at its foot instead, after the recipes (FRI-R15a).
    var showsShares = true
    /// FRI-R15b: "Saved", across from the title, once the table was kept with "Save for later".
    var savedText: String?
    /// FRI-R15b: a kept table shows a trash across from the title, which takes it away; nil shows none.
    var onDelete: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                if brushTitle {
                    FriendsCardTitle(text: resources.perfectDinnerText)
                } else {
                    FriendsSectionLabel(text: resources.perfectDinnerText)
                }
                Spacer(minLength: 0)
                if let savedText {
                    Text(savedText.uppercased())
                        .font(UVVAFont.sans(9, .medium))
                        .tracking(2)
                        .opacity(0.7)
                        .transition(.opacity)
                }
                if let onDelete { deleteButton(onDelete) }
            }
            .animation(.easeOut(duration: 0.25), value: savedText)
            if let intro {
                Text(intro)
                    .font(UVVAFont.sans(12.5))
                    .lineSpacing(3)
                    .opacity(0.55)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            card.padding(.top, 16)
            if showsShares {
                TableSharePills(resources: resources, canShare: canShare, onShare: onShare).padding(.top, 10)
            }
        }
    }

    /// A round outlined button with only the trash, in the line of the share pills.
    private func deleteButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 14, weight: .regular))
                .opacity(0.85)
                .frame(width: 38, height: 38)
                .overlay { Circle().strokeBorder(UVVAColor.creamFill.opacity(0.35), lineWidth: 0.5) }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(resources.deleteDinnerText)
    }

    /// The menu: the guests in the brush lettering ("You & Marina"), the three courses and the footer. While the
    /// bottles are read, the card is empty under the grape curtain, as the Home's cards (HOME-R10c).
    private var card: some View {
        let isLoading = bottles == nil
        return VStack(spacing: 0) {
            Text(guests)
                .font(UVVAFont.whiteGrape(26))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                .cardContentHidden(isLoading)
            TableBottlesState(resources: resources, bottles: bottles) { bottles in
                // A grid, so the courses' column is as wide as its longest name, on one line ("PRATO PRINCIPAL").
                Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 34) {
                    ForEach(bottles) { bottle in course(bottle) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 16)
            }
            .padding(.top, 40)
            Text(footer.uppercased())
                .font(UVVAFont.sans(9, .regular))
                .tracking(2)
                .opacity(0.8)
                .multilineTextAlignment(.center)
                .padding(.top, 24)
                .cardContentHidden(isLoading)
        }
        .padding(.horizontal, 24)
        .padding(.top, 36)
        .padding(.bottom, 30)
        .background { FrostedGlass(radius: 0) }
        .cardCurtain(isLoading, radius: 0)
        // The menu grows to its courses at the pace the curtain leaves. Alone in its sheet, with no glass shared
        // with others, its whole card can follow the curtain.
        .animation(.cardCurtainFadeOut, value: isLoading)
    }

    /// FRI-R15: the course, then the dish, what the menu is about, and under it the bottle poured with it.
    private func course(_ bottle: TableBottleUIModel) -> some View {
        GridRow {
            Text(bottle.courseText.uppercased())
                .font(UVVAFont.sans(7.5, .regular))
                .tracking(1.8)
                .opacity(0.8)
                .lineLimit(1)
                .fixedSize()
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 8) {
                Text(bottle.dishTitle)
                    .font(UVVAFont.sans(15, .regular))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(bottle.producer.isEmpty ? bottle.wineName : "\(bottle.wineName), \(bottle.producer)")
                    .font(UVVAFont.sans(11.5, .regular))
                    .lineSpacing(2)
                    .opacity(0.82)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The three ways to share a table (FRI-R21): WhatsApp and Instagram in outline, Save image solid.
struct TableSharePills: View {
    var resources: TableResourcesUIModel
    var canShare: Bool
    var onShare: (ShareFormat) -> Void

    var body: some View {
        HStack(spacing: 8) {
            sharePill(resources.whatsAppText, isSolid: false) { onShare(.whatsApp) }
            sharePill(resources.instagramText, isSolid: false) { onShare(.story) }
            sharePill(resources.saveImageText, isSolid: true) { onShare(.story) }
        }
        .disabled(!canShare)
        .opacity(canShare ? 1 : 0.4)
    }

    private func sharePill(_ title: String, isSolid: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.uppercased())
                .font(UVVAFont.sans(8.5, .semibold))
                .tracking(2)
                .lineLimit(1)
                .foregroundStyle(isSolid ? UVVAColor.mossDeep : UVVAColor.creamFill.opacity(0.8))
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background {
                    Capsule()
                        .fill(UVVAColor.creamFill.opacity(isSolid ? 0.92 : 0))
                        .overlay(Capsule().strokeBorder(UVVAColor.creamFill.opacity(isSolid ? 0 : 0.35), lineWidth: 0.5))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
