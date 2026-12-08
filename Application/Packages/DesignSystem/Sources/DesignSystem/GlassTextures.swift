import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// Textures for the ground glass, rendered once: the page photo under a heavy blur, and a fine grain.
/// Rendering them takes a moment; first read while the Home was being built, they held the main thread and froze
/// the Splash, so the app prepares them off it during the Splash (`prepare()`).
public enum GlassTextures {
    static let photoName = "Background"
    static let hillsPhotoName = "BackgroundHills"
    /// Blur of the glass in points, measured on the photo as it fills a 402 pt-wide screen.
    static let blurPoints: CGFloat = 9
    /// A lighter blur for the centre of cards, which is a touch clearer than the edge.
    static let centerBlurPoints: CGFloat = 7

    /// The photo blurred far beyond what a system material does, so the vineyard reads as soft patches of colour.
    static let blurredPhoto = blurred(photoName, by: blurPoints)
    static let lightlyBlurredPhoto = blurred(photoName, by: centerBlurPoints)
    /// The same for the hills (bg2), for glass over a page that shows them (Friends).
    static let blurredHills = blurred(hillsPhotoName, by: blurPoints)
    static let lightlyBlurredHills = blurred(hillsPhotoName, by: centerBlurPoints)
    /// The page photo softened as Contacts shows it (`SoftPageBackground`): the light blur, laid at `softPhotoOpacity`
    /// over moss, under a shade from `softShade` at the top to its upper bound at the foot. One opaque picture, so a
    /// list scrolling over it is composed without a live blur, tint or gradient to work out again on every frame.
    static let softPagePhoto = lightlyBlurredPhoto.map(softened)
    static let softPhotoOpacity = 0.95
    static let softShade = 0.2...0.5

    /// The heavily blurred copy of the page photo behind the glass.
    static func blurred(_ photo: GlassPhoto) -> UIImage? {
        switch photo {
        case .vineyard: blurredPhoto
        case .hills: blurredHills
        }
    }

    /// The lightly blurred copy, for the clearer centre of cards.
    static func lightlyBlurred(_ photo: GlassPhoto) -> UIImage? {
        switch photo {
        case .vineyard: lightlyBlurredPhoto
        case .hills: lightlyBlurredHills
        }
    }

    /// One Core Image context for all the glass: each one is slow to create.
    static let context = CIContext()

    /// Renders every texture off the main thread, so the first glass on screen finds them ready, together with the
    /// edge light of the panes on screen after the Splash, at the screen's `scale`.
    public static func prepare(scale: CGFloat) async {
        await Task.detached(priority: .userInitiated) {
            _ = blurredPhoto
            _ = lightlyBlurredPhoto
            _ = blurredHills
            _ = lightlyBlurredHills
            _ = softPagePhoto
            _ = grain
            EdgeLightImage.prepare(scale: scale)
        }.value
    }

    private static func blurred(_ name: String, by points: CGFloat) -> UIImage? {
        guard let source = UIImage(named: name, in: .module, with: nil), let input = CIImage(image: source) else { return nil }
        let blur = CIFilter.gaussianBlur()
        // Clamp first so the edges blur into the photo's own colours instead of into transparency.
        blur.inputImage = input.clampedToExtent()
        blur.radius = Float(points * source.size.width * source.scale / 402)
        guard let output = blur.outputImage?.cropped(to: input.extent),
              let cg = context.createCGImage(output, from: input.extent) else { return nil }
        return UIImage(cgImage: cg, scale: source.scale, orientation: source.imageOrientation)
    }

    /// `photo` over moss and under the shade, drawn as the screen would draw them, so it matches the live layers.
    private static func softened(_ photo: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = photo.scale
        format.opaque = true
        let bounds = CGRect(origin: .zero, size: photo.size)
        return UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
            UIColor(UVVAColor.moss).setFill()
            context.fill(bounds)
            photo.draw(in: bounds, blendMode: .normal, alpha: softPhotoOpacity)
            let shade = UIColor(Color(hex: 0x181E12))
            let colors = [shade.withAlphaComponent(softShade.lowerBound).cgColor,
                          shade.withAlphaComponent(softShade.upperBound).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: CGPoint(x: 0, y: bounds.minY),
                                                     end: CGPoint(x: 0, y: bounds.maxY), options: [])
            }
        }
    }

    /// Fine grain like sandblasted glass, tiled over the glass at one texel per device pixel: dense, faint and
    /// white only, so it lightens and softens what is behind instead of showing as separate specks.
    /// Each speck's alpha is `random^grainCurve × grainMaxAlpha`, then softened across its neighbours.
    static let grainMaxAlpha = 0.35
    /// Lower means more specks near the strongest; higher leaves most of them close to nothing.
    static let grainCurve = 1.5

    static let grain: CGImage? = {
        let side = 384
        var generator = SystemRandomNumberGenerator()
        let raw = (0..<(side * side)).map { _ in
            pow(Double.random(in: 0...1, using: &generator), grainCurve) * grainMaxAlpha
        }
        // A 3×3 soften that wraps around the tile's edges, so the tiles still meet without a seam.
        let weights: [Double] = [1, 2, 1, 2, 4, 2, 1, 2, 1]
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side {
            for x in 0..<side {
                var alpha = 0.0
                for dy in -1...1 {
                    for dx in -1...1 {
                        let index = ((y + dy + side) % side) * side + (x + dx + side) % side
                        alpha += raw[index] * weights[(dy + 1) * 3 + dx + 1]
                    }
                }
                let value = UInt8((alpha / 16 * 255).rounded())
                let i = (y * side + x) * 4
                // Premultiplied white.
                pixels[i] = value
                pixels[i + 1] = value
                pixels[i + 2] = value
                pixels[i + 3] = value
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let cg = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                               space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        return cg
    }()
}
