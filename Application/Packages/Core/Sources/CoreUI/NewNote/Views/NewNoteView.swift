import Core
#if os(iOS)
import DesignSystem
import SwiftUI

/// A new note (CELLAR.md §4): the camera, the reading, a message when it goes wrong, "Fill in by hand", and the wine
/// on paper. The same flow opens from the `+` of the Cellar and of the Home (CELLAR-R14), in a sheet that is
/// dragged down to close: no bar, no `×`.
public struct NewNoteView<ViewModel: NewNoteViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel

    private var model: NewNoteUIModel { viewModel.uiModel }

    public init(viewModel: ViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        screen
            .analyticsScreen("new_note")
            .animation(.easeOut(duration: 0.3), value: model.step)
            .task { await viewModel.start() }
            .interactiveDismissDisabled(model.isWorking)
    }

    @ViewBuilder private var screen: some View {
        switch model.step {
        case .checkingCamera, .front, .back, .reading:
            CameraGate(isAllowed: model.step != .checkingCamera) { camera in
                NewNoteCaptureView(model: model, camera: camera, onCapture: { photo, scan in
                    Task { await viewModel.capture(photo.kept, reading: photo.reading, scan: scan) }
                }, onScanLines: viewModel.scanned, onFrontLines: viewModel.scannedFront,
                   onFrontAttempt: viewModel.frontAttempted, onImageMeasured: viewModel.imageMeasured,
                   onToggleCompanion: viewModel.toggleCompanion, onFillInByHand: viewModel.fillInByHand)
            }
            .transition(.opacity)
        case .cameraDenied:
            NewNoteMessageView(model: model, onFillInByHand: viewModel.fillInByHand)
                .transition(.opacity)
        case .manual:
            NewNoteManualView(model: model, onChange: viewModel.updateManual(_:text:), onPickType: viewModel.pickType,
                              loadOptions: viewModel.manualChipOptions(for:),
                              validate: viewModel.validateManualChip(_:for:), onChoose: viewModel.chooseManual(_:for:),
                              onRemove: viewModel.removeManual(_:from:), onPickOak: viewModel.pickOakAging,
                              onAddAward: viewModel.addAward, onRemoveAward: viewModel.removeAward,
                              onContinue: { Task { await viewModel.continueManual() } })
                .transition(.opacity)
        case .note where model.isScanOnly:
            // The wine is on its way to whoever asked: the camera's ground stays while the sheet closes.
            NotePalette.cameraGround.ignoresSafeArea()
        case .note:
            NewNotePaperView(model: model, onAnswer: viewModel.answer(hasTasted:), onRate: viewModel.rate(_:score:),
                             onNote: viewModel.updateNote, onAddChip: viewModel.addChip,
                             loadChipOptions: viewModel.chipOptions, validateChip: viewModel.validateChip(_:for:),
                             onIntensity: viewModel.setIntensity,
                             onReplacePhoto: viewModel.replacePhoto(_:side:),
                             onSameWine: { isSame in Task { await viewModel.answerSameWine(isSame) } },
                             onProducer: { producer in Task { await viewModel.confirmProducer(producer) } },
                             onName: { name in Task { await viewModel.confirmName(name) } },
                             onSave: { Task { await viewModel.save() } })
                .transition(.opacity)
        }
    }
}

public extension View {
    /// With `wineList`, the Home's scan: the label or the wine list, chosen over the shutter (WINELIST-R01).
    func newNoteSheet(_ note: Binding<NewNoteViewModel?>, wineList: WineListViewModel? = nil) -> some View {
        sheet(item: note) { viewModel in
            Group {
                if let wineList {
                    ScanView(note: viewModel, wineList: wineList)
                } else {
                    NewNoteView(viewModel: viewModel)
                }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
        }
    }
}

#if DEBUG
#Preview("Note") {
    NewNoteView(viewModel: MockNewNoteViewModel(step: .note))
}

#Preview("By hand") {
    NewNoteView(viewModel: MockNewNoteViewModel(step: .manual))
}

#Preview("Camera") {
    NewNoteView(viewModel: MockNewNoteViewModel(step: .front))
}

#Preview("Back label") {
    NewNoteView(viewModel: MockNewNoteViewModel(step: .back))
}
#endif
#endif
