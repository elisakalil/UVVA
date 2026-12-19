import Core
#if os(iOS)
import DesignSystem
import SwiftUI

/// The wine list (WINELIST.md): the camera, "What's on the table?" and "Order this", one after the other in the scan's
/// sheet.
public struct WineListView<ViewModel: WineListViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel

    private var model: WineListUIModel { viewModel.uiModel }

    public init(viewModel: ViewModel) {
        self.viewModel = viewModel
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
        case .checkingCamera:
            NotePalette.cameraGround.ignoresSafeArea()
        case .cameraDenied:
            WineListDeniedView(model: model).transition(.opacity)
        case .capture:
            WineListCaptureView(model: model, onCapture: { photo in Task { await viewModel.capture(photo) } })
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
