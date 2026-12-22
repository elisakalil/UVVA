import SwiftUI

/// The app's pull to refresh: four small dots that live as one. They come out of a single dot, burst apart as if
/// turning in depth (the near ones bigger, drawn in front), settle into a little square, and the square turns as it
/// closes back into one dot, over and over. While pulling, the one dot splits into the square as the pull grows.
/// A still square when Reduce Motion is on.
public struct RefreshDots: View {
    /// 0 to 1 while pulling: from one dot to the full square.
    var progress: CGFloat
    var isAnimating: Bool
    /// The dots' color: cream on a page; another where the loading stands over a camera.
    var color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the cycle started: it starts on the square the pull left.
    @State private var start = Date()

    static let count = 4
    static let size: CGFloat = 5
    /// From the middle of the square to the middle of a corner dot: the dots one dot apart.
    static let radius: CGFloat = size * CGFloat(2).squareRoot()
    /// One merge, burst, square and close.
    static let period = 1.6
    /// Where in the cycle the square sits still, so the cycle can start on the square the pull made.
    static let squareStart = 0.45

    public init(progress: CGFloat = 1, isAnimating: Bool = true, color: Color = UVVAColor.creamFill) {
        self.progress = progress
        self.isAnimating = isAnimating
        self.color = color
    }

    public var body: some View {
        let animates = isAnimating && !reduceMotion
        TimelineView(.animation(paused: !animates)) { context in
            let pose = animates
                ? Self.pose(at: context.date.timeIntervalSince(start) / Self.period + Self.squareStart)
                : Self.pulled(reduceMotion && isAnimating ? 1 : progress)
            ZStack {
                ForEach(0..<Self.count, id: \.self) { index in
                    let dot = pose.dot(index)
                    Circle()
                        .frame(width: Self.size, height: Self.size)
                        .scaleEffect(dot.scale)
                        .offset(x: dot.x, y: dot.y)
                        .zIndex(dot.depth)
                }
            }
            .opacity(pose.opacity)
            .frame(width: (Self.radius + Self.size) * 2, height: (Self.radius + Self.size) * 2)
        }
        .foregroundStyle(color)
        .onChange(of: isAnimating) { _, isAnimating in
            if isAnimating { start = Date() }
        }
        .accessibilityHidden(true)
    }

    // MARK: Poses

    /// The four dots as a ring: how far apart, turned how far, and leaning how far back in depth.
    struct Pose {
        /// 0 merged into one dot, 1 the full square.
        var spread: CGFloat
        /// Radians. At π/4 the ring's points are the corners of an upright square.
        var angle: CGFloat
        /// Radians. 0 flat, facing the user; more, and the ring leans back, the near dots bigger.
        var tilt: CGFloat
        var opacity: CGFloat = 1

        func dot(_ index: Int) -> (x: CGFloat, y: CGFloat, scale: CGFloat, depth: Double) {
            let around = angle + CGFloat(index) * .pi / 2
            let x = cos(around) * RefreshDots.radius * spread
            let flatY = sin(around) * RefreshDots.radius * spread
            // Leaning back: the ring's lower half comes toward the user, the upper half goes away.
            let depth = sin(around) * sin(tilt) * spread
            return (x, flatY * cos(tilt), 1 + 0.45 * depth, Double(depth))
        }
    }

    /// One cycle, `phase` counted in cycles: merged, bursting in depth, the square, then turning while it closes.
    static func pose(at phase: Double) -> Pose {
        let turns = phase.rounded(.down)
        let t = CGFloat(phase - turns)
        // Every cycle turns the square a quarter more, so it keeps going round.
        let base = CGFloat(turns) * .pi / 2
        switch t {
        case ..<0.08:
            // One dot, a beat.
            return Pose(spread: 0, angle: base, tilt: 0)
        case ..<0.42:
            // The burst: apart with a little overshoot, half a turn, leaning back and straightening up.
            let u = (t - 0.08) / 0.34
            return Pose(spread: easeOutBack(u), angle: base + .pi / 4 - .pi * (1 - easeOut(u)),
                        tilt: 1.1 * (1 - easeInOut(u)))
        case ..<0.68:
            // The square, still, breathing a little.
            let u = (t - 0.42) / 0.26
            return Pose(spread: 1 + 0.06 * sin(u * .pi), angle: base + .pi / 4, tilt: 0)
        default:
            // The square turns as it draws in, back to one dot.
            let u = (t - 0.68) / 0.32
            return Pose(spread: 1 - easeIn(u), angle: base + .pi / 4 + .pi / 4 * easeInOut(u), tilt: 0)
        }
    }

    /// While pulling: one dot that fades in, then opens into the square.
    static func pulled(_ progress: CGFloat) -> Pose {
        let p = min(1, max(0, progress))
        return Pose(spread: easeOut(min(1, max(0, (p - 0.25) / 0.75))), angle: .pi / 4, tilt: 0,
                    opacity: min(1, p / 0.25))
    }

    private static func easeIn(_ u: CGFloat) -> CGFloat { u * u * u }
    private static func easeOut(_ u: CGFloat) -> CGFloat { 1 - pow(1 - u, 3) }
    private static func easeInOut(_ u: CGFloat) -> CGFloat { u * u * (3 - 2 * u) }
    private static func easeOutBack(_ u: CGFloat) -> CGFloat {
        let overshoot: CGFloat = 1.6
        let v = u - 1
        return 1 + (overshoot + 1) * v * v * v + overshoot * v * v
    }
}

public extension View {
    /// Pull to refresh with `RefreshDots`. Put it on the `ScrollView`.
    func dotsRefreshable(_ action: @escaping @MainActor () async -> Void) -> some View {
        modifier(DotsRefreshable(action: action))
    }
}

/// Pull to refresh drawn by the app, without the system's refresh control: pulled past `trigger` and let go, the top
/// stays open by `held` while the dots run, for at least `minimumDuration`, then closes smoothly as the dots fade.
struct DotsRefreshable: ViewModifier {
    var action: @MainActor () async -> Void
    @State private var scroll = ScrollTop()
    /// The top inset with nothing held open: where the content rests.
    @State private var restInset: CGFloat = 0
    @State private var isDragging = false
    /// Pulled past `trigger` in this drag: letting go refreshes.
    @State private var isArmed = false
    @State private var isRefreshing = false
    /// The room held open over the content: `held` while refreshing, easing back to 0 at the end.
    @State private var margin: CGFloat = 0

    /// How far to pull before letting go refreshes.
    static let trigger: CGFloat = 72
    /// The room kept open over the content while the dots run.
    static let held: CGFloat = 52
    /// The dots run at least this long, so the refresh is seen to happen.
    static let minimumDuration: Duration = .seconds(4)
    /// How long the content takes to slide back into place.
    static let closeDuration = 0.5

    /// How far the content sits below where it rests.
    private var gap: CGFloat { max(0, -(scroll.offset + restInset)) }

    func body(content: Content) -> some View {
        content
            .contentMargins(.top, margin, for: .scrollContent)
            // A glass backdrop on the scroll view keeps its panes on the content, which the margin moves down.
            .environment(\.refreshTopMargin, margin)
            // Only a pull past the top matters: further down every offset reads as the resting one, so scrolling the
            // page reports nothing and redraws nothing.
            .onScrollGeometryChange(for: ScrollTop.self) {
                ScrollTop(offset: min($0.contentOffset.y, -$0.contentInsets.top), inset: $0.contentInsets.top)
            } action: { _, top in
                scroll = top
                if !isRefreshing { restInset = top.inset }
                if isDragging, !isRefreshing, gap >= Self.trigger { isArmed = true }
            }
            .onScrollPhaseChange { _, phase in
                isDragging = phase == .interacting
                if !isDragging, isArmed {
                    isArmed = false
                    refresh()
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: isArmed) { _, armed in armed }
            .overlay(alignment: .top) {
                RefreshDots(progress: isRefreshing ? 1 : min(1, gap / Self.trigger), isAnimating: isRefreshing)
                    .frame(maxWidth: .infinity)
                    .frame(height: isRefreshing ? max(gap, margin) : gap)
                    .offset(y: restInset)
                    .opacity(isRefreshing ? min(1, margin / Self.held) : gap > 6 ? 1 : 0)
                    .allowsHitTesting(false)
                    .ignoresSafeArea(edges: .top)
            }
            .accessibilityAction(named: Text("Refresh", bundle: .module)) {
                if !isRefreshing { refresh() }
            }
    }

    private func refresh() {
        isRefreshing = true
        // Let go further down than this, the content settles onto it as it would onto the top.
        margin = Self.held
        Task { @MainActor in
            let started = ContinuousClock.now
            await action()
            let left = Self.minimumDuration - (ContinuousClock.now - started)
            if left > .zero { try? await Task.sleep(for: left) }
            await close()
            isRefreshing = false
        }
    }

    /// The content slides back up into place as the dots fade. SwiftUI does not animate a scroll view's margins, so
    /// the margin is stepped every frame along an ease-in-out.
    private func close() async {
        let start = ContinuousClock.now
        while true {
            let elapsed = start.duration(to: .now) / .seconds(1)
            let u = min(1, elapsed / Self.closeDuration)
            let eased = u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2
            margin = Self.held * CGFloat(1 - eased)
            if u >= 1 { return }
            try? await Task.sleep(for: .milliseconds(8))
        }
    }
}

private struct ScrollTop: Equatable {
    var offset: CGFloat = 0
    var inset: CGFloat = 0
}
