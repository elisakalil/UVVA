#if os(iOS)
import DesignSystem
import SwiftUI

/// CELLAR-R16c: the friends a scan is for, the same in its two modes: the label and the wine list (WINELIST-R03).
struct ScanCompanionsUIModel {
    var companions: [NewNoteCompanionUIModel]
    var isLoading: Bool
    var resources: NewNoteResourcesUIModel

    init(note: NewNoteUIModel) {
        companions = note.companions
        isLoading = note.isLoadingCompanions
        resources = note.resources
    }

    /// There are friends to choose from, or they are being read.
    var isOffered: Bool { isLoading || !companions.isEmpty }
}

/// The head of the scanner's camera, one for the label and the wine list: the friends, then one line that says what to
/// do now. Only the line's words change with the mode.
struct ScanHeader: View {
    /// Nil while they do not show: the row keeps its room, so nothing moves when they come.
    var companions: ScanCompanionsUIModel?
    var title: String
    var onChoose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                if let companions {
                    ScanCompanionsRow(model: companions, onChoose: onChoose).transition(.opacity)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .padding(.top, 18)
            .animation(.easeOut(duration: 0.3), value: companions == nil)
            // As a film's subtitle: yellow, firm, its thin dark edge.
            Text(title)
                .font(UVVAFont.sans(23, .medium))
                .tracking(-0.2)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .subtitled()
                .id(title)
                .transition(.push(from: .bottom).combined(with: .opacity))
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.3), value: title)
        // VoiceOver says each new line: the person is looking at the bottle or the menu, not the screen.
        .onChange(of: title) { _, line in AccessibilityNotification.Announcement(line).post() }
    }
}

/// "FOR", the user and the friends chosen, and `+`: a tap opens the list (CELLAR-R16c).
private struct ScanCompanionsRow: View {
    var model: ScanCompanionsUIModel
    var onChoose: () -> Void

    private var resources: NewNoteResourcesUIModel { model.resources }

    var body: some View {
        let chosen = model.companions.filter(\.isSelected)
        Button(action: onChoose) {
            HStack(spacing: 10) {
                // CELLAR-R16c: with more than one friend chosen, the faces alone say it.
                if chosen.count <= 1 {
                    Text(resources.companionsLabelText.uppercased())
                        .font(UVVAFont.sans(10, .medium))
                        .tracking(2)
                        .foregroundStyle(NotePalette.subtitle)
                        .transition(.opacity)
                }
                // In butter: "You" a disc with its word cut out, the friends chosen a ring, "+" a dashed ring.
                HStack(spacing: -6) {
                    NewNoteCompanionAvatar(initials: resources.companionsYouText, photo: nil, size: 30, style: .cutOut)
                    ForEach(chosen.prefix(4)) { companion in
                        NewNoteCompanionAvatar(initials: companion.initials, photo: companion.photo, size: 30,
                                               style: .outlined)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .animation(.snappy(duration: 0.25), value: chosen.map(\.id))
                NewNoteAddCompanionRing(isLoading: model.isLoading)
            }
            .frame(minHeight: 44)
            .animation(.snappy(duration: 0.25), value: chosen.count)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!model.isLoading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.isLoading ? resources.companionsLoadingText : spoken(chosen))
        .accessibilityHint(model.isLoading ? "" : resources.companionsChooseText)
        .accessibilityAddTraits(.isButton)
    }

    private func spoken(_ chosen: [NewNoteCompanionUIModel]) -> String {
        "\(resources.companionsLabelText): \(([resources.companionsYouText] + chosen.map(\.name)).joined(separator: ", "))"
    }
}

extension View {
    /// The list of friends over the camera (CELLAR-R16c).
    func companionsSheet(_ isPresented: Binding<Bool>, companions: ScanCompanionsUIModel,
                         onToggle: @escaping (String) -> Void) -> some View {
        sheet(isPresented: isPresented) {
            NewNoteCompanionsSheet(companions: companions.companions, resources: companions.resources,
                                   onToggle: onToggle, onDone: { isPresented.wrappedValue = false })
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
    }
}
#endif
