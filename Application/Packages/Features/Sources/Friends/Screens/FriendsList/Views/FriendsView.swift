import Core
import CoreUI
import DesignSystem
import SwiftUI
import UIKit

/// The Friends tab (FRIENDS.md §4): "Your Friends" with the table button, Quick add across the page, the requests
/// and the friends. The table button turns the list into a choice of who comes (FRI-R18); "Search by name" fades in
/// once the page is scrolled, like the Cellar's search.
public struct FriendsView<ViewModel: FriendsViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    @Environment(\.openURL) private var openURL
    @FocusState private var isSearchFocused: Bool
    /// How far "Search by name" has faded in. Read only by the search bar, so a scroll redraws nothing else.
    @State private var searchReveal = ScrollReveal()
    @State private var headerHeight: CGFloat = 0
    /// The height the page is seen in: the empty call sits in its middle (FRI-R06).
    @State private var pageHeight: CGFloat = 0
    /// FRI-R18: where Quick add sat, so the choice's prompt takes exactly its place.
    @State private var promptSlot = PromptSlot()
    @State private var position = ScrollPosition()
    /// The list is built a frame after the tab first shows: the tab opens at once with its title and the grapes, and
    /// the list, heavy to build the first time, follows instead of holding back the tap.
    @State private var isListMounted = false
    /// The Cellar's new note, from "Add to cellar" on a wine a friend sent (FRI-R11c), or on a wine for the user and
    /// the friend(s), opened over the friend or the group table.
    @Binding private var newNote: NewNoteViewModel?

    private var model: FriendsUIModel { viewModel.uiModel }
    /// A friend or a group table is open over the tab, or a friend over the Home: the new note is theirs to show.
    private var isCovered: Bool {
        viewModel.profile != nil || viewModel.groupTable != nil || viewModel.isFriendOverHome
    }
    private var resources: FriendsResourcesUIModel { model.resources }

    public init(viewModel: ViewModel, newNote: Binding<NewNoteViewModel?> = .constant(nil)) {
        self.viewModel = viewModel
        self._newNote = newNote
    }

    public var body: some View {
        ZStack(alignment: .top) {
            PageBackground(photo: UVVAPhoto.hills, veiled: true)
            content
            ScrollRevealed(searchReveal, isShown: isInSearch) { searchBar }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.isSelecting { selectionBar.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .animation(.easeOut(duration: 0.25), value: model.isSelecting)
        .animation(.easeOut(duration: 0.2), value: isInSearch)
        .tabBarHidden(model.isSelecting)
        .foregroundStyle(UVVAColor.creamFill)
        // The glass shows the hills it scrolls over.
        .environment(\.glassPhoto, .hills)
        .overlay(alignment: .top) { toast }
        .animation(.easeOut(duration: 0.3), value: model.toastText)
        .onChange(of: model.toastText) { _, text in
            if let text { AccessibilityNotification.Announcement(text).post() }
        }
        .task { await viewModel.load() }
        .task {
            guard !isListMounted else { return }
            await DisplayFrame.next()
            isListMounted = true
        }
        .fullScreenCover(item: Binding(get: { viewModel.groupTable }, set: { if $0 == nil { viewModel.closeGroupTable() } })) { table in
            GroupTableView(viewModel: table, newNote: $newNote)
        }
        .fullScreenCover(item: Binding(get: { viewModel.profile }, set: { if $0 == nil { viewModel.closeFriend() } })) { profile in
            FriendProfileView(viewModel: profile, newNote: $newNote)
        }
        // FRI-R11c: a wine a friend sent, in a large sheet; "Add to cellar" opens the new note once it is gone.
        .sheet(item: Binding(get: { model.receivedWine }, set: { if $0 == nil { viewModel.closeReceived() } }),
               onDismiss: viewModel.receivedDismissed) { wine in
            FriendWineView(model: wine, onPrimary: viewModel.addReceivedToCellar)
        }
        // FRI-R15b: a kept table opened from You › Settings › Tables, read only.
        .sheet(item: Binding(get: { model.openedSavedTable }, set: { if $0 == nil { viewModel.closeSavedTable() } })) { saved in
            TableSheet(guests: saved.guests, footer: saved.footer, bottles: saved.bottles, recipes: saved.recipes,
                       canShare: false, table: TableResourcesUIModel(), dinner: DinnerResourcesUIModel(),
                       onShare: { _ in })
        }
        // Over a friend or a group table, the new note opens over them instead.
        .newNoteSheet(Binding(get: { isCovered ? nil : newNote }, set: { newNote = $0 }))
        .fullScreenCover(isPresented: Binding(get: { model.isInviting }, set: { if !$0 { viewModel.closeInvite() } })) {
            if let invite = model.invite { FriendsInviteView(invite: invite, onFinish: viewModel.closeInvite) }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if model.isReady, isListMounted {
                    Group {
                        if isInSearch { searchContent } else { list }
                    }
                    // The search bar covers the hidden header: the search starts right under it.
                    .padding(.top, isInSearch ? 0 : 34)
                    .transition(.opacity)
                } else {
                    loading.transition(.opacity)
                }
            }
            // With no friend yet, the page fills the screen, so the call can sit in its middle (FRI-R06).
            .frame(minHeight: model.isEmpty && !isInSearch ? max(0, pageHeight - 32) : nil, alignment: .top)
            .padding(.horizontal, 30)
            .padding(.bottom, 32)
            .animation(.easeOut(duration: 0.25), value: model.isReady)
            .animation(.easeOut(duration: 0.25), value: isListMounted)
            // As on the Home: the glass tickets of "Sent to you" leave the photo to the scroll view's backdrop, drawn
            // once behind it, instead of each moving its own copy on every frame of the scroll.
            .glassPanes()
        }
        .glassBackdrop()
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
        // Search fades in after the header scrolls out of view. Only the fade is reported, so once it is whole the
        // scroll reports nothing more.
        .onScrollGeometryChange(for: Double.self) {
            ScrollReveal.opacity(scrolled: $0.contentOffset.y + $0.contentInsets.top, start: headerHeight)
        } action: { _, opacity in
            searchReveal.opacity = opacity
        }
        .scrollDismissesKeyboard(.immediately)
        .scrollIndicators(.hidden)
        .scrollEdgeFade(12, throughBottomInset: true)
        .scrollPosition($position)
        .dotsRefreshable { await viewModel.reload() }
        .onChange(of: isInSearch) { _, isInSearch in
            if isInSearch { position.scrollTo(edge: .top) }
        }
    }

    /// The grapes of the Splash while the list is read or built. They play on the render server, so they keep
    /// moving while the list is built.
    private var loading: some View {
        GrapeLoop(.screen)
            .padding(.top, 72)
            .frame(maxWidth: .infinity)
            .accessibilityRepresentation { ProgressView(resources.loadingText) }
    }

    /// "Your Friends" and the table button, with no line under them, with friends or without (FRI-R04, R06).
    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(resources.titleText)
                .font(UVVAFont.sans(31, .ultraLight))
                .tracking(-0.47)
                .accessibilityAddTraits(.isHeader)
                .accessibilityValue(model.friends.isEmpty ? "" : model.countText)
            Spacer()
            searchButton
            tableButton
        }
        .padding(.top, 36)
        .padding(.bottom, 6)
        // The search bar comes down over the header: the title and its buttons step aside while it is open.
        .opacity(isInSearch ? 0 : 1)
        .allowsHitTesting(!isInSearch)
        .animation(.easeOut(duration: 0.2), value: isSearchFocused)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
    }

    /// Opens "Search by name" straight away, without scrolling the header out first.
    private var searchButton: some View {
        Button { isSearchFocused = true } label: {
            Image(systemName: resources.searchIcon)
                .font(.system(size: 21, weight: .ultraLight))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(resources.searchPromptText)
        // The same overflow as the table button beside it, so the two sit on one line.
        .padding(.vertical, -5)
        .padding(.trailing, -10)
    }

    /// The three figures at a table: starts the choice of who comes (FRI-R18). While choosing, the figures give way to
    /// "Cancel", so the way out is plain to see; from the Home, it goes back there (FRI-R20).
    /// Always there, so the tab looks the same from the first friend on; faded and inactive below two friends.
    private var tableButton: some View {
        Button(action: model.isSelecting ? viewModel.cancelSelecting : viewModel.startSelecting) {
            // FRI-R18: sky blue while choosing, like "Who’s drinking?…".
            Group {
                if model.isSelecting {
                    Text(resources.cancelText.uppercased())
                        .font(UVVAFont.sans(10, .semibold))
                        .tracking(1.5)
                        .padding(.horizontal, 12)
                } else {
                    UVVAIllustration.table
                        .resizable()
                        .scaledToFit()
                        .frame(height: 20)
                        .padding(.horizontal, 10)
                }
            }
            .transition(.opacity)
            .frame(height: 34)
            .foregroundStyle(model.isSelecting ? UVVAColor.sky : UVVAColor.creamFill)
            .overlay(RoundedRectangle(cornerRadius: 4)
                .strokeBorder(model.isSelecting ? UVVAColor.sky.opacity(0.85) : UVVAColor.creamFill.opacity(0.24),
                              lineWidth: 0.5))
            .opacity(model.isSelecting ? 1 : 0.92)
            .animation(.easeOut(duration: 0.25), value: model.isSelecting)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canUseTable)
        .opacity(canUseTable ? 1 : 0.35)
        .animation(.easeOut(duration: 0.25), value: canUseTable)
        .accessibilityLabel(model.isSelecting ? resources.cancelText : resources.buildTableText)
        .accessibilityHint(canUseTable ? "" : resources.needTwoFriendsText)
        // The 44 pt touch area overflows the 34 pt frame, so the line under the title stays put when it appears.
        .padding(.vertical, -5)
    }

    private var canUseTable: Bool { model.canSelect || model.isSelecting }

    private var searchBar: some View {
        SearchField(text: Binding(get: { model.query }, set: { viewModel.updateQuery($0) }),
                    prompt: resources.searchPromptText,
                    isFocused: $isSearchFocused,
                    onCancel: {})
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
    }

    /// The search is open (FRI-R04a): typing in it, or with something typed.
    private var isInSearch: Bool { isSearchFocused || model.isSearching }

    /// Quick add, the requests and the friends (or the invite): shown once there is something real to show.
    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            // FRI-R18: while choosing, what the choice is for, fading in where Quick add was.
            // It is as tall as what it replaces and sits in its middle, so nothing under it moves.
            if model.isSelecting {
                let slot = model.showsQuickAdd ? promptSlot : PromptSlot()
                pickPrompt
                    .frame(maxWidth: .infinity, minHeight: slot.height, alignment: .leading)
                    .padding(.top, slot.top)
                    .padding(.bottom, slot.bottom)
                    .transition(.opacity)
            // FRI-R06, R07b: Quick add shows only with someone to suggest, or to ask for the contacts.
            } else if model.showsQuickAdd {
                QuickAddSection(resources: resources, state: model.quickAdd,
                                onAdd: { id in Task { await viewModel.add(id) } },
                                onDismiss: { id in perform { await viewModel.dismissSuggestion(id) } },
                                onAskAccess: { Task { await viewModel.askForContacts() } },
                                onOpenSettings: openSettings)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                        promptSlot = PromptSlot(height: $0, top: 0, bottom: 34)
                    }
                    .padding(.bottom, 34)
                    .transition(.opacity)
            }
            if !model.isSelecting {
                if !model.requests.isEmpty {
                    requests.padding(.bottom, 26)
                }
                if !model.received.isEmpty {
                    received.padding(.bottom, 26)
                }
            }
            if model.isEmpty {
                Spacer(minLength: 40)
                FriendsCompareCall(resources: resources, isDenied: model.quickAdd == .openSettings,
                                   onAdd: { Task { await viewModel.addFriends() } },
                                   onOpenSettings: openSettings)
                Spacer(minLength: 40)
                // As tall as the header and the space under it, so the call sits in the middle of the screen,
                // not of what is left under the title. Under Quick add, it sits in the middle of what is left.
                if !model.showsQuickAdd { Color.clear.frame(height: headerHeight + 34) }
            } else {
                friends
                if !model.isSelecting && !model.pending.isEmpty { pendingFriends }
            }
        }
        // Rows that come and go do so with a fade.
        .animation(.easeOut(duration: 0.25), value: model.requests)
        .animation(.easeOut(duration: 0.25), value: model.received)
        .animation(.easeOut(duration: 0.25), value: model.friends)
        .animation(.easeOut(duration: 0.25), value: model.pending)
        .animation(.easeOut(duration: 0.25), value: model.quickAdd)
    }

    /// "Who’s drinking?…", in the brush lettering and the sky blue of the table button while choosing.
    private var pickPrompt: some View {
        Text(resources.pickPromptText.uppercased())
            .font(UVVAFont.redGrapes(15))
            .tracking(0.3)
            .lineSpacing(4)
            .foregroundStyle(UVVAColor.sky)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }


    /// FRI-R04a: the search takes the place of the list. "Add from contacts" comes first, then the friends: all of
    /// them until something is typed, then those whose name holds it.
    private var searchContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            AddFromContactsRow(text: resources.addFromContactsText, icon: resources.addFromContactsIcon,
                               action: addFromContacts)
            if model.isSearching { searchResults } else { friends }
        }
    }

    /// The contacts list, as "Invite friends" opens it; with the contacts refused, the Settings instead (FRI-R07a).
    private func addFromContacts() {
        isSearchFocused = false
        if model.quickAdd == .openSettings {
            openSettings()
        } else {
            Task { await viewModel.addFriends() }
        }
    }

    @ViewBuilder private var searchResults: some View {
        // FRI-R07c: a handle typed with the `@`: the person found, or where the lookup stands.
        if let result = model.handleResult {
            HandleResultRow(resources: resources, row: result,
                            onAdd: { Task { await viewModel.add(result.id) } },
                            onCancel: { Task { await viewModel.cancelRequest(result.id) } },
                            onAccept: { Task { await viewModel.accept(result.id) } })
        } else if let text = model.handleSearchText, model.friends.isEmpty {
            Text(text)
                .font(UVVAFont.sans(12.5))
                .opacity(0.76)
                .padding(.top, 8)
        }
        if model.friends.isEmpty {
            if model.handleResult == nil, model.handleSearchText == nil {
                Text(resources.noMatchesText)
                    .font(UVVAFont.sans(12.5))
                    .opacity(0.76)
                    .padding(.top, 8)
            }
        } else {
            if let closest = model.closestText {
                Text(closest)
                    .font(UVVAFont.sans(12.5))
                    .opacity(0.76)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }
            friends
        }
    }

    /// "Find the wine for these [n]", over the bottom of the tab while choosing (FRI-R18).
    private var selectionBar: some View {
        VStack(spacing: 8) {
            if let full = model.tableFullText {
                Text(full).font(UVVAFont.sans(11)).opacity(0.75)
            }
            Button(action: viewModel.findBottle) {
                HStack(spacing: 14) {
                    Text(model.selectButtonText)
                        .font(UVVAFont.sans(12.5, .regular))
                        .tracking(0.75)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: "›")
                        .font(UVVAFont.sans(20, .ultraLight))
                        .opacity(0.6)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(UVVAColor.mossDeep)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(UVVAColor.creamFill.opacity(0.94), in: Capsule())
                .shadow(color: Color(hex: 0x0C1009).opacity(0.42), radius: 15, y: 12)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!model.canFindBottle)
            .opacity(model.canFindBottle ? 1 : 0.4)
            .animation(.easeOut(duration: 0.2), value: model.canFindBottle)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var requests: some View {
        VStack(alignment: .leading, spacing: 0) {
            FriendsSectionLabel(text: resources.requestsText)
                .padding(.bottom, 4)
            ForEach(model.requests) { row in
                FriendRequestRow(resources: resources, row: row,
                                 onAccept: { perform { await viewModel.accept(row.id) } },
                                 onDecline: { perform { await viewModel.decline(row.id) } })
            }
        }
    }

    /// FRI-R11c: "Sent to you": each wine a friend sent as a slim ticket in a strip across the page, opening it full
    /// screen. Glass tickets under a title in the brush lettering, not rows with an avatar, so the wines never read
    /// like the friends under them.
    private var received: some View {
        VStack(alignment: .leading, spacing: 0) {
            FriendsCardTitle(text: resources.sentToYouText)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(model.received) { row in
                        ReceivedWineCard(resources: resources, row: row) {
                            Task { await viewModel.openReceived(row.id) }
                        } onDismiss: {
                            viewModel.dismissReceived(row.id)
                        }
                        .transition(.opacity)
                    }
                }
                // A name on two lines makes its ticket taller: every ticket follows the tallest.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 30)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -30)
            .padding(.top, 12)
        }
    }

    private var friends: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.friends) { row in
                Button {
                    if model.isSelecting { viewModel.toggle(row.id) } else { viewModel.openFriend(row.id) }
                } label: {
                    FriendRow(row: row, isSelected: model.isSelecting ? model.selectedIDs.contains(row.id) : nil)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// FRI-R04b: who the user added or invited, faded under the friends until they are friends too. Not tappable:
    /// there is no map to open yet.
    private var pendingFriends: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.pending) { row in
                HStack(spacing: 14) {
                    FriendsPersonLabel(name: row.name, signature: row.statusText, photo: row.photo)
                }
                .padding(.vertical, 15)
                .opacity(0.45)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// "[name] is now your friend." over the top of the tab (FRI-R08a).
    @ViewBuilder private var toast: some View {
        if let text = model.toastText {
            Text(text)
                .font(UVVAFont.sans(12.5, .medium))
                .foregroundStyle(UVVAColor.mossDeep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .padding(.horizontal, 20)
                .background(UVVAColor.creamFill, in: Capsule())
                .shadow(color: Color(hex: 0x0C100A).opacity(0.28), radius: 17, y: 14)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func perform(_ action: @escaping () async -> Void) {
        Task { await action() }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

#if DEBUG
#Preview("Friends") {
    FriendsView(viewModel: MockFriendsViewModel())
}

#Preview("Empty") {
    FriendsView(viewModel: MockFriendsViewModel(empty: true))
}
#endif

/// FRI-R18: the place the choice's prompt takes, Quick add's: its height and the space under it. Without Quick add,
/// the prompt keeps its own height and a gap under it.
private struct PromptSlot: Equatable {
    var height: CGFloat = 0
    var top: CGFloat = 0
    var bottom: CGFloat = 26
}
