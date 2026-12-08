#if os(iOS)
import SwiftUI
import UIKit

/// The two moves of the back label (CELLAR-R17), shown by the drawn bottle itself: it turns around, its front label
/// going off one side and the back label coming in from the other (1), then it turns slowly one way and the other, the
/// back label passing in front of the camera (2). The labels are cut out of the drawing: what is behind shows through.
///
/// The drawing is flat, but a bottle is the same from every side: turning it only moves its labels round the glass.
/// So the bottle stays still, plain white as drawn, and each label is cut in thin slices, each where its piece of the
/// label would be on the glass: wide at the middle, squeezed towards the sides, gone behind.
struct CaptureBottleTurn: View {
    var height: CGFloat = 124
    var ink: Color = .white
    /// One moment of the loop held still, instead of the loop: to look at it.
    var pose: Pose?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let width = height * Sketch.size.width / Sketch.size.height
        Group {
            if let images = Sketch.images {
                if let pose {
                    canvas(images, pose: pose)
                } else if reduceMotion {
                    canvas(images, pose: Pose(angle: 0, opacity: 1))
                } else {
                    TimelineView(.animation) { context in
                        canvas(images, pose: Pose.at(context.date.timeIntervalSinceReferenceDate))
                    }
                }
            }
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    private func canvas(_ images: (bottle: Image, label: Image), pose: Pose) -> some View {
        Canvas { context, size in
            let scale = size.height / Sketch.size.height
            context.opacity = pose.opacity
            context.drawLayer { glass in
                var bottle = glass.resolve(images.bottle)
                bottle.shading = .color(ink)
                glass.draw(bottle, in: CGRect(origin: .zero, size: size))
                // The labels cut out of the drawing.
                let label = glass.resolve(images.label)
                glass.blendMode = .destinationOut
                drawLabel(label, at: pose.angle, scale: scale, in: &glass)
                drawLabel(label, at: pose.angle + 180, scale: scale, in: &glass)
            }
            drawText(at: pose.angle + 180, scale: scale, in: &context)
        }
    }

    // MARK: The glass

    /// Where a point of the label at `angle` degrees round the bottle shows, from the left of the drawing; nil when it
    /// is behind.
    private static func x(_ angle: Double, scale: CGFloat) -> CGFloat {
        CGFloat(Sketch.axis + Sketch.radius * sin(angle * .pi / 180)) * scale
    }

    /// The label's piece at `u` (0 its left edge, 1 its right), as the bottle is turned by `turn` degrees.
    private static func angle(_ u: Double, turn: Double) -> Double {
        turn + Sketch.labelFrom + u * (Sketch.labelTo - Sketch.labelFrom)
    }

    /// The label in slices, each squeezed as the glass turns away; the slices behind the bottle are left out.
    private func drawLabel(_ label: GraphicsContext.ResolvedImage, at turn: Double, scale: CGFloat,
                           in context: inout GraphicsContext) {
        let slices = 32
        let top = Sketch.label.minY * scale, height = Sketch.label.height * scale
        let fullWidth = Sketch.label.width * scale
        for slice in 0..<slices {
            let u0 = Double(slice) / Double(slices), u1 = Double(slice + 1) / Double(slices)
            let a0 = Self.angle(u0, turn: turn), a1 = Self.angle(u1, turn: turn)
            // Only the front half of the glass shows.
            guard cos((a0 + a1) / 2 * .pi / 180) > 0 else { continue }
            let x0 = Self.x(Self.facing(a0), scale: scale), x1 = Self.x(Self.facing(a1), scale: scale)
            guard x1 - x0 > 0.05 else { continue }
            // The whole label stretched so that this slice falls between x0 and x1.
            let stretch = (x1 - x0) / (CGFloat(u1 - u0) * fullWidth)
            let imageRect = CGRect(x: x0 - CGFloat(u0) * fullWidth * stretch, y: top,
                                   width: fullWidth * stretch, height: height)
            context.drawLayer { layer in
                // A hair wider, so the slices meet without a seam.
                layer.clip(to: Path(CGRect(x: x0 - 0.3, y: top, width: x1 - x0 + 0.6, height: height)))
                layer.draw(label, in: imageRect)
            }
        }
    }

    /// The angle kept to the front half of the glass: a slice going round the side ends at the bottle's edge.
    private static func facing(_ angle: Double) -> Double {
        var angle = angle.truncatingRemainder(dividingBy: 360)
        if angle > 180 { angle -= 360 }
        if angle < -180 { angle += 360 }
        return min(90, max(-90, angle))
    }

    /// The back label's lines of text, following the glass as the label does.
    private func drawText(at turn: Double, scale: CGFloat, in context: inout GraphicsContext) {
        let lines: [(v: Double, from: Double, to: Double)] = [
            (0.24, 0.2, 0.8), (0.4, 0.14, 0.86), (0.56, 0.14, 0.86), (0.72, 0.14, 0.62)
        ]
        for line in lines {
            var path = Path()
            var isDrawing = false
            let y = (Sketch.label.minY + line.v * Sketch.label.height) * scale
            for step in 0...24 {
                let u = line.from + (line.to - line.from) * Double(step) / 24
                let angle = Self.angle(u, turn: turn)
                guard cos(angle * .pi / 180) > 0.05 else {
                    isDrawing = false
                    continue
                }
                let point = CGPoint(x: Self.x(Self.facing(angle), scale: scale), y: y)
                if isDrawing { path.addLine(to: point) } else { path.move(to: point) }
                isDrawing = true
            }
            context.stroke(path, with: .color(ink.opacity(0.6)),
                           style: StrokeStyle(lineWidth: max(0.8, 5.5 * scale), lineCap: .round))
        }
    }

    // MARK: The motion

    /// The bottle at one moment of its loop.
    struct Pose: Equatable {
        /// How far it has turned, in degrees: 0 shows the front label as drawn, 180 the back label.
        var angle: Double
        var opacity: Double

        /// A loop of 8.4 seconds: the front a moment; turned around (1); a beat; then turned slowly one way and the
        /// other (2); faded out to begin again.
        static func at(_ time: TimeInterval) -> Pose {
            let t = time.truncatingRemainder(dividingBy: 8.4)
            func eased(_ from: Double, _ to: Double) -> Double {
                let p = min(1, max(0, (t - from) / (to - from)))
                return p * p * (3 - 2 * p)
            }
            switch t {
            case ..<0.8:
                return Pose(angle: 0, opacity: eased(0, 0.3))
            case ..<2.4:
                return Pose(angle: 180 * eased(0.8, 2.4), opacity: 1)
            case ..<3.0:
                return Pose(angle: 180, opacity: 1)
            case ..<7.6:
                let sway = sin((t - 3.0) / 4.6 * 2 * .pi)
                return Pose(angle: 180 + 50 * sway, opacity: 1)
            default:
                return Pose(angle: 180, opacity: 1 - eased(7.6, 8.1))
            }
        }
    }
}

/// The drawing, without its ground (`BottleSketch`), and its label alone (`BottleSketchLabel`), measured in the
/// drawing's pixels.
private enum Sketch {
    static let size = CGSize(width: 201, height: 826)
    /// Where the label lies in the drawing.
    static let label = CGRect(x: 45, y: 506, width: 136, height: 128)
    /// The middle of the bottle's body, and half its width.
    static let axis = 98.5
    static let radius = 91.5
    /// The label's edges, in degrees round the bottle, as drawn: a little to the right of the middle.
    static var labelFrom: Double { asin((label.minX - axis) / radius) * 180 / .pi }
    static var labelTo: Double { asin(min(1, (label.maxX - axis) / radius)) * 180 / .pi }

    /// Read once: both drawings, ready for the ink to be chosen.
    @MainActor static let images: (bottle: Image, label: Image)? = {
        guard let bottle = image("BottleSketch"), let label = image("BottleSketchLabel") else { return nil }
        return (bottle, label)
    }()

    private static func image(_ name: String) -> Image? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        return Image(uiImage: image).renderingMode(.template)
    }
}
#endif
