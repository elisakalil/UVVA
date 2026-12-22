import CoreUI
import DesignSystem
import SwiftUI

/// A card of the grid: the front label, rounded, the verdict at the top right in the scanner's yellow,
/// the match and the name at the lower left; the closer the match, the bigger the card and its type (CELLAR-R06, R09).
struct CellarCover: View {
    var model: CellarItemUIModel
    var photo: UIImage?
    var size: CellarMosaic.Size

    private let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    var body: some View {
        // The photo sits in an overlay, so filling it never widens the card past its frame.
        CellarPalette.coverGround
            .overlay {
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else {
                    UVVAPhoto.background.resizable().scaledToFill()
                }
            }
            .overlay { CellarPalette.coverVeil }
            .overlay {
                // A shade under the caption, so it reads over a bright label.
                LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.5), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .overlay {
                // One column, so a long name on a narrow card never runs under the verdict.
                VStack(alignment: .leading, spacing: 6) {
                    tag.frame(maxWidth: .infinity, alignment: .trailing)
                    caption.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
                .padding(size == .full ? 18 : 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(shape)
            // `clipShape` cuts what shows, not what is tappable: the card takes taps only within its own shape.
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.accessibilityLabel)
    }

    /// The match, large ("82%"), over the name, on as many lines as it needs; it shrinks before it is ever cut short.
    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !model.percent.isEmpty {
                Text(model.percent)
                    .font(UVVAFont.sans(percentSize, .light))
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Text(model.name)
                .font(UVVAFont.sans(size == .full ? 16 : 13))
                .lineLimit(nil)
                .minimumScaleFactor(0.65)
                .multilineTextAlignment(.leading)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
    }

    /// The verdict in RedGrapes, in the scanner's subtitle yellow, straight on the photo.
    private var tag: some View {
        Text(model.tag.uppercased())
            .font(UVVAFont.redGrapes(size == .full ? 22 : 16))
            .tracking(0.6)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .subtitled()
    }

    private var percentSize: CGFloat {
        switch size {
        case .full: 44
        case .wide: 36
        case .large: 32
        case .half: 28
        case .small: 26
        case .third: 24
        }
    }
}
