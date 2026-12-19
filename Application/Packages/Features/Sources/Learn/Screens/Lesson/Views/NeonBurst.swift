import DesignSystem
import SwiftUI

/// The XP landing: a spray of fine grains in neon grape, like the progress bar, flying out over most of the screen,
/// slowing, drifting down a little and fading. Each grain is a sharp core over a soft glow. Drawn in one Canvas, so
/// a hundred grains cost one view. Nothing under Reduce Motion.
struct NeonBurst: View {
    var isOn: Bool
    /// 1 flies the grains over most of the screen; smaller keeps them close, for a quick finishing pop.
    var reach: Double = 1
    /// 1 is the full burst; smaller plays it faster.
    var pace: Double = 1
    /// How many of the grains to use.
    var count = 110
    /// Sparks: each grain a short bright streak along its flight that flickers out, rather than a round grain.
    var sparks = false

    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let duration = 1.8
    private static let grains: [Grain] = {
        var random = SeededRandom(seed: 0x5EED)
        return (0..<110).map { _ in
            let angle = random.next() * 2 * .pi
            return Grain(dx: cos(angle), dy: sin(angle) - 0.25,
                         distance: 90 + random.next() * 380,
                         size: 1.2 + random.next() * 2.4,
                         life: 0.9 + random.next() * 0.9,
                         tint: random.next())
        }
    }()

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { context in
            Canvas { canvas, size in
                guard let start else { return }
                let time = context.date.timeIntervalSince(start) / pace
                guard time < Self.duration else { return }
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                // Each grain: where it is now, and where it was a moment ago (the spark's tail).
                func place(_ grain: Grain, at time: Double) -> CGPoint {
                    let eased = 1 - pow(1 - min(1, time / grain.life), 3)
                    return CGPoint(x: center.x + grain.dx * grain.distance * reach * eased,
                                   y: center.y + grain.dy * grain.distance * reach * eased + 60 * reach * time * time)
                }
                let grains = Self.grains.prefix(count).compactMap { grain -> (CGPoint, CGPoint, Grain, Double)? in
                    let progress = time / grain.life
                    guard progress < 1 else { return nil }
                    var alpha = pow(1 - progress, 1.3)
                    // Sparks flicker as they die.
                    if sparks { alpha *= 0.55 + 0.45 * sin(time * 46 + grain.tint * 20) }
                    return (place(grain, at: time), place(grain, at: max(0, time - 0.06)), grain, max(0, alpha))
                }
                func mark(_ head: CGPoint, _ tail: CGPoint, width: Double) -> Path {
                    if sparks {
                        var path = Path()
                        path.move(to: tail)
                        path.addLine(to: head)
                        return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
                    }
                    return Path(ellipseIn: CGRect(x: head.x - width / 2, y: head.y - width / 2, width: width, height: width))
                }
                // The glow: every grain, larger, through one blur.
                canvas.drawLayer { glow in
                    glow.addFilter(.blur(radius: sparks ? 3 : 5))
                    for (head, tail, grain, alpha) in grains {
                        glow.fill(mark(head, tail, width: grain.size * (sparks ? 2.2 : 5.2)),
                                  with: .color(grain.color.opacity(alpha * 0.8)))
                    }
                }
                // The cores, sharp and bright.
                for (head, tail, grain, alpha) in grains {
                    canvas.fill(mark(head, tail, width: sparks ? max(1, grain.size * 0.6) : grain.size),
                                with: .color(grain.core.opacity(alpha)))
                }
            }
        }
        .frame(width: 900, height: 1000)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: isOn) { _, isOn in
            guard isOn, !reduceMotion else { return }
            start = .now
            Task {
                try? await Task.sleep(for: .seconds(Self.duration * pace))
                start = nil
            }
        }
    }

    private struct Grain {
        var dx: Double
        var dy: Double
        var distance: Double
        var size: Double
        var life: Double
        /// 0 to 1: which neon the grain glows in.
        var tint: Double

        var color: Color { tint < 0.7 ? UVVAColor.grape : tint < 0.9 ? Color(hex: 0xC9B6FF) : LessonPalette.ink }
        var core: Color { tint < 0.7 ? Color(hex: 0xE4D9FF) : .white }
    }

    /// A small fixed-seed generator, so the burst looks the same every time it plays.
    private struct SeededRandom {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53)
        }
    }
}
