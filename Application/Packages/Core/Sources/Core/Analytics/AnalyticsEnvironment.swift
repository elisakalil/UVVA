#if canImport(SwiftUI)
import SwiftUI

public extension EnvironmentValues {
    /// For what only a view knows (a screen shown, a search run in the view). The app sets it at the root;
    /// previews keep `NoopAnalytics`.
    @Entry var analytics: any Analytics = NoopAnalytics()
}

public extension View {
    /// `screen_view` for a SwiftUI screen, which Firebase does not see on its own (PLANO-ANALYTICS §5.1).
    func analyticsScreen(_ name: String) -> some View {
        modifier(AnalyticsScreen(name: name))
    }
}

private struct AnalyticsScreen: ViewModifier {
    let name: String
    @Environment(\.analytics) private var analytics

    func body(content: Content) -> some View {
        content.onAppear { analytics.track(.screenView(name)) }
    }
}
#endif
