import Core
import DesignSystem
import SwiftUI

/// The cards under the floating header.
struct HomeContent: View {
    var model: HomeContentUIModel
    var resources = HomeResourcesUIModel()
    /// The area the tour points at, if any: the scroll follows it.
    var tourTarget: String?
    var cellarWineKeys: Set<String> = []
    var isRefreshingMatches = false
    var isReloading = false
    var onInvite: () -> Void
    var onOpenLesson: (HomeLessonSuggestion) -> Void = { _ in }
    var onOpenCourse: (String) -> Void = { _ in }
    var onOpenLearn: (CourseKind) -> Void = { _ in }
    var onOpenWine: (WineSheetModel) -> Void = { _ in }
    var onOpenGlassMap: () -> Void = {}
    var onScan: () -> Void = {}
    var onOpenFriends: () -> Void = {}
    var onOpenFriendMatch: (String) -> Void = { _ in }
    var onOpenMapHistory: () -> Void = {}

    @State private var scroll = HeaderScrollModel()
    /// Where, on screen, the middle of the scan at the top of the list and the foot of the header are: once the scan
    /// slides under the header, the header shows its own (HOME-R03).
    @State private var scanMiddle = CGFloat.infinity
    @State private var headerBottom: CGFloat = 0
    static let topID = "home.top"
    /// HOME-R10c: a read that brings a card, takes one away or changes the size of one reflows the page gently,
    /// while the curtains are still up; they lift once every card is in its place (`HomeViewModel.reflowDuration`).
    /// The glass behind each card follows it (`glassPaneID`), so card, glass and curtain move as one.
    static let reflow = Animation.smooth(duration: 0.45)
    /// A card that leaves fades quickly, before its neighbours reach its place; one that comes waits for them to make
    /// room, then fades in. Faded in place for the whole reflow, the two were seen one over the other.
    private static let cardTransition = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.3).delay(0.2)),
        removal: .opacity.animation(.easeOut(duration: 0.15))
    )

    private var rows: [[HomeCardModel]] {
        var rows: [[HomeCardModel]] = []
        for card in model.cards {
            if card.isHalfWidth, let last = rows.last, last.count == 1, last[0].isHalfWidth {
                rows[rows.count - 1].append(card)
            } else {
                rows.append([card])
            }
        }
        return rows
    }

    var body: some View {
        ZStack(alignment: .top) {
            PageBackground()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: UVVASpace.card) {
                        Color.clear.frame(height: HomeHeader.fullHeight + HomeHeader.cardsGap).id(Self.topID)
                        scanButton
                        ForEach(rows, id: \.[0].kind) { row in
                            if row[0].isHalfWidth {
                                HStack(spacing: 14) {
                                    ForEach(row, id: \.kind) {
                                        squareCard($0)
                                            .transition(Self.cardTransition)
                                    }
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(Self.cardTransition)
                            } else {
                                card(row[0])
                                    .transition(Self.cardTransition)
                            }
                        }
                        footer
                    }
                    .padding(.horizontal, UVVASpace.gutter)
                    .padding(.bottom, 40)
                    .glassPanes(rimOpacity: 0.5)
                }
                .glassBackdrop()
                // Around the backdrop too, so the glass of each card moves with it. Under the curtains every change
                // of the read is hidden but the layout, so all of it can follow; out of them only cards coming or
                // going move the page, and what the cards show is left alone.
                // The inner one wins: cards coming or going always reflow, even when the outer one stays still.
                .animation(Self.reflow, value: model.cards.map(\.kind))
                .animation(isReloading || isRefreshingMatches ? Self.reflow : nil, value: model)
                .scrollIndicators(.hidden)
                .scrollDisabled(tourTarget != nil)
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    min(HomeHeader.collapseDistance, max(0, geometry.contentOffset.y + geometry.contentInsets.top))
                } action: { _, offset in
                    scroll.offset = offset
                }
                .onChange(of: tourTarget) { _, _ in
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
                        proxy.scrollTo(Self.topID, anchor: .top)
                    }
                }
            }

            if case let .header(greeting, _) = model.cards.first {
                HomeHeader(resources: resources, greeting: greeting, scroll: scroll, onScan: onScan,
                           showsScan: scanMiddle < headerBottom)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { headerBottom = $0 }
            }
        }
        .foregroundStyle(Color.white)
    }

    private func squareCard(_ model: HomeCardModel) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { card(model) }
            .containerRelativeFrame(.horizontal) { width, _ in
                (width - 2 * UVVASpace.gutter - 14) / 2
            }
    }

    private var footer: some View {
        let fontSize: CGFloat = 11
        return VStack(spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(resources.homeHeaderBrand)
                    .font(UVVAFont.whiteGrape(fontSize))

                if let version = resources.homeFooterVersion {
                    Text("·")
                        .accessibilityHidden(true)
                    Text(version)
                        .monospacedDigit()
                }
            }
            Text(resources.homeFooterCopyright)
                .font(UVVAFont.sans(fontSize - 2, .light))
            Text(resources.homeFooterOrigin)
                .font(UVVAFont.sans(fontSize, .regular))
                .padding(.top, 5)
        }
        .font(UVVAFont.sans(fontSize, .light))
        .tracking(0.4)
        .foregroundStyle(.white.opacity(0.75))
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }

    @ViewBuilder private func card(_ card: HomeCardModel) -> some View {
        HomeCardView(resources: resources, card: card, palateMap: model.palateMap, cellarWineKeys: cellarWineKeys, isRefreshingMatches: isRefreshingMatches, isReloading: isReloading,
                     onInvite: onInvite, onOpenFriends: onOpenFriends,
                     onOpenFriendMatch: onOpenFriendMatch, onOpenMapHistory: onOpenMapHistory,
                     onOpenLesson: onOpenLesson, onOpenCourse: onOpenCourse, onOpenLearn: onOpenLearn,
                     onOpenWine: onOpenWine, onOpenGlassMap: onOpenGlassMap, onScan: onScan)
            .foregroundStyle(.white)
            // Exactly as wide as the page offers, never a hair wider. A card can round its width up to the pixel
            // (two columns sharing an odd width): the page then grew by that pixel, the tab holding it was offered
            // the wider page, and the card rounded up again: the Home was laid out again on every frame, without end.
            .frame(minWidth: 0, maxWidth: .infinity)
            .glassPaneID(card.kind)
            .id(card.spotlightID ?? card.kind)
            .modifier(SpotlightModifier(id: card.spotlightID))
    }

    /// HOME-R03: the Home's scan, first in the list, above every card.
    private var scanButton: some View {
        PillButton(tint: .white, action: onScan) {
            HStack(spacing: 9) {
                ScanIcon()
                    .stroke(style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
                    .frame(width: 17, height: 17)
                    .accessibilityHidden(true)
                Text(resources.homeHeaderScanLabel)
            }
        }
        .spotlightAnchor(HomeSpotlightID.scan)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { scanMiddle = $0 }
    }
}

#Preview {
    HomeContent(model: HomeContentUIModel(cards: HomeCardsBuilder().build(from: .full, now: .now), palateMap: HomeContentModel.full.palateMap),
                onInvite: {})
}
