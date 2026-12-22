#if os(iOS)
import DesignSystem
import SwiftUI

/// The scan of the Home's `+` (WINELIST-R01): a bottle's label or a restaurant's wine list, chosen at the foot of the
/// camera, as its own modes. Either starts reading as it is chosen, with no button (CELLAR-R16b, WINELIST-R03).
/// The label goes on to the new note and the Cellar; the list to the wines to order tonight. The modes show only while they can be changed: hidden once the bottle's front is taken, while a
/// photo is being read, and past the camera.
public struct ScanView: View {
    @ObservedObject var note: NewNoteViewModel
    @ObservedObject var wineList: WineListViewModel
    @State private var mode = Mode.label

    enum Mode: String, CaseIterable { case label, list }

    /// A sideways swipe this long over the camera changes the mode.
    private static let swipe: CGFloat = 60

    public init(note: NewNoteViewModel, wineList: WineListViewModel) {
        self.note = note
        self.wineList = wineList
    }

    private var resources: WineListResourcesUIModel { wineList.uiModel.resources }

    public var body: some View {
        ZStack {
            NotePalette.cameraGround.ignoresSafeArea()
            switch mode {
            case .label:
                NewNoteView(viewModel: note).transition(.opacity)
            case .list:
                WineListView(viewModel: wineList, companions: ScanCompanionsUIModel(note: note.uiModel),
                             onToggleCompanion: note.toggleCompanion)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: mode)
        // One choice of friends for the two modes: the camera's row and the menu's "Who's drinking" (WINELIST-R06).
        .onChange(of: note.companionIDs) { _, ids in wineList.choosePeople(Set(ids)) }
        .onChange(of: wineList.peopleIDs) { _, ids in note.chooseCompanions(ids) }
        // Chosen on the menu before the camera's row had its friends.
        .onChange(of: note.uiModel.isLoadingCompanions) { _, loading in
            if !loading { note.chooseCompanions(wineList.peopleIDs) }
        }
        .overlay(alignment: .bottom) {
            ScanModeBar(
                options: [.init(id: Mode.label.rawValue, text: resources.labelModeText),
                          .init(id: Mode.list.rawValue, text: resources.listModeText)],
                selection: mode.rawValue,
                accessibilityTitle: resources.scanModeText,
                onSelect: { choose(Mode(rawValue: $0) ?? .label) })
                .padding(.bottom, ScanLayout.modesBottom)
                .opacity(canSwitch ? 1 : 0)
                .allowsHitTesting(canSwitch)
                .accessibilityHidden(!canSwitch)
                .animation(.easeOut(duration: 0.2), value: canSwitch)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 30).onEnded { drag in
                let move = drag.translation
                guard canSwitch, abs(move.width) > Self.swipe, abs(move.width) > abs(move.height) * 1.5 else { return }
                choose(move.width < 0 ? .list : .label)
            }
        )
    }

    private func choose(_ next: Mode) {
        guard next != mode, canSwitch else { return }
        withAnimation(.spring(duration: 0.35, bounce: 0.15)) { mode = next }
    }

    /// While the camera shows and nothing is under way: on the label, before the front is taken; on the list, while
    /// no page is being read. Not on a message (the camera off, a label not read): its own buttons are where the
    /// modes go, and "Try again" brings the camera, and the modes, back.
    private var canSwitch: Bool {
        switch mode {
        case .label: [.checkingCamera, .front].contains(note.uiModel.step)
        case .list: [.checkingCamera, .capture].contains(wineList.uiModel.step) && !wineList.uiModel.isReading
        }
    }
}
#endif
