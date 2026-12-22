#if os(iOS)
import Core
import DesignSystem
import SwiftUI

/// The front, the back label and the reading in one recording (CELLAR-R16b): no steps, no button, and a line at the
/// top that tells the person what to do as it goes, with the camera filling the screen and no frame drawn.
///
/// - The recording starts as the camera opens, and goes on until the label has been read. Only a live bottle is read:
///   there is no photo library here (the note's cover keeps one, CELLAR-R24).
/// - Front (CELLAR-R16f): while it records, butter-yellow dots show where the camera finds text. Once it gives the name
///   and a field that proves a wine, all it says is pointed at on the label; then the phone taps (`isFrontFound`) and
///   the dots, the lines and the texts go: only "Now the back" stays, in the middle, until the bottle has turned. A
///   front without them never moves on: after 12 s, "Fill in by hand" is offered.
/// - Back label: the same recording reads it once the bottle turns, the dots, the lines and the texts back. It finishes on its own
///   once the camera reads no new word (`LabelScanSettling`): half a second later when the label has already said
///   what the reading needs (`isScanCovered`); otherwise the line says it is almost there, and a moment later it
///   finishes. One that never settles finishes after 8 seconds. It cannot be ended by hand: the app decides.
/// - The end is smooth: no shutter, no flash, no frozen photo, no sweeping line. Each side's photo is the best frame of
///   the recording; the camera stays live while the three steps of the reading pass, the gold dots fading out.
struct NewNoteCaptureView: View {
    var model: NewNoteUIModel
    /// Already running (`CameraGate`).
    var camera: LabelCamera
    var onCapture: (LabelPhoto, LabelScan?) -> Void
    /// The back label's lines the scan is sure of, as they grow; empty when a new scan starts.
    var onScanLines: ([LabelLine]) -> Void = { _ in }
    /// The front label's lines the recording is sure of, as they grow; empty when it starts (CELLAR-R16b).
    var onFrontLines: ([LabelLine]) -> Void = { _ in }
    /// CELLAR-R17: an accurate read of the front went by, new lines or not: one attempt at filling it.
    var onFrontAttempt: () -> Void = {}
    /// CELLAR-R16h: what was measured of a side's picture, for the note's debug table.
    var onImageMeasured: (String) -> Void = { _ in }
    /// CELLAR-R16c: a friend chosen for the wine, or taken out.
    var onToggleCompanion: (String) -> Void = { _ in }
    /// "Fill in by hand", when the front cannot be read.
    var onFillInByHand: () -> Void = {}

    /// Text seen this recently counts as in view: the dots come and go from frame to frame.
    private static let textHeld = 1.0
    /// CELLAR-R16f: the front has not given a name and what proves a wine for this long: "Fill in by hand" in the middle
    /// of the screen, while the camera keeps reading; the scan never moves on without them.
    private static let noWineAfter = 12.0

    @State private var isTaking = false
    /// CELLAR-R16b: one recording, from the camera opening to the end of the back label.
    @State private var isRecording = false
    /// The scan this screen began last, to end only that one.
    @State private var scanNumber = 0
    /// The front is being read for its name.
    @State private var isReadingFront = false
    /// When the side being read began, and how long ago that is (for the line at the top).
    @State private var sideStart = Date()
    @State private var elapsed = 0.0
    /// The front's lines the recording is sure of so far, and the lines themselves: the back label leaves their
    /// words out from its first frame, before the front photo is read.
    @State private var frontLineCount = 0
    @State private var frontVideoLines: [LabelLine] = []
    /// When text was last seen on this side.
    @State private var textSeen: Date?
    /// CELLAR-R16f: "Fill in by hand" is due; until the front gives what it must.
    @State private var saysNoLabel = false
    /// Where the camera finds text in the frame, 0 to 1 from its top left.
    @State private var dots: [CGPoint] = []
    /// CELLAR-R16b: where each value read was last seen on the label, for its callout.
    @State private var calloutSpots: [String: CalloutSpot] = [:]
    /// The values to place, as the model has them now: the scanner's reports keep the view as it was when the side
    /// began, and only `@State` is read live from them.
    @State private var calloutValues = CalloutValues()
    /// A callout whose text has been out of view this long fades.
    private static let calloutHeld = 2.0
    /// CELLAR-R16h: the picture too dark or shaky, with nothing new read for a while.
    @State private var imageAdvice = LabelImageAdvice(at: .now)
    /// CELLAR-R16f: the front is read and the bottle has not turned yet: only "Now the back" shows.
    @State private var justFound = false
    /// CELLAR-R16c: the list of friends is open over the camera, which keeps recording.
    @State private var isChoosingCompanions = false
    /// The back label is being recorded: started once the front is in, ended on its own or by "Done".
    @State private var isScanning = false
    @State private var scanStart = Date()
    /// The back label's lines the scan is sure of so far.
    @State private var scannedLines = 0
    /// When the scan stops on its own, from what each frame brought.
    @State private var settling = LabelScanSettling(at: .now)
    /// No new word for a while: the scan is offered as done.
    @State private var isSettled = false
    @State private var labelFrame: CGRect = .zero
    /// The camera's preview on screen, to read only what shows inside the label frame.
    @State private var previewFrame: CGRect = .zero
    #if DEBUG
    /// Without a camera (the simulator), a recording that counts lines on its own, to see it.
    @State private var sampleScan: Task<Void, Never>?
    #endif

    private var resources: NewNoteResourcesUIModel { model.resources }
    private var isReading: Bool { model.step == .reading }

    var body: some View {
        ZStack {
            NotePalette.cameraGround.ignoresSafeArea()
            background.ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { previewFrame = $0 }
            // CELLAR-R16b: "Looking for a wine": dots wandering over the whole screen.
            if isSearching {
                SearchingDots(color: NotePalette.butter)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            // CELLAR-R16b: a line from each value read out to the side, its value at the end.
            if isRecording, !isReading, !isChoosingCompanions, !isTurning {
                ScanCalloutLayer(callouts: visibleCallouts, labelFrame: labelFrame)
                    .animation(.easeOut(duration: 0.3), value: visibleCallouts.map(\.id))
                    .transition(.opacity)
            }
            VStack(alignment: .leading, spacing: 0) {
                ScanHeader(companions: showsCompanions ? companions : nil, title: title,
                           onChoose: { isChoosingCompanions = true })
                labelWindow
                    .padding(.horizontal, 40)
                    .padding(.top, 22)
                status
                    .padding(.horizontal, 30)
                    .padding(.top, 14)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
                Spacer(minLength: 8)
                // The Home's scan draws its modes over this foot (WINELIST-R01).
                foot
                    .frame(maxWidth: .infinity)
                    .frame(height: ScanLayout.footHeight)
                    .padding(.bottom, ScanLayout.footBottom)
            }
            .animation(.easeOut(duration: 0.3), value: title)
            // The very middle of the screen: the loading while the wine is put together, and "Fill in by hand" once
            // no wine has been found for a while (CELLAR-R16b, R16e).
            Group {
                if isReading, !model.isReadingDone {
                    RefreshDots(color: NotePalette.butter)
                        .transition(.opacity)
                } else if offersManual {
                    footButton(resources.fillInByHandText, action: fillInByHand)
                        .transition(.opacity)
                } else if showsTurnCue {
                    // CELLAR-R16b: as the bottle is to be turned, "Now the back" in the middle of the screen.
                    turnCue.transition(.opacity.combined(with: .offset(y: 4)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .animation(.easeOut(duration: 0.4), value: isReading && !model.isReadingDone)
            .animation(.easeOut(duration: 0.25), value: offersManual)
            .animation(.easeOut(duration: 0.3), value: showsTurnCue)
        }
        .animation(.easeOut(duration: 0.5), value: isSearching)
        // Every word over the camera in the scanner's one yellow.
        .foregroundStyle(NotePalette.butter)
        .preferredColorScheme(.dark)
        .sensoryFeedback(trigger: isRecording) { _, recording in recording ? .start : .stop }
        .sensoryFeedback(.success, trigger: justFound) { _, found in found }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: model.liveChips.count)
        .sensoryFeedback(.success, trigger: isSettled) { _, settled in settled }
        .sensoryFeedback(.success, trigger: model.isReadingDone) { _, done in done }
        // CELLAR-R16b: no button to start; the front is read as soon as the camera is up and the frame is placed.
        .task {
            // As soon as the frame is placed on screen, so the reading knows where to look: no fixed wait.
            for _ in 0..<30 where labelFrame == .zero || previewFrame == .zero {
                try? await Task.sleep(for: .milliseconds(16))
            }
            if model.step == .front, !isRecording { beginFront() }
        }
        // The front found: turned to at once, not at the recording loop's next look.
        .onChange(of: model.isFrontFound) { _, found in
            if found, model.step == .front, isReadingFront, !isTaking, !isChoosingCompanions { takeFront() }
        }
        .onDisappear {
            endFront()
            _ = endScan()
            isRecording = false
        }
        .onChange(of: model.step) { old, new in stepChanged(from: old, to: new) }
        // The loop reads `model` as it was when the task began: a view is a value, and only `@State` is read live.
        // It starts again with each change it decides on, or it would wait forever on a front long found.
        .task(id: RecordingWatch(isRecording: isRecording, step: model.step, isFrontFound: model.isFrontFound,
                                 isFrontNamed: isFrontNamed, isScanCovered: model.isScanCovered)) {
            await watchRecording()
        }
        // The wait ends: what was being timed starts again, so nothing ends the moment the list closes.
        .onChange(of: isChoosingCompanions) { _, choosing in if !choosing { companionsChosen() } }
        .companionsSheet($isChoosingCompanions, companions: companions, onToggle: onToggleCompanion)
        .onChange(of: CalloutValues(values: model.liveChips, sources: model.liveSources), initial: true) { _, values in
            calloutValues = values
        }
        .onChange(of: model.frontLines) { _, lines in
            if camera.isAvailable { camera.scanner.ignore(front: frontVideoLines + lines) }
        }
    }

    /// CELLAR-R16b: what to do now. Before the camera is up, where to point; on the front, that it is reading, or to come
    /// closer when nothing is read; once the name is found, to turn the bottle; then to keep turning, and to tap
    /// once the back label has passed.
    private var title: String {
        // CELLAR-R16c: the list of friends is open: the reading waits for it.
        if isChoosingCompanions, isRecording { return resources.companionsWaitingText }
        guard isRecording else { return model.captureTitle }
        switch model.step {
        case .front:
            // 4. The front read: turn the bottle.
            if justFound || model.isFrontFound { return resources.turnBottleText }
            // 3. A wine's label in view: reading it.
            if isFrontNamed { return resources.frontReadingText }
            if isTextInView, model.isFrontWineLike { return adviceText ?? resources.frontReadingText }
            // CELLAR-R21: the last reading found no wine; 2. no wine for a while; 1. looking for one.
            if model.isNotIdentified { return resources.notIdentifiedText }
            return adviceText ?? (offersManual ? resources.frontNoLabelText : resources.frontTitleText)
        case .back:
            // 5. The back label, read as the bottle turns, under the same line.
            return adviceText ?? resources.turnBottleText
        default:
            return model.captureTitle
        }
    }

    /// CELLAR-R16h: what the picture needs, when it is what holds the reading back.
    private var adviceText: String? {
        switch imageAdvice.kind {
        case .dark: resources.tooDarkText
        case .shaky: resources.shakyText
        case nil: nil
        }
    }

    /// CELLAR-R16b, step 1: whenever the line says "Looking for a wine", from the camera opening: tied to the line
    /// itself, so the two never disagree.
    private var isSearching: Bool {
        (model.step == .front || model.step == .checkingCamera) && !isChoosingCompanions
            && title == resources.frontTitleText
    }

    /// CELLAR-R16f: the front gave the name and what proves a wine: its texts show.
    private var isFrontNamed: Bool { model.step == .front && !model.liveChips.isEmpty }

    /// CELLAR-R16f: from the front read to the bottle turned: no dots, no lines, no texts.
    private var isTurning: Bool { justFound || (model.step == .front && model.isFrontFound) }

    /// A wine in view on the front, and the back label once the bottle has turned.
    private var showsTextDots: Bool {
        if isTurning { return false }
        return switch model.step {
        case .front: model.isFrontWineLike
        case .back: true
        default: false
        }
    }

    /// The front read and the back label still to come: until the bottle has turned.
    private var showsTurnCue: Bool {
        isRecording && isTurning && !isReading && !isChoosingCompanions
            && (model.step == .front || model.step == .back)
    }

    /// "Now the back": the words alone, as small as a value read off the label, in the middle of the screen.
    private var turnCue: some View {
        Text(resources.turnCueText)
            .font(UVVAFont.sans(13, .medium))
            .lineLimit(1)
            .subtitled()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: The frame

    private var labelWindow: some View {
        // No drawn frame: the area stays only to place what is read, the dots and the sweep, and to read only there.
        Color.clear
            // CELLAR-R16b: the dots where text is read only once a wine is in view: while looking, the three
            // wandering dots alone.
            .overlay { if !isChoosingCompanions, showsTextDots { foundDots } }
            .animation(.easeOut(duration: 0.3), value: isScanning)
            .animation(.easeOut(duration: 0.3), value: isRecording)
            .aspectRatio(310.0 / 430.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { labelFrame = $0 }
    }

    // MARK: For whom (CELLAR-R16c)

    private var showsCompanions: Bool { companions.isOffered && !isReading }

    private var companions: ScanCompanionsUIModel { ScanCompanionsUIModel(note: model) }

    /// CELLAR-R16b: a gold dot where each line of the last frame was found, so the person sees the camera read.
    private var foundDots: some View {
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

    /// CELLAR-R16b: under the frame, what has been read of the wine, a chip each, as it is found.
    /// What has been read, for VoiceOver: on screen, the callouts say it (CELLAR-R16b).
    @ViewBuilder private var status: some View {
        if !model.liveChips.isEmpty {
            Color.clear
                .frame(height: 1)
                .accessibilityElement()
                .accessibilityLabel(model.liveChips.joined(separator: ", "))
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    /// The values read whose text was seen a moment ago, in the order the label says them.
    private var visibleCallouts: [ScanCallout] {
        let now = Date.now
        return model.liveChips.compactMap { value in
            guard let spot = calloutSpots[value], now.timeIntervalSince(spot.seen) < Self.calloutHeld else { return nil }
            return ScanCallout(id: value, point: spot.point)
        }
    }

    /// A frame's lines: each value read takes the place of the line that holds it, eased toward it. An accurate read
    /// (`isFine`) comes a moment late: it only places what the fast ones do not find.
    private func locateCallouts(_ located: [LocatedText], isFine: Bool) {
        guard !located.isEmpty, !isTurning else { return }
        var spots = calloutSpots.filter { calloutValues.values.contains($0.key) }
        for value in calloutValues.values {
            if isFine, let spot = spots[value], Date.now.timeIntervalSince(spot.seen) < Self.textHeld { continue }
            guard let point = ScanCalloutMatch.locate(value, in: located)
                ?? calloutValues.sources[value].flatMap({ ScanCalloutMatch.locate($0, in: located) }) else { continue }
            let eased = spots[value].map { old in
                CGPoint(x: old.point.x + (point.x - old.point.x) * 0.5, y: old.point.y + (point.y - old.point.y) * 0.5)
            } ?? point
            spots[value] = CalloutSpot(point: eased, seen: .now)
        }
        if spots != calloutSpots { calloutSpots = spots }
    }

    // MARK: Camera

    /// The live camera, also while the label is read: nothing freezes at the end. In an overlay, so the preview
    /// never widens the page.
    private var background: some View {
        Color.clear
            .overlay {
                if camera.isAvailable {
                    LabelCameraPreview(camera: camera)
                    // The picture as a film's frame: a little darker, in a warm grey.
                    CameraFilmFilter()
                }
            }
            .clipped()
            .allowsHitTesting(false)
    }

    // MARK: Front to back

    private func stepChanged(from old: NewNoteStep, to new: NewNoteStep) {
        // The camera allowed after the screen opened, or a reading that found no wine (CELLAR-R21): the front is read
        // from then, live.
        if new == .front, old == .checkingCamera || old == .reading, !isRecording, labelFrame != .zero { beginFront() }
        if old == .front, new == .back {
            // CELLAR-R16b: the same recording goes on to the back label, with no tap.
            if isRecording { beginScan() }
        }
        if new != .front, new != .back {
            endFront()
            isRecording = false
            justFound = false
            withAnimation(.easeOut(duration: 0.6)) { dots = [] }
        }
    }

    // MARK: Foot: the reading

    @ViewBuilder private var foot: some View {
        // The reading shows only the loading, in the middle of the screen (CELLAR-R16b): nothing at the foot.
        if !isReading, !recordsLive {
            Text(resources.cameraUnavailableText).font(UVVAFont.sans(12)).opacity(0.7)
        }
    }

    /// "Fill in by hand" when the front has not given what it must for a while: too dark, too far, or not a wine at all.
    private var offersManual: Bool {
        model.step == .front && !isTurning && !isFrontNamed
            && ((model.isNotIdentified && !(isTextInView && model.isFrontWineLike)) || (isReadingFront && saysNoLabel))
    }

    /// The list of friends closed: the front's waits and the back's quiet count again from now.
    private func companionsChosen() {
        guard isRecording else { return }
        if isReadingFront {
            sideStart = .now
            elapsed = 0
            saysNoLabel = false
            imageAdvice = LabelImageAdvice(at: .now)
        } else if isScanning {
            imageAdvice = LabelImageAdvice(at: .now)
            settling = LabelScanSettling(at: .now)
            isSettled = false
        }
    }

    /// Text found in the frame a moment ago.
    private var isTextInView: Bool {
        textSeen.map { Date.now.timeIntervalSince($0) < Self.textHeld } ?? false
    }

    /// CELLAR-R16f: `noWineAfter` gone by since the front began to be read, with a wine in view or not.
    private var isNoWineDue: Bool {
        Date.now.timeIntervalSince(sideStart) >= Self.noWineAfter
    }

    /// A frame of the front: where the text is, and how many lines are sure.
    private func frontFrame(points: [CGPoint], lines: Int) {
        if !points.isEmpty { textSeen = .now }
        frontLineCount = lines
        dots = points
    }

    private func footButton(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(UVVAFont.sans(14, .medium))
                .padding(.horizontal, 28)
                .frame(minHeight: 48)
                .overlay { Capsule().strokeBorder(NotePalette.butter.opacity(0.6), lineWidth: 0.75) }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func fillInByHand() {
        endFront()
        _ = endScan()
        isRecording = false
        onFillInByHand()
    }

    // MARK: Recording (CELLAR-R16b, R17)

    /// The label is recorded from the camera's video; in debug builds in the simulator, a recording that reads on its
    /// own stands in. Without either, the front and the back are photographed.
    private var recordsLive: Bool { camera.isAvailable || LabelCameraSample.isAvailable }

    /// The back label is recorded, not photographed.
    private var scansBack: Bool { model.step == .back && recordsLive }

    /// As the camera opens: the front is read for the wine's name, every frame, with a gold dot where text is found.
    private func beginFront() {
        guard model.step == .front, recordsLive else { return }
        isRecording = true
        isReadingFront = true
        justFound = false
        sideStart = .now
        elapsed = 0
        frontLineCount = 0
        frontVideoLines = []
        calloutSpots = [:]
        textSeen = nil
        saysNoLabel = false
        imageAdvice = LabelImageAdvice(at: .now)
        dots = []
        onFrontLines([])
        if camera.isAvailable {
            scanNumber = camera.scanner.begin(side: .front, label: labelFrame, preview: previewFrame) { progress in
                // An accurate read brings lines, not the frame's dots.
                if !progress.isFine {
                    frontFrame(points: progress.points, lines: progress.lines)
                    if let quality = progress.quality {
                        imageAdvice.update(quality, words: progress.words, canBeShaky: isTextInView, at: .now)
                    }
                }
                locateCallouts(progress.located, isFine: progress.isFine)
                if let text = progress.text {
                    frontVideoLines = text
                    onFrontLines(text)
                }
                // CELLAR-R17: each accurate read is one attempt at filling the front.
                if progress.isFine { onFrontAttempt() }
            }
        } else {
            #if DEBUG
            // The drawn front label, read a line at a time, then found.
            sampleScan = Task { @MainActor in
                let lines = [LabelLine("ISOLE E OLENA", height: 0.11), LabelLine("CHIANTI CLASSICO", height: 0.09),
                             LabelLine("2010", height: 0.07)]
                for frame in 1...6 {
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                    frontFrame(points: Self.sampleDots(), lines: min(frame, lines.count))
                    onFrontLines(Array(lines.prefix(frontLineCount)))
                }
                takeFront()
            }
            #endif
        }
    }

    /// Stops reading the front, keeping what the view model was told.
    private func endFront() {
        guard isReadingFront else { return }
        isReadingFront = false
        #if DEBUG
        sampleScan?.cancel()
        sampleScan = nil
        #endif
        if camera.isAvailable { _ = camera.scanner.finish(scanNumber) }
    }

    /// The front named the wine, on a wine label (CELLAR-R16e): the phone taps and the line says to turn the bottle
    /// slowly. The front's frame is kept quietly for the note, with no flash or sound; the same recording then reads
    /// the back.
    private func takeFront() {
        guard model.step == .front, isRecording, !isTaking else { return }
        endFront()
        onImageMeasured("Frente: \(imageAdvice.summary)")
        isTaking = true
        dots = []
        calloutSpots = [:]
        withAnimation(.easeOut(duration: 0.25)) { justFound = true }
        Task {
            // The best frame of the recording, silently; a photo only when no frame read any text.
            let frame = camera.isAvailable ? camera.scanner.bestFrameJPEG : nil
            let data = if let frame { frame } else if camera.isAvailable { await camera.takePhoto() }
                else { LabelCameraSample.photo(.front) }
            var taken = await finish(data, scan: nil)
            // The frame would not make a photo: a photo, still on "Got it", rather than the front read over.
            if !taken, frame != nil, isRecording, model.step == .front {
                taken = await finish(await camera.takePhoto(), scan: nil)
            }
            // No photo at all: the front is read again from where it was.
            if !taken, isRecording {
                justFound = false
                beginFront()
            }
        }
    }

    private func beginScan() {
        guard scansBack else { return }
        scannedLines = 0
        isSettled = false
        scanStart = .now
        sideStart = .now
        elapsed = 0
        settling = LabelScanSettling(at: scanStart)
        imageAdvice = LabelImageAdvice(at: scanStart)
        isScanning = true
        isRecording = true
        onScanLines([])
        if camera.isAvailable {
            // The front still in view as the back begins brings no new word: only a turned bottle does.
            camera.scanner.ignore(front: frontVideoLines + model.frontLines)
            scanNumber = camera.scanner.begin(label: labelFrame, preview: previewFrame) { progress in
                // The screen changes only with the count: most frames bring no new line.
                if scannedLines != progress.lines { scannedLines = progress.lines }
                // An accurate read brings lines, not the frame's dots.
                if !progress.isFine { dots = progress.points }
                locateCallouts(progress.located, isFine: progress.isFine)
                settling.update(lines: progress.lines, words: progress.words, frames: progress.frames, at: .now,
                                isFine: progress.isFine)
                // Before the bottle turns nothing new is expected: only the light is spoken of.
                if let quality = progress.quality {
                    imageAdvice.update(quality, words: progress.words,
                                       canBeShaky: settling.hasTurned && !progress.points.isEmpty, at: .now)
                }
                if let text = progress.text { onScanLines(text) }
            }
        } else {
            #if DEBUG
            sampleScan = Task { @MainActor in
                let counts = [1, 2, 4, 5, 7, 9, 10, 12, 13, 15, 16, 17, 18]
                let lines = [LabelLine("Sangiovese · Canaiolo", side: .back, height: 0.05),
                             LabelLine("13,5% vol 750 ml", side: .back, height: 0.05),
                             LabelLine("Prodotto in Italia", side: .back, height: 0.04)]
                // Frames keep coming once the label has passed, with nothing new on them.
                for frame in 1... {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    let count = counts[min(frame, counts.count) - 1]
                    scannedLines = count
                    dots = frame < counts.count ? Self.sampleDots() : []
                    if frame <= lines.count { onScanLines(Array(lines.prefix(frame))) }
                    settling.update(lines: count, words: count * 3, frames: frame, at: .now)
                }
            }
            #endif
        }
    }

    #if DEBUG
    private static func sampleDots() -> [CGPoint] {
        (0..<Int.random(in: 4...9)).map { _ in CGPoint(x: .random(in: 0.15...0.85), y: .random(in: 0.2...0.8)) }
    }
    #endif

    /// The scan so far, ended; nil when none was running.
    private func endScan() -> LabelScan? {
        guard isScanning else { return nil }
        isScanning = false
        isSettled = false
        #if DEBUG
        sampleScan?.cancel()
        sampleScan = nil
        #endif
        return camera.isAvailable ? camera.scanner.finish(scanNumber) : nil
    }

    /// What the recording loop decides on, from the model: each change starts it again, with the model as it is now.
    private struct RecordingWatch: Equatable {
        var isRecording: Bool
        var step: NewNoteStep
        var isFrontFound: Bool
        var isFrontNamed: Bool
        var isScanCovered: Bool
    }

    /// Looks at the recording ten times a second. On the front: the photo once the name is found, or once the time is
    /// up with something read. On the back: offered as done, then finished on its own as a tap would, once the label
    /// has passed (`LabelScanSettling`); a new word takes it back to scanning.
    private func watchRecording() async {
        while isRecording, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            guard isRecording, !Task.isCancelled else { return }
            elapsed = Date.now.timeIntervalSince(sideStart)
            // CELLAR-R16f: the back label's own words in view: the bottle has turned, and what is read shows again.
            if justFound, isScanning, settling.hasTurned {
                withAnimation(.easeOut(duration: 0.3)) { justFound = false }
            }
            // CELLAR-R16c: while the friends are being chosen, the camera keeps reading but nothing is finished: the
            // scan never ends (and the wine never opens elsewhere) under the open list.
            if isChoosingCompanions { continue }
            if model.step == .front, isReadingFront, !isTaking {
                // CELLAR-R16f: only a front that gives the name and what proves a wine moves on; nothing else ever does.
                if model.isFrontFound {
                    takeFront()
                } else if isFrontNamed {
                    if saysNoLabel { saysNoLabel = false }
                } else if !saysNoLabel, isNoWineDue {
                    saysNoLabel = true
                }
                continue
            }
            guard isScanning else { continue }
            switch settling.state(at: .now, isCovered: model.isScanCovered) {
            case .scanning:
                if isSettled { withAnimation { isSettled = false } }
            case .settled:
                if !isSettled { withAnimation { isSettled = true } }
            case .finished:
                shoot()
            }
        }
    }

    // MARK: Taking

    /// Finishes the back label, with its photo, once the scan settles on its own.
    private func shoot() {
        // A tap landing as the scan finishes on its own must not start another.
        guard !isTaking else { return }
        if model.step == .front, recordsLive {
            if isRecording { takeFront() } else { beginFront() }
            return
        }
        if scansBack, !isScanning {
            beginScan()
            return
        }
        isTaking = true
        let side: LabelSide = model.step == .back ? .back : .front
        let scan = endScan()
        onImageMeasured("Verso: \(imageAdvice.summary)")
        Task {
            // The best frame of the recording, silently; a photo only when no frame read any text.
            let frame = camera.isAvailable ? camera.scanner.bestFrameJPEG : nil
            let data = if let frame { frame } else if camera.isAvailable { await camera.takePhoto() }
                else { LabelCameraSample.photo(side) }
            await finish(data, scan: scan)
        }
    }

    /// True when there was a photo to hand over.
    @discardableResult
    private func finish(_ data: Data?, scan: LabelScan?) async -> Bool {
        let photo: LabelPhoto? = if let data { await Task.detached { LabelCamera.prepare(data) }.value } else { nil }
        isTaking = false
        guard let photo else {
            // No photo of the back: the back is read again, in the same recording.
            if model.step == .back, isRecording { beginScan() }
            return false
        }
        onCapture(photo, scan)
        return true
    }
}

/// The values read, and the printed line of those the label writes another way.
private struct CalloutValues: Equatable {
    var values: [String] = []
    var sources: [String: String] = [:]
}

/// Where a value read was last seen, 0 to 1 inside the label frame, and when.
private struct CalloutSpot: Equatable {
    var point: CGPoint
    var seen: Date
}
#endif
