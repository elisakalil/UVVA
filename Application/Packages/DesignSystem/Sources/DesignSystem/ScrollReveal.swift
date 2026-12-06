import SwiftUI

/// How far a view that fades in with the scroll (a tab's search bar) has appeared. Kept apart from the page's state,
/// held once by the page and read only by `ScrollRevealed`, so a scroll redraws that view and nothing else.
@Observable
public final class ScrollReveal {
    public var opacity: Double = 0

    public init() {}

    /// Nothing until `start` has scrolled by, whole `distance` later. Report this, not the offset, from
    /// `onScrollGeometryChange`: once whole it stops changing, and the scroll stops reporting.
    public static func opacity(scrolled: CGFloat, start: CGFloat, distance: CGFloat = 44) -> Double {
        min(1, max(0, (scrolled - start) / distance))
    }
}

/// Its content faded in by the scroll, and whole while `isShown` (a search in use). The only view that reads the fade.
public struct ScrollRevealed<Content: View>: View {
    var reveal: ScrollReveal
    var isShown: Bool
    var content: Content

    public init(_ reveal: ScrollReveal, isShown: Bool, @ViewBuilder content: () -> Content) {
        self.reveal = reveal
        self.isShown = isShown
        self.content = content()
    }

    public var body: some View {
        let opacity = isShown ? 1 : reveal.opacity
        content
            .opacity(opacity)
            .allowsHitTesting(opacity > 0.5)
            .accessibilityHidden(opacity <= 0.5)
    }
}
