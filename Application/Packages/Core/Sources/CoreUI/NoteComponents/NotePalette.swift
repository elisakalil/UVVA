#if os(iOS)
import DesignSystem
import SwiftUI

/// The paper of the tasting note, from its artboard.
public enum NotePalette {
    public static let paper = Color(hex: 0xEFE8DA)
    public static let ink = UVVAColor.ink
    static let cameraGround = Color(hex: 0x0F130C)
    static let veil = Color(hex: 0x0E130A).opacity(0.58)
    /// The scanner's one yellow, a film's subtitles: every word, line, dot, avatar and loader over the camera, so
    /// none is a shade apart.
    public static let butter = Color(hex: 0xF2D45C)
    /// CELLAR-R16b: the dots where the camera finds text, the friends chosen, the loader: the scanner's yellow.
    static let readDot = butter
    /// The words over the camera: the scanner's yellow.
    static let subtitle = butter
    /// Behind a label photo while it loads.
    public static let photoGround = Color(hex: 0x1C2017)
    /// The tag on the front label.
    public static let tag = Color(hex: 0xC4E2EC)
}

/// The live camera as a film's frame: the whole picture a little darker, in a warm grey, so the subtitle-yellow
/// words read on any scene. One even veil, nothing graded around the words.
struct CameraFilmFilter: View {
    var body: some View {
        ZStack {
            Color(hex: 0x2F2A22).opacity(0.42)
            // A trace of old film's yellow.
            Color(hex: 0xB9A46A).opacity(0.07)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Words over the camera as a film's subtitles: the subtitle yellow, firm, with the thin dark edge subtitles have.
struct SubtitleText: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(NotePalette.subtitle)
            .shadow(color: Color(hex: 0x1A140C).opacity(0.7), radius: 0.5, y: 1)
    }
}

extension View {
    /// See `SubtitleText`.
    public func subtitled() -> some View { modifier(SubtitleText()) }
}
#endif
