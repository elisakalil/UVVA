import SwiftUI

/// The bento grid: rounded cards whose width follows the match, the closest across the whole page (CELLAR-R06).
/// `items` come already arranged to fit.
struct CellarGrid: View {
    var items: [CellarItemUIModel]
    var photos: [String: UIImage]
    /// No more wines are on their way: a card without a partner closes the grid.
    var isComplete: Bool
    var onApproachEnd: () -> Void
    var onOpen: (String) -> Void

    @State private var width: CGFloat = 0

    private let spacing: CGFloat = 8
    private let margin: CGFloat = 12

    var body: some View {
        let rows = CellarMosaic.rows(items, isComplete: isComplete)
        let prefetchID = rows.dropLast(3).last?.id
        LazyVStack(spacing: spacing) {
            // Rows wait for the width, so none is laid out at zero height and asks for more photos too soon.
            if width > 0 {
                ForEach(rows) { row in
                    rowView(row)
                        .frame(height: CellarMosaic.height(row, width: width))
                        .onAppear {
                            if row.id == prefetchID { onApproachEnd() }
                        }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.horizontal, margin)
        .padding(.top, 4)
        .scrollTargetLayout()
    }

    @ViewBuilder
    private func rowView(_ row: CellarMosaic.Row) -> some View {
        switch row {
        case let .full(item):
            card(item)
        case let .pair(first, second):
            let widths = CellarMosaic.widths(CellarMosaic.size(first), CellarMosaic.size(second),
                                             width: width, spacing: spacing)
            HStack(spacing: spacing) {
                card(first).frame(width: widths.0)
                card(second).frame(width: widths.1)
            }
        case let .last(item):
            card(item)
                .frame(width: CellarMosaic.width(CellarMosaic.size(item), width: width, spacing: spacing))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func card(_ item: CellarItemUIModel) -> some View {
        Button { onOpen(item.id) } label: {
            CellarCover(model: item, photo: photos[item.id], size: CellarMosaic.size(item))
        }
        .buttonStyle(CellarCardPress())
    }
}

/// A card gives a little under the finger.
private struct CellarCardPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
