#if os(iOS)
import DesignSystem
import SwiftUI

/// CELLAR-R16c: "Who’s the wine for?", over the camera: every friend, the chosen first, each with a tick to choose
/// them or take them out, and "Done". Ink on parchment, the title in Red Grapes, as the app's other sheets. The camera
/// keeps recording underneath.
struct NewNoteCompanionsSheet: View {
    var companions: [NewNoteCompanionUIModel]
    var resources: NewNoteResourcesUIModel
    var onToggle: (String) -> Void
    var onDone: () -> Void

    private let ink = UVVAColor.mossDeep

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(resources.companionsTitleText)
                    .font(UVVAFont.redGrapes(28))
                    .accessibilityAddTraits(.isHeader)
                Text(resources.companionsChosen(companions.filter(\.isSelected).count))
                    .font(UVVAFont.sans(12))
                    .foregroundStyle(ink.opacity(0.62))
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 26)
            .padding(.top, 34)
            .padding(.bottom, 10)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(companions) { companion in
                        row(companion)
                    }
                }
                .padding(.horizontal, 26)
            }
            WineSheetButton(title: resources.companionsDoneText, style: .filled, action: onDone)
                .padding(.horizontal, 26)
                .padding(.top, 10)
                .padding(.bottom, 14)
        }
        .foregroundStyle(ink)
        .preferredColorScheme(.light)
        .presentationBackground(UVVAColor.parchment)
        .sensoryFeedback(.selection, trigger: companions.filter(\.isSelected).map(\.id))
    }

    private func row(_ companion: NewNoteCompanionUIModel) -> some View {
        Button { onToggle(companion.id) } label: {
            HStack(spacing: 14) {
                NewNoteCompanionAvatar(initials: companion.initials, photo: companion.photo, size: 38, style: .onPaper)
                Text(companion.name)
                    .font(UVVAFont.sans(15, companion.isSelected ? .regular : .light))
                    .lineLimit(1)
                Spacer()
                Image(systemName: companion.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(companion.isSelected ? ink : ink.opacity(0.3))
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.12)).frame(height: 0.5) }
        .accessibilityAddTraits(companion.isSelected ? .isSelected : [])
    }
}

/// Over the camera, the `+` that opens the friends (CELLAR-R16c). While they are read, an arc turns on its faint ring,
/// the same size; once they come it gives way to the dashed ring and the `+`, and nothing moves.
struct NewNoteAddCompanionRing: View {
    var isLoading: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if isLoading {
                Circle()
                    .strokeBorder(NotePalette.readDot.opacity(0.25), lineWidth: 1)
                    .transition(.opacity)
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.1) / 1.1
                    Circle()
                        .inset(by: 0.75)
                        .trim(from: 0, to: 0.28)
                        .stroke(NotePalette.readDot, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .rotationEffect(.degrees(reduceMotion ? -90 : turn * 360))
                }
                .transition(.opacity)
            } else {
                Circle()
                    .strokeBorder(NotePalette.readDot.opacity(0.75), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .transition(.opacity)
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NotePalette.readDot)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .frame(width: 30, height: 30)
        .animation(.easeOut(duration: 0.35), value: isLoading)
    }
}

/// A friend's photo in a circle, or their initials without one.
struct NewNoteCompanionAvatar: View {
    enum Style {
        /// Over the camera, "You": a butter disc with no edge, its word cut out, the camera showing through it.
        case cutOut
        /// Over the camera, a friend chosen: a butter disc, the initials in the dark of the camera.
        case filled
        /// Over the camera, a friend chosen: a butter ring, the initials in butter.
        case outlined
        /// In the parchment sheet: moss, the initials in cream.
        case onPaper
    }

    var initials: String
    var photo: Data?
    var size: CGFloat
    var style: Style = .outlined

    var body: some View {
        if style == .cutOut, photo == nil {
            cutOut
        } else {
            drawn
        }
    }

    /// The disc, the word punched out of it.
    private var cutOut: some View {
        Circle()
            .fill(NotePalette.readDot)
            .overlay {
                Text(initials)
                    .font(UVVAFont.sans(size * 0.3, .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 3)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private var drawn: some View {
        Group {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(initials)
                    .font(UVVAFont.sans(size * 0.36, .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 3)
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(fill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay { ring }
        .accessibilityHidden(true)
    }

    private var ink: Color {
        switch style {
        case .filled, .cutOut: NotePalette.cameraGround
        case .outlined: NotePalette.readDot
        case .onPaper: UVVAColor.creamFill
        }
    }

    private var fill: Color {
        switch style {
        case .filled, .cutOut: NotePalette.readDot
        // The camera seen through, darkened a little so the initials read.
        case .outlined: NotePalette.cameraGround.opacity(0.45)
        case .onPaper: UVVAColor.moss
        }
    }

    @ViewBuilder private var ring: some View {
        switch style {
        // No dark edge: the ring is the butter itself.
        case .filled, .outlined: Circle().strokeBorder(NotePalette.readDot, lineWidth: 1.25)
        case .onPaper, .cutOut: EmptyView()
        }
    }
}
#endif
