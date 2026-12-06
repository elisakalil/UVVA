import CoreUI
import DesignSystem
import SwiftUI

/// FRI-R15a: the table, for two or for a group, in a sheet over the hills that opens at 82% of the screen: the menu
/// card, the wines picked, hidden until "Expand", and how to make each dish, open; "Share" with "Save for later" under
/// it (FRI-R15b) fixed at the foot, over a faint shade of the sheet's own background, while they scroll under them.
/// A kept table opens read only, with neither, and a trash across from its title that asks before taking it away.
struct TableSheet: View {
    /// "You & Marina", "The 4 of you".
    var guests: String
    /// "Read from both palate maps · UVVA", "Read from all 4 palate maps · UVVA".
    var footer: String
    /// Nil while the bottles are worked out.
    var bottles: [TableBottleUIModel]?
    var recipes: [TableRecipeUIModel]?
    var canShare: Bool
    var table: TableResourcesUIModel
    var dinner: DinnerResourcesUIModel
    var onShare: (ShareFormat) -> Void
    /// FRI-R15b: "Save for later"; nil for a kept table, which opens read only, with no buttons at its foot.
    var onSave: (() -> Void)?
    var isSaved = false
    /// FRI-R15b: the trash across from the title of a kept table; nil shows none.
    var onDelete: (() -> Void)?

    @State private var detent = Self.openDetent
    /// "Selected wines" opens collapsed and "How to make it" expanded, each time the sheet does.
    @State private var isRecipesExpanded = true
    @State private var isWinesExpanded = false
    /// Where the sheet's background sits on screen, so "Save for later" can be filled with the part behind it.
    @State private var backgroundFrame: CGRect?
    /// "Delete this dinner?" is open, and the answer was Delete: the table goes once the question has closed, so
    /// the two sheets don't leave at once.
    @State private var isConfirmingDelete = false
    @State private var isDeleteConfirmed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TableMenuSection(resources: table, intro: nil, guests: guests, footer: footer, bottles: bottles,
                                 canShare: canShare, onShare: onShare, brushTitle: true, showsShares: false,
                                 savedText: isSaved ? table.savedText : nil,
                                 onDelete: onDelete.map { _ in askToDelete })
                if let bottles, !bottles.isEmpty {
                    sectionHeader(dinner.selectedWinesText, isExpanded: $isWinesExpanded)
                        .padding(.top, Self.sectionGap - 12)
                        .transition(.opacity)
                    if isWinesExpanded {
                        // No hairlines: the wines are parted by space alone.
                        VStack(spacing: 36) {
                            ForEach(bottles) { bottle in TableWineCard(bottle: bottle) }
                        }
                        .padding(.top, 24)
                        .padding(.bottom, 8)
                        .transition(.opacity)
                    }
                }
                if let recipes, !recipes.isEmpty {
                    sectionHeader(dinner.howToMakeText, isExpanded: $isRecipesExpanded)
                        .padding(.top, Self.sectionGap - 12)
                        .transition(.opacity)
                    if isRecipesExpanded {
                        // As the wines: no hairlines, the recipes parted by space alone.
                        VStack(spacing: 36) {
                            ForEach(recipes) { recipe in TableRecipeCard(recipe: recipe, resources: dinner) }
                        }
                        .padding(.top, 24)
                        .padding(.bottom, 8)
                        .transition(.opacity)
                    }
                }
            }
            .padding(.horizontal, 26)
            .padding(.top, 40)
            .padding(.bottom, 40)
            .animation(.easeOut(duration: 0.3), value: recipes)
            .animation(.easeOut(duration: 0.3), value: bottles)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeFade(12, throughBottomInset: true)
        // FRI-R21: the share screen opens on the invite, and offers the Story and Save image too.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onSave {
                VStack(spacing: 10) {
                    // Both light up as the menu comes in, at the pace the grape curtain leaves its card.
                    ActionButton(table.shareButtonText, isEnabled: canShare) { onShare(.whatsApp) }
                        .enablingAnimation(.cardCurtainFadeOut)
                    // Once kept, the button leaves; "Saved" shows across from the title instead.
                    if !isSaved {
                        ActionButton(table.saveForLaterText, style: .outline, isEnabled: canShare, action: onSave)
                            .enablingAnimation(.cardCurtainFadeOut)
                            // Clear to look at, but filled with the sheet's own background, so the wines and
                            // recipes scrolling under it don't show through.
                            .background {
                                if let backgroundFrame {
                                    PageBackgroundPiece(photo: Self.photo, veiled: true, pageFrame: backgroundFrame)
                                        .clipShape(Capsule())
                                }
                            }
                            .transition(.opacity)
                    }
                }
                .animation(.easeOut(duration: 0.25), value: isSaved)
                .padding(.horizontal, 26)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background { footShade }
            }
        }
        .foregroundStyle(UVVAColor.creamFill)
        // The glass shows the hills it scrolls over, as on the screen under it.
        .environment(\.glassPhoto, .hills)
        .sheet(isPresented: $isConfirmingDelete, onDismiss: {
            if isDeleteConfirmed { isDeleteConfirmed = false; onDelete?() }
        }) {
            CellarPaperSheet(title: table.deleteDinnerTitleText, message: table.deleteDinnerBodyText,
                             primary: table.deleteText, secondary: table.cancelText,
                             onPrimary: { isDeleteConfirmed = true; isConfirmingDelete = false },
                             onSecondary: { isConfirmingDelete = false })
        }
        .presentationDetents([Self.openDetent, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground {
            PageBackground(photo: Self.photo, veiled: true)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { backgroundFrame = $0 }
        }
    }

    /// "Delete this dinner?" opens over the table at its full height: over a sheet not at its full height, the
    /// system hides the sheet under the question.
    private func askToDelete() {
        withAnimation(.easeOut(duration: 0.25)) { detent = .large }
        isConfirmingDelete = true
    }

    /// The sheet's own background behind the buttons at its foot, faint at the top and fuller towards the bottom,
    /// so what scrolls under them fades out instead of running into them.
    @ViewBuilder private var footShade: some View {
        if let backgroundFrame {
            PageBackgroundPiece(photo: Self.photo, veiled: true, pageFrame: backgroundFrame)
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                                           .init(color: .black.opacity(0.6), location: 0.35),
                                           .init(color: .black.opacity(0.85), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                // Starts a little above the buttons and runs to the sheet's edge.
                .padding(.top, -28)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    /// A section's title and the pill that shows or hides it, as "Reading by reading" of the group table.
    private func sectionHeader(_ title: String, isExpanded: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 12) {
            FriendsCardTitle(text: title)
            Spacer(minLength: 0)
            Button { withAnimation(.easeOut(duration: 0.25)) { isExpanded.wrappedValue.toggle() } } label: {
                PillLabel(text: isExpanded.wrappedValue ? dinner.collapseText : dinner.expandText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(isExpanded.wrappedValue ? dinner.collapseText : dinner.expandText)
        }
    }

    private static let sectionGap: CGFloat = 52
    private static var photo: Image { UVVAPhoto.hills }
    private static let openDetent = PresentationDetent.fraction(0.82)
}

/// A bottle of the table and why it was picked (FRI-R15a "Selected wines"): the wine and its course ("3 Castas Red ·
/// STARTER"), the producer, why it suits the table and the dish, and the grapes and region in chips. No card and no
/// hairline: parted by space.
struct TableWineCard: View {
    var bottle: TableBottleUIModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            (Text(bottle.wineName).font(UVVAFont.sans(17))
                + Text(verbatim: "  ·  ").font(UVVAFont.sans(11)).foregroundStyle(UVVAColor.creamFill.opacity(0.6))
                + Text(bottle.courseText.uppercased()).font(UVVAFont.sans(9, .medium)).tracking(2)
                    .foregroundStyle(UVVAColor.creamFill.opacity(0.6)))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !bottle.producer.isEmpty {
                Text(bottle.producer)
                    .font(UVVAFont.sans(12.5, .light))
                    .opacity(0.6)
                    .padding(.top, 4)
            }
            Text(bottle.why)
                .font(UVVAFont.sans(12.5))
                .lineSpacing(4)
                .opacity(0.72)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            if !chips.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 8) {
                    ForEach(chips, id: \.self) { Chip(text: $0) }
                }
                .padding(.top, 14)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The grapes, then the region.
    private var chips: [String] {
        var chips = bottle.grapes
        if !bottle.region.isEmpty && !chips.contains(bottle.region) { chips.append(bottle.region) }
        return chips
    }
}

/// A course of the table and how to make its dish (FRI-R15a): the course over the dish ("STARTER", "Watermelon
/// salad"), what you need in chips and the method. No card and no hairline: parted by space.
struct TableRecipeCard: View {
    var recipe: TableRecipeUIModel
    var resources: DinnerResourcesUIModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(recipe.courseText.uppercased())
                .font(UVVAFont.sans(9, .medium))
                .tracking(2)
                .opacity(0.6)
            Text(recipe.title)
                .font(UVVAFont.sans(17))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
            if !recipe.ingredients.isEmpty {
                label(resources.ingredientsText).padding(.top, 16)
                // In chips, as the wines' grapes and region: what to buy at a glance.
                FlowLayout(spacing: 6, lineSpacing: 8) {
                    ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { _, item in Chip(text: item) }
                }
                .padding(.top, 12)
                .accessibilityElement(children: .combine)
            }
            if !recipe.steps.isEmpty {
                label(resources.methodText).padding(.top, 20)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 11) {
                            Text(String(index + 1))
                                .font(UVVAFont.sans(11, .light))
                                .opacity(0.7)
                                .frame(width: 15, alignment: .leading)
                            Text(step)
                                .font(UVVAFont.sans(12.5, .light))
                                .lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(UVVAFont.sans(9, .medium))
            .tracking(2)
            .opacity(0.55)
            .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
#Preview {
    let model = MockFriendProfileViewModel(isTableOpen: true).uiModel
    Color.clear.sheet(isPresented: .constant(true)) {
        TableSheet(guests: model.guestsText, footer: model.resources.menuFooterText, bottles: model.bottles,
                   recipes: model.recipes, canShare: model.share != nil, table: model.resources.table,
                   dinner: model.resources.dinner, onShare: { _ in }, onSave: {})
    }
}
#endif
