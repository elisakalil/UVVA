import ImageIO
import SwiftUI
import UIKit

/// The person's photo in a circle; without one, the default picture (YOU-R01): the cream figure over the hills of the
/// page photo, as a still crop (`DefaultAvatar`, 480 px), so no avatar loads the whole page photo to show a corner of it.
public struct Avatar: View {
    var photo: Data?
    var size: CGFloat
    @Environment(\.displayScale) private var displayScale

    public init(photo: Data?, size: CGFloat = 56) {
        self.photo = photo
        self.size = size
    }

    public var body: some View {
        Group {
            if let photo, let image = AvatarImages.image(photo, pixels: size * displayScale) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image("DefaultAvatar", bundle: .module).resizable().scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// The avatars' photos, decoded once at the size they are shown and kept: drawing an avatar again reuses the same
/// bitmap instead of decoding the 512 px JPEG on every pass.
@MainActor
enum AvatarImages {
    private static let cache: NSCache<Key, UIImage> = {
        let cache = NSCache<Key, UIImage>()
        cache.countLimit = 200
        return cache
    }()

    static func image(_ data: Data, pixels: CGFloat) -> UIImage? {
        let key = Key(data: data, pixels: Int(pixels.rounded(.up)))
        if let image = cache.object(forKey: key) { return image }
        guard let image = decode(data, pixels: key.pixels) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Shrunk by ImageIO straight from the file, and decoded now rather than on the first frame it is drawn.
    private static func decode(_ data: Data, pixels: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, pixels)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    /// The photo's bytes and the size it is drawn at. Equal photos share one entry, whoever holds them.
    private final class Key: NSObject {
        let data: Data
        let pixels: Int

        init(data: Data, pixels: Int) {
            self.data = data
            self.pixels = pixels
        }

        override var hash: Int {
            var hasher = Hasher()
            hasher.combine(data.count)
            hasher.combine(data.prefix(64))
            hasher.combine(data.suffix(64))
            hasher.combine(pixels)
            return hasher.finalize()
        }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? Key else { return false }
            return pixels == other.pixels && data == other.data
        }
    }
}

/// A photo kept as data, shrunk once to the size it is drawn and kept, filling its frame: the wine labels on small tiles.
public struct PhotoThumbnail: View {
    var data: Data
    var size: CGFloat
    @Environment(\.displayScale) private var displayScale

    public init(data: Data, size: CGFloat) {
        self.data = data
        self.size = size
    }

    public var body: some View {
        if let image = AvatarImages.image(data, pixels: size * displayScale) {
            Image(uiImage: image).resizable().scaledToFill()
        }
    }
}
