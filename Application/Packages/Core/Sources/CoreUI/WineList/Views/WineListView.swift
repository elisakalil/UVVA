import Core
#if os(iOS)
import DesignSystem
import SwiftUI

/// The wine list (WINELIST.md): the camera, "What's on the table?" and "Order this", one after the other in the scan's
/// sheet.
public struct WineListView<ViewModel: WineListViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel

    private var companions: ScanCompanionsUIModel?
    private var onToggleCompanion: (String) -> Void = { _ in }

    private var model: WineListUIModel { viewModel.uiModel }

    public init(viewModel: ViewModel) {
        self.viewModel = viewModel
    }

    /// In the Home's scan: the friends chosen on the label's camera, here too (CELLAR-R16c).
    init(viewModel: ViewModel, companions: ScanCompanionsUIModel, onToggleCompanion: @escaping (String) -> Void) {
        self.viewModel = viewModel
        self.companions = companions
        self.onToggleCompanion = onToggleCompanion
    }

    public var body: some View {
        screen
            .analyticsScreen("wine_list")
            .animation(.easeOut(duration: 0.3), value: model.step)
            .task { await viewModel.start() }
            // Not while a page is read; and the suggestions close only by their "Close" (WINELIST-R07).
            .interactiveDismissDisabled(model.isReading || model.step == .results)
            .presentationDragIndicator(model.step == .results ? .hidden : .visible)
    }

    @ViewBuilder private var screen: some View {
        switch model.step {
        case .cameraDenied:
            WineListDeniedView(model: model).transition(.opacity)
        case .checkingCamera, .capture:
            CameraGate(isAllowed: model.step != .checkingCamera) { camera in
                WineListCaptureView(model: model, camera: camera, companions: companions,
                                    onToggleCompanion: onToggleCompanion,
                                    onCapture: { photo in Task { await viewModel.capture(photo) } })
            }
            .transition(.opacity)
        case .questions:
            WineListQuestionsView(model: model, onDish: viewModel.toggleDish, onType: viewModel.toggleType,
                                  onBudget: viewModel.chooseBudget, onPerson: viewModel.togglePerson,
                                  onOrder: viewModel.showPicks)
                .transition(.move(edge: .trailing).combined(with: .opacity))
        case .results:
            WineListResultsView(model: model, onBack: viewModel.back)
                .transition(.move(edge: .trailing).combined(with: .opacity))
        }
    }
}
#endif
