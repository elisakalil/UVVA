import DesignSystem
import SwiftUI

/// Tables (FRI-R15b): the tables kept with "Save for later", newest first, as thumbnails three to a row like the
/// certificates (YOU-R23); each opens again, read only. Settings opens it only when there is at least one.
struct TablesView<ViewModel: TablesViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    var onClose: () -> Void

    /// A sheet of 85% of the screen, with no title or close button: it leaves with a drag down. Its background is
    /// the cream paper of the tables themselves, light so the drag indicator shows dark on it.
    var body: some View {
        gallery
            .foregroundStyle(SavedTableCard.ink)
            .presentationBackground(SavedTableCard.paper)
            .preferredColorScheme(.light)
            .presentationDetents([.fraction(0.85)])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
    }

    private var gallery: some View {
        GeometryReader { geometry in
            let width = geometry.size.width / 3
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(width), spacing: 0), count: 3), spacing: 0) {
                    ForEach(viewModel.uiModel.rows) { row in
                        Button { onClose(); viewModel.open(row.id) } label: {
                            SavedTableThumbnail(model: row.card, width: width)
                                .overlay(Rectangle().strokeBorder(SavedTableCard.ink.opacity(0.2), lineWidth: 0.5))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(row.card.guests), \(row.card.dateText)")
                    }
                }
                // Below the drag indicator.
                .padding(.top, 28)
            }
            .scrollIndicators(.hidden)
        }
    }
}
