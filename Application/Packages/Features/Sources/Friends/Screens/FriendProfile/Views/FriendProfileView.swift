import Core
import CoreUI
import DesignSystem
import SwiftUI

/// A friend (FRIENDS.md §5): "Back" and `+`, who they are, and the Map and Compatibility tabs stay at the
/// top, as on You; only the tab's page scrolls under them.
struct FriendProfileView<ViewModel: FriendProfileViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    /// The Cellar's new note, for "Add to cellar" on a wine for the two: it opens over the friend.
    var newNote: Binding<NewNoteViewModel?> = .constant(nil)
    /// The pill that opened the share screen (FRI-R21).
    @State private var shareFormat: ShareFormat = .story
    /// FRI-R12: "Reading by reading" shows each axis only once its pill is tapped.
    @State private var isReadingsExpanded = false
    /// FRI-R11: "Each axis" too.
    @State private var isAxesExpanded = false
    /// The page's scroll, moved only to keep "Set the perfect dinner" still while the page grows above it.
    @State private var page = ScrollPosition(edge: .top)
    @State private var pageScroll = PageScroll()

    private var model: FriendProfileUIModel { viewModel.uiModel }
    private var resources: FriendProfileResourcesUIModel { model.resources }

    var body: some View {
        profile.analyticsScreen("friend_profile")
    }

    @ViewBuilder private var profile: some View {
        ZStack(alignment: .top) {
            PageBackground(photo: UVVAPhoto.hills, veiled: true)
            VStack(spacing: 0) {
                topBar
                header.padding(.horizontal, 26)
                FriendProfileTabBar(resources: resources, selected: model.tab, onSelect: selectTab)
                    .padding(.top, 26)
                ScrollView {
                    content
                        .padding(.horizontal, 26)
                        .padding(.top, 24)
                        // On Map, "Remove friend" sits halfway between the last card and the foot of the screen.
                        .padding(.bottom, model.tab == .map ? 4 : 40)
                        // As on the Home: the cards leave the photo to the scroll view's backdrop, drawn once
                        // behind it, instead of each moving its own copy on every frame of the scroll.
                        .glassPanes(rimOpacity: 0.5)
                        .coordinateSpace(.named(Self.pageSpace))
                }
                .scrollPosition($page)
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                    pageScroll.y = y
                }
                .glassBackdrop()
                .scrollIndicators(.hidden)
                .scrollEdgeFade(12, throughBottomInset: true)
                // Each tab opens at its top.
                .id(model.tab)
            }
        }
        .foregroundStyle(UVVAColor.creamFill)
        // FRI-R10a: what the pin did.
        .overlay(alignment: .top) { NoticeToast(text: model.notice) }
        // The glass shows the hills it scrolls over.
        .environment(\.glassPhoto, .hills)
        .task { await viewModel.load() }
        // FRI-R11a: Friend Wine, whose foot sends the wine to the friend (FRI-R11b).
        .sheet(item: Binding(get: { model.friendWine }, set: { if $0 == nil { viewModel.closeWine() } }),
               onDismiss: viewModel.wineDismissed) { wine in
            FriendWineView(model: wine, onPrimary: { Task { await viewModel.sendWine() } },
                           onAddToCellar: viewModel.addWineToCellar)
                .task(id: wine.id) { await viewModel.loadWineSendStatus(wine.id) }
        }
        .newNoteSheet(newNote)
        // FRI-R12a: the label scanner; the wine it reads opens in Friend Wine once it is gone.
        .sheet(item: Binding(get: { model.scanner }, set: { if $0 == nil { viewModel.closeScanner() } }),
               onDismiss: viewModel.scannerDismissed) { scanner in
            NewNoteView(viewModel: scanner)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
        // FRI-R15a: the table for two, its recipes and its shares, in a sheet; the share screen opens over it.
        .sheet(isPresented: Binding(get: { model.isTableOpen }, set: { if !$0 { viewModel.closeTable() } })) {
            TableSheet(guests: model.guestsText, footer: resources.menuFooterText, bottles: model.bottles,
                       recipes: model.recipes, canShare: model.share != nil, table: resources.table,
                       dinner: resources.dinner, onShare: { format in
                shareFormat = format
                viewModel.openShare()
            }, onSave: { Task { await viewModel.saveTable() } }, isSaved: model.isTableSaved)
            .fullScreenCover(isPresented: Binding(get: { model.isSharing }, set: { if !$0 { viewModel.closeShare() } })) {
                if let share = model.share { TableShareView(model: share, format: shareFormat, onFinish: viewModel.closeShare) }
            }
        }
        // FRI-R15b: a table kept with this friend, read only; the trash across from its title deletes it.
        .sheet(item: Binding(get: { model.openedSavedTable }, set: { if $0 == nil { viewModel.closeSavedTable() } })) { saved in
            TableSheet(guests: saved.guests, footer: saved.footer, bottles: saved.bottles, recipes: saved.recipes,
                       canShare: false, table: resources.table, dinner: resources.dinner, onShare: { _ in },
                       onDelete: { Task { await viewModel.deleteSavedTable() } })
        }
        .confirmationDialog(model.removeTitle,
                            isPresented: Binding(get: { model.isConfirmingRemoval }, set: { if !$0 { viewModel.cancelRemoval() } }),
                            titleVisibility: .visible) {
            Button(resources.removeText, role: .destructive) { Task { await viewModel.confirmRemoval() } }
            Button(resources.cancelText, role: .cancel) { viewModel.cancelRemoval() }
        } message: {
            Text(model.removeBody)
        }
    }

    /// "Back" in a pill and, on the right, the pin to the Home (FRI-R10a) and `+` to scan a wine (FRI-R12a), as the
    /// `+` of the Cellar and the Home.
    private var topBar: some View {
        FriendsTopBar(caption: nil, backText: resources.table.backText, onBack: viewModel.close) {
            // The pin sits close to `+`: their frames already leave the space between them.
            HStack(spacing: -4) {
                if model.canPin {
                    Button { Task { await viewModel.togglePin() } } label: {
                        Image(systemName: model.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 18, weight: .light))
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // In line with `+`, not with "Back": the `+` of 38 pt sits on a line taller than its 44 pt
                    // frame, so its cross is drawn 3.5 pt under the frame's middle. Offset, so the bar keeps its height.
                    .offset(y: model.canScan ? 3.5 : 0)
                    .accessibilityLabel(model.isPinned ? resources.unpinButtonText : resources.pinButtonText)
                    .accessibilityAddTraits(model.isPinned ? .isSelected : [])
                    // Without `+`, the pin meets the edge as `+` would.
                    .padding(.trailing, model.canScan ? 0 : -10)
                }
                if model.canScan {
                    Button(action: viewModel.scanWine) {
                        Text(verbatim: "+")
                            .font(UVVAFont.sans(38, .ultraLight))
                            .frame(width: 52, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(resources.scanButtonText)
                    .padding(.trailing, -14)
                }
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 8)
    }

    /// The avatar, the name and the signature, in the middle of the page.
    private var header: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                FriendsAvatar(photo: model.photo, size: 70)
                Text(model.name)
                    .font(UVVAFont.sans(27, .ultraLight))
                    .tracking(-0.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 14)
                    .accessibilityAddTraits(.isHeader)
                if let handle = model.handleText {
                    Text(handle)
                        .font(UVVAFont.sans(13))
                        .opacity(0.6)
                        .padding(.top, 6)
                }
                Text(model.signature)
                    .font(UVVAFont.sans(10))
                    .tracking(2.6)
                    .opacity(0.7)
                    .padding(.top, 12)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 26)
        }
    }

    /// Each tab opens at its top, with nothing kept from the other one's scroll.
    private func selectTab(_ tab: FriendProfileTab) {
        page = ScrollPosition(edge: .top)
        pageScroll = PageScroll()
        viewModel.selectTab(tab)
    }

    @ViewBuilder private var content: some View {
        switch model.tab {
        case .map: mapTab
        case .compatibility: compatibility
        }
    }

    // MARK: FRI-R11 · Map

    /// The friend's map, the grapes and regions they like, then "Picks for [name]" once the catalog has some.
    private var mapTab: some View {
        VStack(spacing: 0) {
            readingsPanel
            if !model.likedGrapes.isEmpty || !model.likedRegions.isEmpty { likedCard.padding(.top, cardGap) }
            // Under the grape curtain while the wines are looked up; left out when the catalog has none.
            if model.giftWines?.isEmpty != true {
                // FRI-R11: a wine opens Friend Wine.
                FriendWinesCard(title: model.giftTitle, rows: model.giftWines,
                                loadingText: resources.giftLoading(model.firstName), onOpen: viewModel.openWine)
                    .padding(.top, cardGap)
                    .transition(.opacity)
            }
            // D4: at the foot of the friend, where it is not tapped by chance.
            Button(resources.removeText, action: viewModel.askToRemove)
                .font(UVVAFont.sans(11.5))
                .opacity(0.55)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
                .padding(.top, 18)
        }
        .animation(.easeOut(duration: 0.25), value: model.giftWines)
    }

    /// FRI-R11: the map across the whole card, what its shape says, then each axis behind its pill, with room between
    /// the parts.
    private var readingsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The chart takes the card's whole width, past the padding of the text.
            FriendMiniChart(values: model.friendChart, strong: model.strongAxes)
                .padding(.horizontal, -20)
            Text(model.caption)
                .font(UVVAFont.sans(13.5, .regular))
                .lineSpacing(5)
                .opacity(0.72)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 30)
            // The same room, about 44 pt, between each part: the pill's 44 pt tap area already adds some around it.
            ExpandableCardHeader(title: resources.axesText, isExpanded: $isAxesExpanded, resources: resources.dinner)
                .padding(.top, 28)
                // The pill's tap area is taller than the pill: the card's foot stays as close as its top.
                .padding(.bottom, isAxesExpanded ? 0 : -12)
            if isAxesExpanded {
                VStack(spacing: 0) {
                    ForEach(model.readings) { row in
                        if row.id != model.readings.first?.id {
                            Rectangle().fill(UVVAColor.creamFill.opacity(0.09)).frame(height: 1)
                        }
                        PalateReadingLine(name: row.name, level: row.level, word: row.word, isStrong: row.isStrong)
                    }
                }
                .padding(.top, 10)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .background { FrostedGlass(radius: UVVARadius.card) }
    }

    /// FRI-R11d: "Grapes Marina likes" and "Marina likes wines from this region", the grapes and regions of the wines
    /// she rated Yes or Maybe, each name in a chip; a part with no name is left out.
    private var likedCard: some View {
        VStack(alignment: .leading, spacing: 40) {
            likedSection(model.likedGrapesTitle, model.likedGrapes, opensGrapeProfile: true)
            likedSection(model.likedRegionsTitle, model.likedRegions)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .background { FrostedGlass(radius: UVVARadius.card) }
    }

    @ViewBuilder
    private func likedSection(_ title: String, _ names: [String], opensGrapeProfile: Bool = false) -> some View {
        if !names.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                FriendsCardTitle(text: title)
                if opensGrapeProfile {
                    GrapeChips(names: names)
                } else {
                    FlowLayout(spacing: 6, lineSpacing: 8) {
                        ForEach(names, id: \.self) { Chip(text: $0) }
                    }
                }
            }
            .accessibilityElement(children: opensGrapeProfile ? .contain : .combine)
        }
    }

    // MARK: FRI-R12 · Compatibility

    /// The match, the two maps, reading by reading, the bottles to open together, the dinners kept with this friend
    /// (FRI-R15b) and, at the foot, the choices of the table for two, which opens in its own sheet (FRI-R15a).
    private var compatibility: some View {
        VStack(alignment: .leading, spacing: 0) {
            match
            readingByReading.padding(.top, cardGap)
            // FRI-R11a: a bottle opens Friend Wine, read on both maps, to send to the friend.
            FriendWinesCard(title: resources.table.openTogetherText, rows: model.togetherWines,
                            loadingText: resources.table.buildingText, emptyText: resources.table.noBottlesText,
                            onOpen: viewModel.openTableWine)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.pageSpace)).minY } action: {
                    pageScroll.togetherTop = $0
                }
                .padding(.top, cardGap)
            // FRI-R15b: the dinners already kept come before setting a new one.
            if !model.savedTables.isEmpty {
                savedTables.padding(.top, cardGap)
                    .transition(.opacity)
            }
            dinner
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.pageSpace)).minY } action: { old, new in
                    keepDinnerInPlace(movedBy: new - old)
                }
                .padding(.top, cardGap)
        }
        .animation(.easeOut(duration: 0.25), value: model.savedTables)
    }

    /// FRI-R15b: "Saved dinners", the tables kept with this friend as thumbnails, like the certificates; each opens
    /// again read only.
    private var savedTables: some View {
        VStack(alignment: .leading, spacing: 18) {
            FriendsCardTitle(text: resources.table.savedDinnersText)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(model.savedTables) { row in
                        Button { viewModel.openSavedTable(row.id) } label: {
                            SavedTableThumbnail(model: row.card, width: 112, cornerRadius: 6)
                                .overlay(RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(UVVAColor.creamFill.opacity(0.65), lineWidth: 0.5))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(row.card.guests), \(row.card.dateText)")
                    }
                }
            }
            .scrollIndicators(.hidden)
            // The thumbnails run to the screen's edges, past the page's padding.
            .padding(.horizontal, -26)
            .contentMargins(.horizontal, 26, for: .scrollContent)
        }
    }

    /// The bottles of "Open this together" arrive after the page opens, and a dinner kept adds "Saved dinners": both
    /// grow the page above "Set the perfect dinner". A reader already past the start of the bottles would see the page
    /// slide back up under them, so the scroll follows the growth and the dinner stays where it was. A reader above
    /// still sees the bottles push the page down, as they arrive in front of them.
    ///
    /// Only growth: when the page shrinks under a reader at its foot, the scroll view already pulls the scroll back.
    private func keepDinnerInPlace(movedBy grown: CGFloat) {
        guard grown > 0, pageScroll.y > pageScroll.togetherTop else { return }
        page.scrollTo(y: pageScroll.y + grown)
    }

    /// Between the cards and parts of the page, the same on Map and Compatibility.
    private var cardGap: CGFloat { 36 }

    /// "82%" large and thin, and on its right "match with Marina" and what the two maps share.
    private var match: some View {
        HStack(alignment: .center, spacing: 16) {
            Text(model.compatibilityText)
                .font(UVVAFont.sans(78, .ultraLight))
                .tracking(-2)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel(model.matchTitle)
            VStack(alignment: .leading, spacing: 10) {
                Text(model.matchCaption)
                    .font(UVVAFont.sans(12))
                    .lineSpacing(3)
                    .opacity(0.68)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                Text(model.overlapPhrase)
                    .font(UVVAFont.sans(14))
                    .lineSpacing(4)
                    .opacity(0.9)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// FRI-R12: the two maps over each other, then "Reading by reading" with the pill that shows, expanded, each
    /// axis with the verdict, and both readings as rows of pips, the user's over the friend's.
    private var readingByReading: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The chart is 330 pt wide: it takes the card's whole width, past the padding of the text.
            FriendsMapChart(style: .overlap(mine: model.userChart, theirs: model.friendChart))
                .padding(.horizontal, -20)
            HStack(spacing: 22) {
                ChartLegendItem(text: resources.youText, weight: .light)
                ChartLegendItem(text: model.firstName, dash: [3, 4], lineOpacity: 0.55, weight: .light)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
            .accessibilityHidden(true)
            ExpandableCardHeader(title: resources.readingByReadingText, isExpanded: $isReadingsExpanded,
                                 resources: resources.dinner)
                .padding(.top, 18)
                // The pill's tap area is taller than the pill: the card's foot stays as close as its top.
                .padding(.bottom, isReadingsExpanded ? 0 : -12)
            if isReadingsExpanded {
                VStack(spacing: 0) {
                    ForEach(model.compareRows) { row in
                        if row.id != model.compareRows.first?.id {
                            Rectangle().fill(UVVAColor.creamFill.opacity(0.09)).frame(height: 1)
                        }
                        FriendCompareRow(row: row, youText: resources.youText, friendName: model.firstName)
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, -14)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .background { FrostedGlass(radius: UVVARadius.card) }
    }

    // MARK: FRI-R13, R13a, R15 · Set the perfect dinner

    /// The choices of the dinner, as chips, and "Set the perfect dinner".
    private var dinner: some View {
        DinnerChoicesSection(dinner: model.dinner, resources: resources.dinner,
                             onToggleCourse: viewModel.toggleCourse, onPickFood: viewModel.pickFood,
                             onToggleInSeason: viewModel.toggleInSeason, onPickTime: viewModel.pickTime,
                             onSetTable: { Task { await viewModel.setTable() } })
    }
}

/// The coordinate space of the page's content, where its parts are measured from its top.
extension FriendProfileView {
    fileprivate static var pageSpace: String { "friendProfilePage" }
}

/// Where the page is scrolled and where "Open this together" starts. Read without drawing the page again, as the
/// glass backdrop's offset: a scroll must not redraw the page on every frame.
private final class PageScroll {
    var y: CGFloat = 0
    var togetherTop: CGFloat = .infinity
}

/// A card's title and, on its right, the pill that shows or hides what follows: "Reading by reading" (FRI-R12) and
/// "Each axis" (FRI-R11), as on the group table.
struct ExpandableCardHeader: View {
    var title: String
    @Binding var isExpanded: Bool
    var resources: DinnerResourcesUIModel

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            FriendsCardTitle(text: title)
            Spacer(minLength: 0)
            Button { withAnimation(.easeOut(duration: 0.25)) { isExpanded.toggle() } } label: {
                PillLabel(text: isExpanded ? resources.collapseText : resources.expandText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(isExpanded ? resources.collapseText : resources.expandText)
        }
    }
}

/// An axis of "Reading by reading" (FRI-R12): its name and how far apart the two are, then the user's reading and
/// the friend's, each as ten pips like the Map's readings; the friend's a shade fainter.
struct FriendCompareRow: View {
    var row: FriendCompareRowUIModel
    var youText: String
    var friendName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.name.uppercased())
                    .font(UVVAFont.sans(11.5))
                    .tracking(1.8)
                    .opacity(row.isSame ? 1 : 0.8)
                Spacer()
                Text(row.verdict.uppercased())
                    .font(UVVAFont.sans(9))
                    .tracking(1.8)
                    .opacity(0.5)
            }
            VStack(alignment: .leading, spacing: 8) {
                reading(youText, level: row.mineLevel, opacity: 0.92)
                reading(friendName, level: row.theirsLevel, opacity: 0.5)
            }
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.name)
        .accessibilityValue("\(row.verdict). \(youText) \(row.mineLevel + 1) of 10, \(friendName) \(row.theirsLevel + 1) of 10")
    }

    private func reading(_ who: String, level: Int, opacity: Double) -> some View {
        HStack(spacing: 14) {
            Text(who.uppercased())
                .font(UVVAFont.sans(8.5))
                .tracking(1.5)
                .opacity(0.55)
                .lineLimit(1)
                .frame(width: 72, alignment: .leading)
            HStack(spacing: 5) {
                ForEach(0..<10, id: \.self) { index in
                    if index <= level {
                        Circle().opacity(opacity).frame(width: 5, height: 5)
                    } else {
                        Circle().strokeBorder(lineWidth: 0.5).opacity(0.3).frame(width: 5, height: 5)
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    FriendProfileView(viewModel: MockFriendProfileViewModel())
}
#endif
