import SwiftUI

/// The vineyard photo (bg1) behind full pages.
/// The Quiz and the Onboarding show it softer: faded and blurred. The You tab shows only the hills (bg2).
public struct PageBackground: View {
    var photo: Image
    var photoOpacity: Double
    var blur: CGFloat
    var veiled: Bool

    /// The light veil over the photo on the You tab: darker towards the bottom, so the cream text reads.
    static let veil = LinearGradient(colors: [Color(hex: 0x181E12).opacity(0.35), Color(hex: 0x181E12).opacity(0.55)],
                                     startPoint: .top, endPoint: .bottom)

    public init(photo: Image = UVVAPhoto.background, photoOpacity: Double = 1, blur: CGFloat = 0, veiled: Bool = false) {
        self.photo = photo
        self.photoOpacity = photoOpacity
        self.blur = blur
        self.veiled = veiled
    }

    public var body: some View {
        (photoOpacity < 1 ? UVVAColor.moss : Color.clear)
            .overlay {
                photo
                    .resizable()
                    .scaledToFill()
                    .opacity(photoOpacity)
                    .blur(radius: blur, opaque: true)
            }
            .overlay { if veiled { Self.veil } }
            .clipped()
            .ignoresSafeArea()
    }
}

/// The page photo softened, as on Contacts: blurred, over moss, under a shade that darkens towards the foot. A single
/// opaque picture rendered once off the main thread (`GlassTextures.softPagePhoto`), not a live blur under a tint and
/// a gradient, so a list scrolling over it costs nothing to compose.
public struct SoftPageBackground: View {
    public init() {}

    /// The softened photo, for pieces of this background (`PageBackgroundPiece`) laid over what scrolls on it.
    public static var photo: Image {
        GlassTextures.softPagePhoto.map { Image(uiImage: $0) } ?? UVVAPhoto.background
    }

    public var body: some View {
        Color.clear
            .overlay { Self.photo.resizable().scaledToFill() }
            .clipped()
            .ignoresSafeArea()
    }
}

/// The part of a page's background that sits behind this view: the same photo and veil, laid out over the whole
/// page (`pageFrame`, in global coordinates) and shifted so it lines up with the page around it. A clear control
/// filled with it looks see-through, yet hides what scrolls under it.
public struct PageBackgroundPiece: View {
    var photo: Image
    var veiled: Bool
    var pageFrame: CGRect

    public init(photo: Image = UVVAPhoto.background, veiled: Bool = false, pageFrame: CGRect) {
        self.photo = photo
        self.veiled = veiled
        self.pageFrame = pageFrame
    }

    public var body: some View {
        Color.clear.overlay(alignment: .topLeading) {
            Color.clear
                .overlay { photo.resizable().scaledToFill() }
                .overlay { if veiled { PageBackground.veil } }
                .frame(width: pageFrame.width, height: pageFrame.height)
                .clipped()
                // Shifted at render time, as the glass does, so a moving sheet doesn't lay it out again.
                .visualEffect { content, proxy in
                    let frame = proxy.frame(in: .global)
                    return content.offset(x: pageFrame.minX - frame.minX, y: pageFrame.minY - frame.minY)
                }
        }
        .clipped()
        .allowsHitTesting(false)
    }
}
