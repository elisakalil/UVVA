import Core
import CoreUI
import DesignSystem
import SwiftUI

public struct HomeView<ViewModel: HomeViewModelProtocol>: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var viewModel: ViewModel
    var tour: GuidedTourViewModel?
    @Binding private var newNote: NewNoteViewModel?
    /// WINELIST-R01: the `+` reads a label or a restaurant's wine list.
    private var wineList: WineListViewModel?

    @State private var inviting = false
    @State private var wineSheet: WineSheetModel?
    /// "Add to cellar" on the wine sheet: the note opens over the tabs once the sheet is gone (HOME-R24).
    @State private var cellarNote: Wine?
    /// "Where your glass has been" full screen, opened from its card (HOME-R06a).
    @State private var showsGlassMap = false
    /// The wine picked from a place of the full-screen map: its note opens once the map has gone.
    @State private var pickedWine: String?

    public init(viewModel: ViewModel, tour: GuidedTourViewModel? = nil,
                newNote: Binding<NewNoteViewModel?> = .constant(nil), wineList: WineListViewModel? = nil) {
        self.viewModel = viewModel
        self.tour = tour
        self._newNote = newNote
        self.wineList = wineList
    }

    public var body: some View {
        Group {
            if let model = viewModel.uiModel.content {
                if let tour {
                    HomeTourObserver(tour: tour) { target in content(model, target: target) }
                } else {
                    content(model, target: nil)
                }
            } else {
                ZStack {
                    PageBackground()
                    GrapeLoop().frame(width: 60, height: 84)
                }
            }
        }
        .task { await viewModel.loadIfNeeded() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await viewModel.loadIfNeeded() } }
        }
        .sheet(isPresented: $inviting) {
            if let model = viewModel.uiModel.content {
                InvitePalateView(name: model.firstName, map: model.palateMap) { inviting = false }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(item: $wineSheet, onDismiss: openCellarNote) { sheet in
            if let model = viewModel.uiModel.content {
                WineSheet(resources: viewModel.uiModel.resources, sheet: sheet, palateMap: model.palateMap,
                          cellarWineKeys: viewModel.uiModel.cellarWineKeys,
                          tasteHistory: viewModel.uiModel.tasteHistory,
                          onAddToCellar: { wine in
                              cellarNote = wine
                              wineSheet = nil
                          })
                // The Cellar as it is now, for the grape and region lines.
                .task { await viewModel.loadTasteHistory() }
            }
        }
        .fullScreenCover(isPresented: $showsGlassMap, onDismiss: openPickedWine) {
            if let card = glassMapCard {
                GlassMapScreen(title: viewModel.uiModel.resources.glassMapCardTitle, model: card.map,
                               onPickWine: { wine in
                                   pickedWine = wine
                                   showsGlassMap = false
                               },
                               onClose: { showsGlassMap = false })
            }
        }
        .newNoteSheet($newNote, wineList: wineList)
        .overlay(alignment: .top) { NoticeToast(text: wineSheet == nil ? viewModel.uiModel.notice : nil) }
    }

    private func openCellarNote() {
        guard let wine = cellarNote else { return }
        cellarNote = nil
        viewModel.openCellarNote(for: wine)
    }

    private var glassMapCard: GlassMapCardModel? {
        viewModel.uiModel.content?.cards.lazy.compactMap { card -> GlassMapCardModel? in
            if case let .glassMap(model) = card { return model }
            return nil
        }.first
    }

    private func openPickedWine() {
        guard let id = pickedWine else { return }
        pickedWine = nil
        viewModel.openTastedWine(id)
    }

    private func content(_ model: HomeContentUIModel, target: String?) -> some View {
        HomeContent(
            model: model,
            resources: viewModel.uiModel.resources,
            tourTarget: target,
            cellarWineKeys: viewModel.uiModel.cellarWineKeys,
            isRefreshingMatches: viewModel.uiModel.isRefreshingMatches,
            isReloading: viewModel.uiModel.isReloading,
            onInvite: { inviting = true },
            onOpenLesson: viewModel.openLesson,
            onOpenCourse: viewModel.openCourse,
            onOpenLearn: viewModel.openLearn,
            onOpenWine: { wineSheet = $0 },
            onOpenGlassMap: { showsGlassMap = true },
            onScan: viewModel.scan,
            onOpenFriends: viewModel.openFriends,
            onOpenFriendMatch: viewModel.openFriendMatch,
            onOpenMapHistory: viewModel.openMapHistory)
    }

}

private struct HomeTourObserver<Tour: GuidedTourViewModelProtocol, Content: View>: View {
    @ObservedObject var tour: Tour
    @ViewBuilder var content: (String?) -> Content
    var body: some View { content(tour.uiModel.current?.target) }
}

#if DEBUG
#Preview {
    HomeView(viewModel: MockHomeViewModel())
}
#endif
