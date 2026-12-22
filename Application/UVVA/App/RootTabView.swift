import Cellar
import CoreUI
import DesignSystem
import Friends
import Home
import Learn
import Onboarding
import Storage
import SwiftUI
import You

struct RootTabView: View {
    @Bindable var coordinator: AppCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var grapeCatalog = GrapeCatalogStore()
    @State private var backdropFrame: CGRect?
    /// The tab bar stays behind the keyboard instead of riding on it.
    @State private var isKeyboardUp = false
    /// A tab that puts its own bar at the bottom (Friends while choosing who comes).
    @State private var isTabBarHidden = false
    /// The height the app's bar takes at the bottom, measured.
    @State private var tabBarHeight: CGFloat = 0
    /// HOME-R04: the notifications, opened from the bell in You.
    @State private var showsNotifications = false

    var body: some View {
        // The system's tabs under the app's own bar: each tab is made once and kept, taken off the screen while
        // another is shown, as in Apple's apps. Made again on every return, the Home laid out and drew all its cards
        // at once and froze the screen for a moment, just as its scroll began.
        TabView(selection: $coordinator.selectedTab) {
            ForEach(AppTab.allCases) { tab in
                tabContent(tab)
                    // The system's tabs do not see the room the app's bar takes below them: each is told.
                    .safeAreaPadding(.bottom, isTabBarShown ? tabBarHeight : 0)
                    // Only the tab on screen hides the bar or shows the tour its parts: the others are only kept.
                    .transformPreference(TabBarHiddenKey.self) { if tab != coordinator.selectedTab { $0 = false } }
                    .transformPreference(SpotlightAnchors.self) { if tab != coordinator.selectedTab { $0 = [:] } }
                    .toolbarVisibility(.hidden, for: .tabBar)
                    .tag(tab)
            }
        }
        .onPreferenceChange(TabBarHiddenKey.self) { hidden in
            // Friends slides the bar out and back while choosing who comes. When the bar comes back because another
            // tab took the screen (Cancel on a choice opened from the Home, FRI-R20), it is simply there: animated,
            // it would drag the incoming tab's cards in from the side.
            let staysInTab = coordinator.selectedTab == .friends
            var transaction = Transaction(animation: staysInTab ? .easeOut(duration: 0.25) : nil)
            transaction.disablesAnimations = !staysInTab
            withTransaction(transaction) { isTabBarHidden = hidden }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isTabBarShown {
                withUnreadNotifications { unread in
                    UVVATabBar(active: $coordinator.selectedTab, marked: unread ? [.you] : [])
                }
                    .padding(.bottom, 5)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tabBarHeight = $0 }
                    .frame(maxWidth: .infinity)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardUp = false
        }
        
        .background {
            Color.clear
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { backdropFrame = $0 }
                .ignoresSafeArea()
        }
        .environment(\.backdropFrame, [.home, .learn, .cellar, .friends, .you].contains(coordinator.selectedTab) ? backdropFrame : nil)
        .overlayPreferenceValue(SpotlightAnchors.self) { anchors in
            if let tour = coordinator.tour {
                GeometryReader { proxy in
                    GuidedTourView(viewModel: tour, frames: anchors.mapValues { proxy[$0] })
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .fullScreenCover(item: Binding(get: { coordinator.addFriends },
                                       set: { if $0 == nil { coordinator.closeAddFriends() } })) { module in
            AddFriendsView(module: module)
        }
        .fullScreenCover(isPresented: $showsNotifications) {
            if let home = coordinator.home {
                NotificationsScreen(viewModel: home) { showsNotifications = false }
            }
        }
        // What friends sent is read again on the way to You, so its bell is up to date.
        .onChange(of: coordinator.selectedTab) { _, tab in
            // Not while the tabs are built under the Splash: the Home reads them there anyway.
            guard tab == .you, !coordinator.isWarmingTabs, let home = coordinator.home else { return }
            Task { await home.refreshNotifications() }
        }
        .lessonCover(coordinator.learn, onPresented: coordinator.lessonDidPresent)
        .certificateCover(coordinator.learn)
        .animation(.easeOut(duration: 0.35), value: coordinator.tour == nil)
        .environment(grapeCatalog)
        .task(id: scenePhase) {
            // Read off the main thread once the screen is up; `refresh` waits for this read before downloading.
            await grapeCatalog.load()
            guard scenePhase == .active else { return }
            let cloud = CloudKitCatalogService()
            await grapeCatalog.refresh { try await cloud.grapeCatalog(ifDifferentFrom: $0) }
        }
    }

    private var isTabBarShown: Bool { !isKeyboardUp && !isTabBarHidden }

    @ViewBuilder
    private func tabContent(_ tab: AppTab) -> some View {
        switch tab {
        case .home:
            if let home = coordinator.home {
                HomeView(viewModel: home, tour: coordinator.tour, newNote: newNote(from: .home),
                         wineList: coordinator.wineList)
                    // HOME-R11: the match card's friend opens over the Home; their new note keeps its origin.
                    .homeFriendSheet(coordinator.friends, newNote: newNote(from: .friends))
                    // CELLAR-R16c: the wine the Home's scanner read for friends, over the Home.
                    .homeScannedWineSheet(coordinator.friends)
            }
        case .learn:
            if let learn = coordinator.learn { LearnView(viewModel: learn) }
        case .cellar:
            if let cellar = coordinator.cellarTab {
                CellarView(viewModel: cellar, newNote: newNote(from: .cellar))
            }
        case .friends:
            if let friends = coordinator.friends { FriendsView(viewModel: friends, newNote: newNote(from: .friends)) }
        case .you:
            if let you = coordinator.you {
                withUnreadNotifications { unread in
                    YouView(viewModel: you, hasUnreadNotifications: unread,
                            onOpenNotifications: coordinator.home == nil ? nil : { showsNotifications = true })
                }
            }
        }
    }

    /// The Home gathers the notifications (HOME-R04); the You tab and its bell show whether one is unread.
    @ViewBuilder
    private func withUnreadNotifications<Content: View>(
        @ViewBuilder _ content: @escaping (Bool) -> Content) -> some View {
        if let home = coordinator.home {
            UnreadNotificationsObserver(home: home, content: content)
        } else {
            content(false)
        }
    }

    private func newNote(from origin: AppTab) -> Binding<NewNoteViewModel?> {
        Binding {
            guard let note = coordinator.newNote, note.origin == origin else { return nil }
            return note.model
        } set: { note in
            if note == nil { coordinator.closeNewNote(from: origin) }
        }
    }
}

/// Watches the Home's notifications, so only what shows the unread dot redraws when they change.
private struct UnreadNotificationsObserver<Content: View>: View {
    @ObservedObject var home: HomeViewModel
    @ViewBuilder var content: (Bool) -> Content

    var body: some View { content(home.uiModel.hasUnreadNotifications) }
}
