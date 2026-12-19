import Core
import DesignSystem
import SwiftUI

@main
struct UVVAApp: App {
    /// FRI-R11c: the pushes of the wines friends send.
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(\.analytics, AppAnalytics.shared)
                // SHARED-R20: every share, by what it shares and how (PLANO-ANALYTICS §5.1).
                .environment(\.shareTracker) { content, method in
                    guard let content = AnalyticsEvent.ShareContent(rawValue: content),
                          let method = AnalyticsEvent.ShareMethod(rawValue: method) else { return }
                    AppAnalytics.shared.track(.share(content, method: method))
                }
                .preferredColorScheme(.dark)
        }
    }
}
