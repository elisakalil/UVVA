import SwiftUI

/// HOME-R10c: while a card is read again, it keeps its size, its content steps back and a curtain of grapes runs
/// down it; when the new content is in, the curtain fades slowly as the content comes back.
///
/// Every `FrostedCard` under `cardIsLoading` draws it on its own, so a whole screen of cards loads at once; the glass
/// stays while the content fades.
///
/// Only the curtain and the content's opacity are animated, each on its own. An animation over the whole card took
/// along whatever else changed with the read: a card that moved when another left (the axis card) slid its glass
/// for 1.4 s while its content was already in place.
struct CardCurtain: ViewModifier {
    var isLoading: Bool
    var radius: CGFloat

    /// The curtain comes in gently and leaves slower still.
    static let fadeIn = Animation.easeOut(duration: 0.6)
    static let fadeOut = Animation.cardCurtainFadeOut

    /// The height the curtain keeps while the card folds under it (the Hero, after a note saved from it). The curtain
    /// is laid out from its height, so following the card it was drawn again at every height the card passed, a new
    /// surface each frame, and its bunches jumped to new places; held, the folding card only clips it.
    @State private var heldHeight: CGFloat?
    /// The curtain is on the card from the moment it loads until it has faded out: once gone, nothing is drawn or
    /// timed. It fades out in place rather than leaving the card: a view on its way out stays where it last was, so
    /// when the read moved the card (another card came in above it), its grapes were left fading over the bare page.
    @State private var isDrawn: Bool
    @State private var isShown: Bool

    init(isLoading: Bool, radius: CGFloat) {
        self.isLoading = isLoading
        self.radius = radius
        _isDrawn = State(initialValue: isLoading)
        _isShown = State(initialValue: isLoading)
    }

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { old, new in
                guard isLoading else { return }
                if new < old {
                    if heldHeight == nil { heldHeight = old }
                } else if let heldHeight, new > heldHeight {
                    self.heldHeight = nil
                }
            }
            .overlay {
                if isDrawn {
                    Color.clear
                        .overlay(alignment: .top) { GrapeCurtain().frame(height: heldHeight) }
                        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                        .opacity(isShown ? 1 : 0)
                        .transition(.asymmetric(insertion: .opacity.animation(Self.fadeIn), removal: .identity))
                }
            }
            .onChange(of: isLoading) { _, loading in
                if loading {
                    heldHeight = nil
                    isDrawn = true
                    withAnimation(Self.fadeIn) { isShown = true }
                } else {
                    withAnimation(Self.fadeOut) {
                        isShown = false
                    } completion: {
                        // A read that began again meanwhile keeps it.
                        if !isShown { isDrawn = false }
                    }
                }
            }
            .allowsHitTesting(!isLoading)
    }
}

extension Animation {
    /// How the grape curtain leaves a card once its content is in; what comes alive with the content (the buttons
    /// it enables) follows it at the same pace.
    public static var cardCurtainFadeOut: Animation { .easeInOut(duration: 1.4) }
}

extension EnvironmentValues {
    /// The cards below are being read again: each `FrostedCard` hides its content under the grape curtain.
    @Entry public var cardIsLoading = false
}

extension View {
    /// The grape curtain over a card of the given radius; its content is hidden with `cardContentOpacity`.
    public func cardCurtain(_ isLoading: Bool, radius: CGFloat) -> some View {
        modifier(CardCurtain(isLoading: isLoading, radius: radius))
    }

    /// The content of a card under the curtain steps back entirely, and is not read out. Only its opacity fades, at
    /// the curtain's pace: the content itself comes in whole, so the old one never turns into the new one on screen,
    /// and the card's place on the page is not animated.
    public func cardContentHidden(_ isLoading: Bool) -> some View {
        animation(isLoading ? CardCurtain.fadeIn : CardCurtain.fadeOut) { $0.opacity(isLoading ? 0 : 1) }
            .accessibilityHidden(isLoading)
    }
}
