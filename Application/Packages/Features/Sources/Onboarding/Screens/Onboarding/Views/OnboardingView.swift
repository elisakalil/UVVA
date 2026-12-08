import DesignSystem
import SwiftUI

/// The Onboarding, from the Welcome to Contacts.
public struct OnboardingView: View {
    private let module: OnboardingModule

    /// How much of the vineyard photo shows over the moss, on every Onboarding screen and the Splash.
    static let photoOpacity = 0.95
    /// The black shade over the photo on Name and Phone. Black, not moss: moss turns the faded photo yellowish.
    static let dimOpacity = 0.45

    public init(module: OnboardingModule) {
        self.module = module
    }

    /// The last screen stays once the Onboarding is over, until the app opens what follows: the contacts fade straight
    /// into the Quiz, with no grapes between them.
    private var screen: OnboardingStep { module.coordinator.screen }

    public var body: some View {
        ZStack {
            // The photo almost whole, so the moss under it doesn't tint the page.
            PageBackground(photoOpacity: Self.photoOpacity)
            // Contacts softens it like the Quiz result ("Your taste is"), under a lighter shade: the softened photo,
            // rendered once, fades in over it instead of a live blur and a gradient under the scrolling list.
            if screen == .contacts {
                SoftPageBackground()
                    .transition(.opacity)
            }
            if screen == .name || screen == .phone {
                Color.black.opacity(Self.dimOpacity)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            switch screen {
            case .welcome:
                WelcomeView(viewModel: module.welcome)
            case let .legal(tab):
                LegalView(tab: tab, onBack: { withAnimation(.smooth) { module.coordinator.back() } })
            case .lookingUpAccount:
                LookingUpAccountView(viewModel: module.welcome)
            case .done:
                // Never on show: `screen` keeps the last screen once the Onboarding is over.
                EmptyView()
            case .name:
                NameView(viewModel: module.name)
            case .phone:
                PhoneView(viewModel: module.phone)
            case .findFriends:
                FindFriendsView(viewModel: module.findFriends)
            case .contacts:
                ContactsView(viewModel: module.contacts)
            }
        }
        .foregroundStyle(UVVAColor.creamFill)
        .animation(.smooth, value: screen)
        .task { await module.welcome.checkICloud() }
    }
}
