#if os(iOS)
import Core
import DesignSystem
import SwiftUI

/// "Scan · Menu" (WINELIST-R03): the label's camera, with the menu's words. The same header (`ScanHeader`), the same
/// dots wandering while there is nothing to read, then on the text found, the same loading in the middle. There is no
/// shutter and no photo library: the camera reads from the moment it opens, and takes the page on its own once it holds
/// still with enough text on it. A page read with wines goes straight on to the ones to order; back from there, the
/// camera waits for a different page (the last one's words do not count) and adds its wines to the ones read.
struct WineListCaptureView: View {
    var model: WineListUIModel
    /// Already running (`CameraGate`).
    var camera: LabelCamera
    /// CELLAR-R16c: the friends of the scan, the same ones as on the label; nil outside the Home's scan.
    var companions: ScanCompanionsUIModel?
    var onToggleCompanion: (String) -> Void = { _ in }
    var onCapture: (Data) -> Void

    /// The list of friends is open over the camera: the page waits.
    @State private var isChoosingCompanions = false
    /// CELLAR-R16h: the picture too dark or shaky, with nothing new read for a while.
    @State private var imageAdvice = LabelImageAdvice(at: .now)
    @State private var isTaking = false
    @State private var shots = 0
    /// The area read on screen, and the camera's preview, to read only there.
    @State private var pageFrameRect: CGRect = .zero
    @State private var previewFrame: CGRect = .zero
    /// The page in view is being watched for text; the words found, and when they last changed.
    @State private var isWatching = false
    /// The scan this screen began last, to end only that one.
    @State private var scanNumber = 0
    @State private var words = 0
    @State private var wordsChanged = Date()
    @State private var dots: [CGPoint] = []
    /// The text of the last page taken, so that the same page is not taken again.
    @State private var lastPageLines: [LabelLine] = []
    @State private var seenLines: [LabelLine] = []

    /// The words a page needs, new ones, and how long they must hold still, before it is taken on its own.
    private static let pageWords = 12
    private static let steadyFor = 1.2

    private var resources: WineListResourcesUIModel { model.resources }
    private var isBusy: Bool { isTaking || model.isReading }

    var body: some View {
        ZStack {
            NotePalette.cameraGround.ignoresSafeArea()
            background.ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { previewFrame = $0 }
            if isSearching {
                SearchingDots(color: NotePalette.butter)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            VStack(alignment: .leading, spacing: 0) {
                ScanHeader(companions: showsCompanions ? companions : nil, title: title,
                           onChoose: { isChoosingCompanions = true })
                // The same place as the label's.
                pageWindow
                    .padding(.horizontal, 40)
                    .padding(.top, 22)
                Spacer(minLength: 8)
                // The same foot as the label's (WINELIST-R01).
                foot
                    .frame(maxWidth: .infinity)
                    .frame(height: ScanLayout.footHeight)
                    .padding(.bottom, ScanLayout.footBottom)
            }
            // The very middle of the screen: the loading while a page is read, as the label's.
            Group {
                if isBusy { RefreshDots(color: NotePalette.butter).transition(.opacity) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .animation(.easeOut(duration: 0.4), value: isBusy)
        }
        .animation(.easeOut(duration: 0.5), value: isSearching)
        .modifier(MenuCompanionsSheet(isPresented: $isChoosingCompanions, companions: companions,
                                      onToggle: onToggleCompanion))
        // Every word over the camera in the scanner's one yellow.
        .foregroundStyle(NotePalette.butter)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .medium), trigger: shots)
        .sensoryFeedback(.success, trigger: model.wineCount) { old, new in new > old }
        .onDisappear {
            stopWatching()
        }
        // As the camera opens, and again once a page is read and the camera shows again.
        .task(id: canWatch) {
            guard canWatch else { stopWatching(); return }
            try? await Task.sleep(for: .milliseconds(450))
            guard canWatch, !Task.isCancelled else { return }
            startWatching()
            await watch()
        }
    }

    // MARK: Camera

    private var background: some View {
        Color.clear
            .overlay {
                // Live also while the page is read: nothing freezes (as the label's camera).
                if camera.isAvailable {
                    LabelCameraPreview(camera: camera)
                    // The picture as a film's frame: a little darker, in a warm grey.
                    CameraFilmFilter()
                }
            }
            .clipped()
            .allowsHitTesting(false)
    }

    /// Where the page is read, with nothing drawn: gold dots where text is found.
    private var pageWindow: some View {
        Color.clear
            .overlay { if words > 0 { pageDots } }
            .overlay {
                if !model.isReading, model.wineCount == 0, !camera.isAvailable, !WineListSample.isAvailable {
                    Text(resources.cameraUnavailableText).font(UVVAFont.sans(12)).opacity(0.7)
                }
            }
            .animation(.easeOut(duration: 0.3), value: model.isReading)
            .aspectRatio(310.0 / 430.0, contentMode: .fit)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pageFrameRect = $0 }
            .frame(maxWidth: .infinity)
    }

    private var pageDots: some View {
        GeometryReader { proxy in
            ForEach(Array(dots.enumerated()), id: \.offset) { _, point in
                Circle()
                    .fill(NotePalette.readDot)
                    .frame(width: 5, height: 5)
                    .position(x: point.x * proxy.size.width, y: point.y * proxy.size.height)
            }
        }
        .animation(.easeOut(duration: 0.25), value: dots)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: What it says

    /// What to do now, in the header, as on the label: where to point, that it is reading, what the picture needs, or what
    /// went wrong with the last page.
    private var title: String {
        if isChoosingCompanions, let companions { return companions.resources.companionsWaitingText }
        if isBusy { return resources.readingTitleText }
        if let advice = adviceText { return advice }
        if words > 0 { return resources.pageReadingText }
        return model.pageMessage ?? resources.pagePointText
    }

    /// CELLAR-R16h, on a page.
    private var adviceText: String? {
        switch imageAdvice.kind {
        case .dark: companions?.resources.tooDarkText
        case .shaky: companions?.resources.shakyText
        case nil: nil
        }
    }

    /// Nothing to read yet: the dots wander while the line says where to point, as on the label.
    private var isSearching: Bool { !isChoosingCompanions && title == resources.pagePointText }

    private var showsCompanions: Bool { companions?.isOffered == true && !isBusy }

    // MARK: Foot

    private var foot: some View {
        HStack {
            Spacer()
            pages
        }
        .padding(.horizontal, 40)
    }

    /// The pages read so far, as stacked sheets.
    private var pages: some View {
        ZStack {
            ForEach(0..<min(model.pagesRead, 3), id: \.self) { index in
                RoundedRectangle(cornerRadius: 3)
                    .fill(NotePalette.paper)
                    .frame(width: 30, height: 40)
                    .rotationEffect(.degrees(Double(index) * 5 - 4))
                    .offset(x: CGFloat(index) * 2, y: CGFloat(-index) * 2)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
            }
            if model.pagesRead > 0 {
                Text("\(model.pagesRead)")
                    .font(UVVAFont.sans(12, .medium))
                    .foregroundStyle(NotePalette.ink)
                    .offset(x: 4, y: -4)
            }
        }
        .frame(width: 48, height: 54)
        .animation(.spring(duration: 0.4, bounce: 0.3), value: model.pagesRead)
        .accessibilityHidden(model.pagesRead == 0)
    }

    // MARK: Reading on its own

    /// The camera shows, for a page: nothing is being read or taken.
    private var canWatch: Bool {
        model.step == .capture && !model.isReading && !isTaking && !isChoosingCompanions
            && (camera.isAvailable || WineListSample.isAvailable)
    }

    /// Reads the page in view, frame after frame; after a page, its words are left out, so only a new one counts.
    private func startWatching() {
        isWatching = true
        words = 0
        wordsChanged = .now
        dots = []
        seenLines = []
        imageAdvice = LabelImageAdvice(at: .now)
        if camera.isAvailable {
            camera.scanner.ignore(front: lastPageLines)
            scanNumber = camera.scanner.begin(side: lastPageLines.isEmpty ? .front : .back, label: pageFrameRect,
                                               preview: previewFrame) { progress in
                // An accurate read brings lines only, no frame's dots.
                if !progress.isFine { dots = progress.points }
                if let quality = progress.quality {
                    imageAdvice.update(quality, words: progress.words, canBeShaky: !progress.points.isEmpty, at: .now)
                }
                if progress.words != words {
                    words = progress.words
                    wordsChanged = .now
                }
                if let text = progress.text { seenLines = text }
            }
        }
    }

    private func stopWatching() {
        guard isWatching else { return }
        isWatching = false
        dots = []
        words = 0
        imageAdvice = LabelImageAdvice(at: .now)
        if camera.isAvailable { _ = camera.scanner.finish(scanNumber) }
    }

    /// Takes the page once enough new text holds still; in the simulator, the drawn page after a moment.
    private func watch() async {
        let start = Date.now
        while isWatching, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            guard isWatching, canWatch else { return }
            let isReady = if camera.isAvailable {
                words >= Self.pageWords && Date.now.timeIntervalSince(wordsChanged) >= Self.steadyFor
            } else {
                Date.now.timeIntervalSince(start) >= 2
            }
            if isReady {
                take()
                return
            }
        }
    }

    /// The page, as a sharp photo for the small print.
    private func take() {
        lastPageLines = seenLines
        stopWatching()
        isTaking = true
        shots += 1
        Task {
            await finish(camera.isAvailable ? await camera.takePhoto() : WineListSample.photo(page: model.pagesRead))
        }
    }

    /// The photo upright and at full size, the way Vision reads small print best, off the main thread.
    private func finish(_ data: Data?) async {
        let photo: LabelPhoto? = if let data { await Task.detached { LabelCamera.prepare(data) }.value } else { nil }
        isTaking = false
        if let photo { onCapture(photo.reading) }
    }
}

private struct MenuCompanionsSheet: ViewModifier {
    @Binding var isPresented: Bool
    var companions: ScanCompanionsUIModel?
    var onToggle: (String) -> Void

    func body(content: Content) -> some View {
        if let companions {
            content.companionsSheet($isPresented, companions: companions, onToggle: onToggle)
        } else {
            content
        }
    }
}
#endif
