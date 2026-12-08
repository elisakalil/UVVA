import DesignSystem
import Foundation
import Onboarding
import Quizz
import SwiftUI

struct AppRootView: View {
    @State private var coordinator: AppCoordinator?
    /// The coordinator while it gets the tabs ready under the Splash, before it is `coordinator`: only so the tabs can
    /// be built there (`AppCoordinator.warmTabs()`). Everything else waits for `coordinator`.
    @State private var preparing: AppCoordinator?
    @State private var failure: String?
    @State private var attempt = 0
    @State private var isStarting = false
    @State private var isRetrying = false
    /// The screen under the Splash has been shown. The Splash leaves by fading out over a screen already drawn and
    /// still: the Home faded in under an opacity animation had its whole tree of glass panes (blurs, masks, Liquid
    /// Glass) drawn again offscreen on every frame, while it was still laying out, and the fade crawled on a phone.
    @State private var revealed = false
    /// Counts the Splash's returns over a screen, so the end of an earlier fade-in, cut short, frees nothing.
    @State private var splashCover = 0
    /// From a screen to the Splash and back (onboarding to quiz, quiz to tabs), the two cross-fade over this long.
    private static let crossFade = 0.5
    /// The glass is drawn during the Splash at the screen's own scale.
    @Environment(\.displayScale) private var displayScale

    private var errorMessage: String? {
        failure ?? coordinator?.launchError
    }

    private var isLaunching: Bool {
        coordinator == nil || coordinator?.route == .launching
    }

    /// The tabs, shown or still under the Splash while they are built (`AppCoordinator.warmTabs()`). One place for
    /// both, so the tabs built under the Splash are the ones then shown, not made again.
    private var showsTabs: Bool {
        switch tabsOwner?.route {
        case .tabs: true
        case .launching: tabsOwner?.mountsTabs == true
        case nil, .onboarding, .quiz: false
        }
    }

    /// The same coordinator before and after the Splash, so the tabs built under it are the ones then shown.
    private var tabsOwner: AppCoordinator? { coordinator ?? preparing }

    /// Back to the Splash, `coverWithSplash()` brings it in, so it knows when the fade is over.
    private var showsSplash: Bool {
        errorMessage == nil && !revealed
    }

    var body: some View {
        ZStack {
            if let errorMessage {
                VStack(spacing: 16) {
                    Text("Could not open UVVA")
                        .font(.headline)

                    Text(errorMessage)
                        .multilineTextAlignment(.center)

                    Button("Try again") {
                        Task { await retry() }
                    }
                    .disabled(isRetrying)
                }
                .padding()
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
                .background(
                    UVVAColor.moss.ignoresSafeArea()
                )
            } else {
                if showsTabs, let tabsOwner {
                    RootTabView(coordinator: tabsOwner)
                }

                switch coordinator?.route {
                case nil, .launching, .tabs:
                    // The Splash is drawn above, so it can stay over the next screen until that one is ready.
                    EmptyView()

                case .onboarding:
                    if let model = coordinator?.onboarding {
                        OnboardingView(module: model)
                    }

                case .quiz:
                    if let model = coordinator?.quiz {
                        QuizView(viewModel: model)
                    }
                }
            }

            if showsSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        // From a screen to the Splash (onboarding to quiz, quiz to tabs), the screen fades out here and the Splash
        // fades in with `coverWithSplash()`. Out of the Splash, the next screen comes in at once, under it, and
        // `reveal()` fades the Splash out once that screen is drawn.
        .animation(revealed ? .smooth(duration: Self.crossFade) : nil, value: coordinator?.route)
        .onChange(of: isLaunching) { _, launching in
            if launching { coverWithSplash() }
        }
        .task(id: attempt) {
            await start()
        }
        .task(id: isLaunching) {
            if !isLaunching { await reveal() }
        }
    }

    /// Brings the Splash back over the screen it leaves (the Quiz, the Onboarding) and lets the coordinator build the
    /// tabs under it only once it covers the whole screen: a tab drawn while it fades in shows through it (the Learn,
    /// built first, on the first login). A timer as long as the fade let it through, as the fade's spring is not yet
    /// opaque at its duration: the tabs wait for the fade to be over and gone. At launch the coordinator is not there
    /// yet, and `start()` lets it build them.
    @MainActor
    private func coverWithSplash() {
        guard revealed else {
            // The Splash is still up.
            coordinator?.tabsCanBeBuilt()
            return
        }
        splashCover += 1
        let cover = splashCover
        withAnimation(.smooth(duration: Self.crossFade), completionCriteria: .removed) {
            revealed = false
        } completion: {
            guard cover == splashCover, isLaunching, !revealed else { return }
            coordinator?.tabsCanBeBuilt()
        }
    }

    /// Fades the Splash out once the screen under it has laid out and been drawn (the glass of the Home takes its
    /// backdrop from a second layout pass). The work that can wait (prefetching the other tabs, the catalog sync,
    /// the contributions) starts when the fade is over, so it does not take its frames.
    @MainActor
    private func reveal() async {
        guard !revealed else { return }
        // Wakes only once the main thread is free again, so after the new screen's first commit.
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled, !isLaunching else { return }
        withAnimation(.easeOut(duration: 0.45)) {
            revealed = true
        } completion: {
            coordinator?.splashRevealed()
        }
    }

    @MainActor
    private func start() async {
        guard coordinator == nil, !isStarting else { return }

        isStarting = true
        defer { isStarting = false }

        var content: ContentLoader?

        do {
            async let minimum: Void = Task.sleep(
                for: AppCoordinator.minimumSplash
            )

            async let fonts: Void = Task.detached(
                priority: .userInitiated
            ) {
                UVVAFont.register()
            }.value

            async let glass: Void = GlassTextures.prepare(scale: displayScale)

            let container = try await ContentLoader.openStores()
            let stores = await AppStores.make(container: container)

            try Task.checkCancellation()

            let loader = try ContentLoader(container: container, stores: stores)
            content = loader

            let candidate = AppCoordinator(
                stores: stores,
                content: loader
            )

            async let started: Void = withTaskCancellationHandler {
                try await candidate.start()
            } onCancel: {
                loader.cancel()
            }

            await fonts
            await glass
            // With the fonts and the glass ready, the tabs can be built under the Splash while it prepares them.
            preparing = candidate
            candidate.tabsCanBeBuilt()
            try await started
            try await minimum
            try Task.checkCancellation()

            coordinator = candidate
            preparing = nil
        } catch is CancellationError {
            preparing = nil
            await content?.stop()
        } catch {
            preparing = nil
            await content?.stop()
            failure = error.localizedDescription
        }
    }

    @MainActor
    private func retry() async {
        guard !isRetrying else { return }

        isRetrying = true
        defer { isRetrying = false }

        await coordinator?.stop()

        coordinator = nil
        failure = nil
        attempt += 1
    }
}
