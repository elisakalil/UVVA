import SwiftUI
import UIKit

/// The grape curtain for a screen that is still being made: the same bunches as `GrapeCurtain`, but moved by Core
/// Animation, in the system's render process. `GrapeCurtain` is drawn from the main thread's clock and stands still
/// whenever the main thread is busy; this one, once on screen, keeps running whatever the app does.
public struct SteadyGrapeCurtain: UIViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeUIView(context: Context) -> SteadyGrapeCurtainView { SteadyGrapeCurtainView() }

    public func updateUIView(_ view: SteadyGrapeCurtainView, context: Context) { view.isStill = reduceMotion }
}

public final class SteadyGrapeCurtainView: UIView {
    var isStill = false { didSet { if isStill != oldValue { rebuild() } } }
    private var sprites: [CGImage] = []
    private var builtSize: CGSize = .zero
    private let fade = CAGradientLayer()

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        // The same soft edges as `GrapeCurtainFrame`.
        fade.colors = [UIColor.clear.cgColor, UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
        fade.locations = [0, 0.24, 0.62, 1]
        layer.mask = fade
        if let ready = GrapeSprites.ready {
            sprites = ready.compactMap(Self.tinted)
        } else {
            Task { [weak self] in
                let made = await GrapeSprites.prepare()
                self?.sprites = made.compactMap(Self.tinted)
                self?.rebuild()
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override public func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != builtSize else { return }
        rebuild()
    }

    private func rebuild() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        builtSize = bounds.size
        fade.frame = bounds
        layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        guard !sprites.isEmpty else { return }
        for fall in GrapeCurtainField.falls(in: bounds.size) {
            let image = sprites[fall.sprite % sprites.count]
            let grape = CALayer()
            grape.contents = image
            grape.opacity = Float(fall.opacity)
            grape.bounds.size = CGSize(width: fall.height * CGFloat(image.width) / CGFloat(max(image.height, 1)),
                                       height: fall.height)
            let start = fall.start.truncatingRemainder(dividingBy: fall.cycle)
            grape.position = CGPoint(x: fall.x, y: start - GrapeCurtainField.margin)
            layer.addSublayer(grape)
            if !isStill { animate(grape, fall: fall, start: start) }
        }
    }

    private func animate(_ grape: CALayer, fall: GrapeCurtainField.Fall, start: CGFloat) {
        let down = CABasicAnimation(keyPath: "position.y")
        down.fromValue = -GrapeCurtainField.margin
        down.toValue = fall.cycle - GrapeCurtainField.margin
        down.duration = Double(fall.cycle / fall.speed)
        down.timeOffset = Double(start / fall.speed)
        down.repeatCount = .infinity
        // Kept when the app goes to the background and comes back.
        down.isRemovedOnCompletion = false
        grape.add(down, forKey: "down")

        let half = Double.pi / GrapeCurtainField.swayRate
        let sway = CABasicAnimation(keyPath: "position.x")
        sway.fromValue = fall.x - GrapeCurtainField.sway
        sway.toValue = fall.x + GrapeCurtainField.sway
        sway.duration = half
        sway.timeOffset = (fall.swayPhase / GrapeCurtainField.swayRate).truncatingRemainder(dividingBy: half * 2)
        sway.autoreverses = true
        sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        sway.repeatCount = .infinity
        sway.isRemovedOnCompletion = false
        grape.add(sway, forKey: "sway")
    }

    /// The bunch in cream: a layer has no template images.
    private static func tinted(_ sprite: CGImage) -> CGImage? {
        let size = CGSize(width: sprite.width, height: sprite.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let rect = CGRect(origin: .zero, size: size)
            UIImage(cgImage: sprite).draw(in: rect)
            context.cgContext.setBlendMode(.sourceIn)
            UIColor(UVVAColor.creamFill).setFill()
            context.cgContext.fill(rect)
        }.cgImage
    }
}
