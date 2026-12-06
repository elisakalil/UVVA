import DesignSystem
import SwiftUI

/// Certificates (YOU-R23 to R25): the ones earned, newest first, each opening its share. Settings opens it only when
/// there is at least one (YOU-R24).
struct CertificatesView<ViewModel: CertificatesViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    var onClose: () -> Void

    /// A sheet of 85% of the screen, with no title or close button: it leaves with a drag down.
    var body: some View {
        gallery
            .foregroundStyle(UVVAColor.creamFill)
            .presentationBackground { CertificateBackground() }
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
                            Group {
                                if let certificate = row.certificate {
                                    CertificateCard(model: certificate, format: .story, cornerRadius: 0)
                                        .scaleEffect(width / ShareFormat.story.cardSize.width, anchor: .topLeading)
                                        .frame(width: width, height: width * 16 / 9, alignment: .topLeading)
                                } else {
                                    Text(row.title)
                                        .font(UVVAFont.redGrapes(16))
                                        .padding(12)
                                        .frame(width: width, height: width * 16 / 9)
                                        .background(CertificateBackground())
                                }
                            }
                            .clipped()
                            .overlay(Rectangle().strokeBorder(UVVAColor.creamFill.opacity(0.65), lineWidth: 0.5))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(row.title), \(row.detail)")
                    }
                }
                // Below the drag indicator.
                .padding(.top, 28)
            }
            .scrollIndicators(.hidden)
        }
    }
}
