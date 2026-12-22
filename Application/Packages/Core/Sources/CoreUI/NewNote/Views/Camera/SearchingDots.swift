#if os(iOS)
import SwiftUI

/// CELLAR-R16b: while no wine is in view, three dots in the scanner's yellow dart over the whole screen, as if
/// looking for the label: each runs to a random spot anywhere, then at once to another, at its own erratic pace. No
/// pattern, no path that repeats.
struct SearchingDots: View {
    var color: Color
    var count = 3

    /// Each dot's own seed, made once for the view's life.
    @State private var seeds: [UInt64]

    init(color: Color, count: Int = 3) {
        self.color = color
        self.count = count
        _seeds = State(initialValue: (0..<count).map { _ in UInt64.random(in: 1...UInt64.max) })
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                for seed in seeds {
                    let point = Self.point(seed: seed, at: time)
                    let rect = CGRect(x: point.x * size.width - 3.5, y: point.y * size.height - 3.5, width: 7, height: 7)
                    context.fill(Path(ellipseIn: rect), with: .color(color))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Where a dot is at `time`, 0 to 1 across and down: legs between random spots anywhere on the screen, each dot
    /// at its own pace (a leg of 0.3 to 0.65 s), eased in and out, so the three never move together.
    private static func point(seed: UInt64, at time: Double) -> CGPoint {
        let length = 0.3 + 0.35 * unit(seed, -1, 9)
        let leg = floor(time / length)
        let progress = time / length - leg
        let eased = progress * progress * (3 - 2 * progress)
        let from = spot(seed, leg - 1)
        let to = spot(seed, leg)
        return CGPoint(x: from.x + (to.x - from.x) * eased, y: from.y + (to.y - from.y) * eased)
    }

    /// A random spot for this dot and leg, kept off the very edges.
    private static func spot(_ seed: UInt64, _ leg: Double) -> CGPoint {
        CGPoint(x: 0.06 + 0.88 * unit(seed, leg, 1), y: 0.08 + 0.84 * unit(seed, leg, 2))
    }

    /// A number from 0 to 1 that is the same for the same seed, leg and salt: a hash, so no state is kept per frame.
    private static func unit(_ seed: UInt64, _ leg: Double, _ salt: UInt64) -> Double {
        var value = seed ^ (UInt64(bitPattern: Int64(leg)) &* 0x9E37_79B9_7F4A_7C15) ^ (salt &* 0xBF58_476D_1CE4_E5B9)
        value ^= value >> 30
        value &*= 0xBF58_476D_1CE4_E5B9
        value ^= value >> 27
        value &*= 0x94D0_49BB_1331_11EB
        value ^= value >> 31
        return Double(value >> 11) / Double(1 << 53)
    }
}
#endif
