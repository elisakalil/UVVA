import DesignSystem
import SwiftUI

/// Tables (FRI-R15b): the tables kept with "Save for later", newest first, as thumbnails three to a row like the
/// certificates (YOU-R23); each opens again, read only. Settings opens it only when there is at least one.
struct TablesView<ViewModel: TablesViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    var onClose: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topLeading) {
            CertificateBackground().ignoresSafeArea()
            gallery
            HStack(spacing: 8) {
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .light))
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel(Text("Close", bundle: .module))
                Text(viewModel.uiModel.tablesText)
                    .font(UVVAFont.sans(12))
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(.leading, 14)
            .padding(.top, 12)
        }
        .foregroundStyle(UVVAColor.creamFill)
    }

    private var gallery: some View {
        GeometryReader { geometry in
            let width = geometry.size.width / 3
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(width), spacing: 0), count: 3), spacing: 0) {
                    ForEach(viewModel.uiModel.rows) { row in
                        Button { onClose(); viewModel.open(row.id) } label: {
                            SavedTableThumbnail(model: row.card, width: width)
                                .overlay(Rectangle().strokeBorder(UVVAColor.creamFill.opacity(0.65), lineWidth: 0.5))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(row.card.guests), \(row.card.dateText)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}
