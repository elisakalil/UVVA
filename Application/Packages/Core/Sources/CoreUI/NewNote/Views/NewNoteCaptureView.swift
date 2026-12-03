#if os(iOS)
import Core
import DesignSystem
import PhotosUI
import SwiftUI

/// The front, the back label and the reading (CELLAR-R16, R17), with as few words as possible: a bar of three steps
/// at the top, a word or two of title, and the camera behind a label-shaped frame that says the rest.
///
/// - Front: the shutter is a white disc. On the shot the screen flashes, the photo flies to a thumbnail beside the
///   shutter and the frame turns like the bottle does.
/// - Back label: the shutter becomes a red dot, to record, and the frame shows the bottle turning. While recording,
///   "REC" and its timer, a line sweeping the frame, the ring of the shutter filling with the lines read and a tick
///   for each. The scan finishes on its own once the camera reads no new word (`LabelScanSettling`): half a second
///   later when the label has already said what the reading needs (`isScanCovered`); otherwise the stop square beats
///   and the title says to tap it, and a moment later it finishes. One that never settles finishes after 8 seconds.
/// - Reading: the back photo held still under the sweeping line, and the three steps of the reading as they pass.
struct NewNoteCaptureView: View {
    var model: NewNoteUIModel
    var onCapture: (LabelPhoto, LabelScan?) -> Void
    /// The back label's lines the scan is sure of, as they grow; empty when a new scan starts.
    var onScanLines: ([LabelLine]) -> Void = { _ in }

    /// Lines that fill the shutter's ring: about a whole back label.
    private static let fullScanLines = 24.0

    @Environment(\.reservesScanModes) private var reservesScanModes
    @State private var cameraHolder = LabelCameraHolder()
    private var camera: LabelCamera { cameraHolder.camera }
    /// The front photo and the back one being read, decoded once, off the main thread.
    @State private var frontImage: UIImage?
    @State private var readingImage: UIImage?
    @State private var isTaking = false
    /// The back label is being recorded: started by the shutter, ended by it.
    @State private var isScanning = false
    @State private var scanStart = Date()
    /// The back label's lines the scan is sure of so far.
    @State private var scannedLines = 0
    /// When the scan stops on its own, from what each frame brought.
    @State private var settling = LabelScanSettling(at: .now)
    /// No new word for a while: the scan is offered as done.
    @State private var isSettled = false
    @State private var picked: PhotosPickerItem?
    @State private var labelFrame: CGRect = .zero
    /// The camera's preview on screen, to read only what shows inside the label frame.
    @State private var previewFrame: CGRect = .zero
    @State private var thumbnailFrame: CGRect = .zero
    @State private var flash = 0.0
    @State private var shots = 0
    /// The frame's turn from the front to the back label, in degrees.
    @State private var turn = 0.0
    /// The front photo on its way from the frame to its thumbnail.
    @State private var flying: FlyingPhoto?
    @State private var readingProgress = 0.0
    #if DEBUG
    /// Without a camera (the simulator), a recording that counts lines on its own, to see it.
    @State private var sampleScan: Task<Void, Never>?
    #endif

    private var resources: NewNoteResourcesUIModel { model.resources }
    private var isReading: Bool { model.step == .reading }
    private var scanProgress: Double { min(1, Double(scannedLines) / Self.fullScanLines) }

    var body: some View {
        ZStack {
            NotePalette.cameraGround.ignoresSafeArea()
            background.ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { previewFrame = $0 }
            dim.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                progressBar
                    .padding(.horizontal, 30)
                    .padding(.top, 28)
                Text(title)
                    .font(UVVAFont.sans(26, .ultraLight))
                    .tracking(-0.4)
                    .id(title)
                    .transition(.push(from: .bottom).combined(with: .opacity))
                    .padding(.horizontal, 30)
                    .padding(.top, 22)
                    .accessibilityAddTraits(.isHeader)
                labelWindow
                    .padding(.horizontal, 40)
                    .padding(.top, 22)
                status
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                Spacer(minLength: 8)
                // The Home's scan draws its modes here, over the shutter (WINELIST-R01).
                if reservesScanModes {
                    Color.clear.frame(height: ScanLayout.modesHeight)
                }
                foot
                    .frame(maxWidth: .infinity)
                    .frame(height: ScanLayout.footHeight)
                    .padding(.bottom, ScanLayout.footBottom)
            }
            .animation(.easeOut(duration: 0.3), value: title)
            flyingLayer
            Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false)
        }
        .foregroundStyle(UVVAColor.creamFill)
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(weight: .medium), trigger: shots)
        .sensoryFeedback(trigger: isScanning) { _, scanning in scanning ? .start : .stop }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: scannedLines / 2)
        .sensoryFeedback(.success, trigger: isSettled) { _, settled in settled }
        .sensoryFeedback(.success, trigger: model.isReadingDone) { _, done in done }
        .onAppear { camera.start() }
        .task(id: model.readingPhoto) {
            readingImage = if let data = model.readingPhoto { await LabelCamera.decoded(data) } else { nil }
        }
        .onDisappear {
            _ = endScan()
            camera.stop()
        }
        .onChange(of: model.step) { old, new in stepChanged(from: old, to: new) }
        .onChange(of: model.readingStage) { _, stage in advanceReading(to: stage) }
        .onChange(of: model.isReadingDone) { _, done in
            guard done else { return }
            withAnimation(.easeOut(duration: 0.3)) { readingProgress = 1 }
        }
        .task(id: isScanning) { await watchScan() }
        .onChange(of: model.frontLines) { _, lines in
            if camera.isAvailable { camera.scanner.ignore(front: lines) }
        }
    }

    private var title: String {
        guard isScanning else { return model.captureTitle }
        return isSettled ? resources.scanSettledTitleText : resources.scanningTitleText
    }

    // MARK: The three steps

    /// Front, back label, reading: done steps full, the back label filling as it is recorded, the reading as it
    /// goes.
    private var progressBar: some View {
        HStack(spacing: 6) {
            segment(model.step == .front ? 0 : 1, isCurrent: model.step == .front)
            segment(model.step == .front ? 0 : model.step == .back ? (isScanning ? scanProgress : 0) : 1,
                    isCurrent: model.step == .back)
                .animation(.easeOut(duration: 0.35), value: scannedLines)
            segment(isReading ? readingProgress : 0, isCurrent: isReading)
        }
        .frame(height: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(currentStepText)
    }

    private func segment(_ fill: Double, isCurrent: Bool) -> some View {
        Capsule()
            .fill(UVVAColor.creamFill.opacity(isCurrent ? 0.3 : 0.14))
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(UVVAColor.creamFill)
                        .frame(width: proxy.size.width * fill)
                }
            }
    }

    private var currentStepText: String {
        switch model.step {
        case .front: resources.frontStepText
        case .back: resources.backStepText
        default: resources.readingTitleText
        }
    }

    // MARK: The frame

    private var labelWindow: some View {
        RoundedRectangle(cornerRadius: 18)
            .strokeBorder(isScanning ? NotePalette.record : UVVAColor.creamFill.opacity(0.9),
                          lineWidth: isScanning ? 2 : 1)
            .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .overlay {
                if isScanning || isReading {
                    // Over the still back photo, light as the label is, the reading sweeps in grape.
                    CaptureScanSweep(color: isScanning ? NotePalette.record : UVVAColor.grape)
                        .transition(.opacity)
                }
            }
            .overlay {
                if showsBackHint {
                    backHint.transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .overlay(alignment: .top) {
                if isScanning {
                    CaptureRecordingBadge(start: scanStart, text: resources.recordingText)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.3), value: isScanning)
            .animation(.easeOut(duration: 0.3).delay(showsBackHint ? 0.45 : 0), value: showsBackHint)
            .aspectRatio(310.0 / 430.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { labelFrame = $0 }
    }

    /// The back label is recorded, not photographed: the bottle turning, until the shutter is tapped.
    private var showsBackHint: Bool { scansBack && !isScanning && !isTaking }

    private var backHint: some View {
        VStack(spacing: 12) {
            // The bottle turning on itself, as it should in front of the camera.
            VStack(spacing: 6) {
                CaptureBottle()
                    .frame(width: 18, height: 52)
                    .phaseAnimator([-55.0, 55.0]) { bottle, angle in
                        bottle.rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    } animation: { _ in .easeInOut(duration: 1.1) }
                Image(systemName: resources.turnIcon)
                    .font(.system(size: 13, weight: .light))
                    .opacity(0.8)
            }
            Text(resources.backHintText.uppercased())
                .font(UVVAFont.sans(9))
                .tracking(2.3)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .background(NotePalette.cameraGround.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }

    /// Under the frame, while recording, the lines read so far.
    @ViewBuilder private var status: some View {
        if isScanning {
            Text(resources.scannedLinesText(scannedLines).uppercased())
                .font(UVVAFont.sans(11))
                .tracking(2.3)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(scannedLines)))
                .animation(.easeOut(duration: 0.2), value: scannedLines)
                .opacity(scannedLines == 0 ? 0.5 : 0.9)
                .transition(.opacity)
                .accessibilityAddTraits(.updatesFrequently)
        }
    }

    // MARK: Camera

    /// The live camera; while reading, the back photo held still. In an overlay, so a photo filling the screen
    /// never widens the page.
    private var background: some View {
        Color.clear
            .overlay {
                if model.readingPhoto != nil, let image = readingImage {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if camera.isAvailable {
                    LabelCameraPreview(session: camera.session)
                }
            }
            .clipped()
            .allowsHitTesting(false)
    }

    /// Everything outside the label frame darkened (66%), as in the artboard.
    private var dim: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let frame = labelFrame.offsetBy(dx: -origin.x, dy: -origin.y)
            Path { path in
                path.addRect(CGRect(origin: .zero, size: proxy.size).insetBy(dx: -100, dy: -100))
                if frame != .zero { path.addRoundedRect(in: frame, cornerSize: CGSize(width: 18, height: 18)) }
            }
            .fill(NotePalette.cameraGround.opacity(0.66), style: FillStyle(eoFill: true))
        }
        .allowsHitTesting(false)
    }

    // MARK: Front to back

    private struct FlyingPhoto: Equatable {
        var image: UIImage
        var hasLanded = false
    }

    /// The front photo, from the frame to its thumbnail.
    private var flyingLayer: some View {
        GeometryReader { proxy in
            if let flying {
                let origin = proxy.frame(in: .global).origin
                let rect = (flying.hasLanded ? thumbnailFrame : labelFrame).offsetBy(dx: -origin.x, dy: -origin.y)
                Image(uiImage: flying.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: rect.width, height: rect.height)
                    .clipShape(RoundedRectangle(cornerRadius: flying.hasLanded ? 6 : 18))
                    .position(x: rect.midX, y: rect.midY)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func stepChanged(from old: NewNoteStep, to new: NewNoteStep) {
        if old == .front, new == .back {
            withAnimation(.spring(duration: 0.8, bounce: 0.2)) { turn += 180 }
            guard let data = model.photoFront else { return }
            Task { @MainActor in
                guard let image = await LabelCamera.decoded(data) else { return }
                frontImage = image
                flying = FlyingPhoto(image: image)
                // A beat in the frame first, so the photo is seen before it flies.
                try? await Task.sleep(for: .milliseconds(180))
                withAnimation(.spring(duration: 0.55, bounce: 0.18)) {
                    flying?.hasLanded = true
                } completion: {
                    flying = nil
                }
            }
        }
        if new == .reading {
            readingProgress = 0
            advanceReading(to: model.readingStage)
        }
    }

    // MARK: Reading

    /// The reading's segment moves towards the end of the step it is at, slower as it gets close, so it never
    /// stands still; the next step takes it further, and the end fills it.
    private func advanceReading(to stage: LabelReadStage?) {
        guard isReading, !model.isReadingDone else { return }
        let target: Double = switch stage {
        case .text, nil: 0.35
        case .wine: 0.66
        case .catalog: 0.92
        }
        withAnimation(.easeOut(duration: 6)) { readingProgress = max(readingProgress, target) }
    }

    // MARK: Shutter and library, or reading

    @ViewBuilder private var foot: some View {
        if isReading {
            CaptureReadingStages(stage: model.readingStage, isDone: model.isReadingDone, resources: resources)
                .padding(.horizontal, 40)
                .transition(.opacity)
        } else {
            ZStack {
                if camera.isAvailable || LabelCameraSample.isAvailable {
                    Button(action: shoot) {
                        CaptureShutter(mode: shutterMode, progress: scanProgress, isSettled: isSettled,
                                       isBusy: isTaking)
                    }
                    .buttonStyle(.plain)
                    .disabled(isTaking)
                    .accessibilityLabel(isScanning ? resources.scanDoneText
                        : scansBack ? resources.scanStartButtonText : resources.shutterText)
                } else {
                    Text(resources.cameraUnavailableText).font(UVVAFont.sans(12)).opacity(0.7)
                }
                HStack {
                    library
                        .opacity(isScanning ? 0 : 1)
                        .disabled(isScanning)
                    Spacer()
                    thumbnail
                }
                .padding(.horizontal, 40)
                .animation(.easeOut(duration: 0.2), value: isScanning)
            }
        }
    }

    private var shutterMode: CaptureShutter.Mode {
        isScanning ? .recording : scansBack ? .record : .photo
    }

    /// The front photo once taken, with a tick: one of the two is done.
    private var thumbnail: some View {
        Color.clear
            .frame(width: 40, height: 54)
            .overlay {
                if model.step != .front, let image = frontImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay {
                            RoundedRectangle(cornerRadius: 6).strokeBorder(UVVAColor.creamFill.opacity(0.7),
                                                                           lineWidth: 0.75)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(NotePalette.cameraGround)
                                .frame(width: 16, height: 16)
                                .background(UVVAColor.creamFill, in: Circle())
                                .offset(x: 5, y: 5)
                        }
                        .opacity(flying == nil ? 1 : 0)
                        .accessibilityLabel(resources.frontStepText)
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { thumbnailFrame = $0 }
    }

    /// A photo already taken, in place of the shutter (CELLAR-R16a). The system picker needs no library access.
    private var library: some View {
        PhotosPicker(selection: $picked, matching: .images) {
            Image(systemName: resources.libraryIcon)
                .font(.system(size: 17, weight: .light))
                .frame(width: 48, height: 48)
                .overlay { Circle().strokeBorder(UVVAColor.creamFill.opacity(0.55), lineWidth: 0.5) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isTaking)
        .accessibilityLabel(resources.libraryText)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            choose(item)
        }
    }

    // MARK: Scan (CELLAR-R17)

    /// The back label is recorded from the camera's video; without a camera, it is read from its photo alone (in
    /// debug builds in the simulator, a recording that counts on its own stands in).
    private var scansBack: Bool { model.step == .back && (camera.isAvailable || LabelCameraSample.isAvailable) }

    private func beginScan() {
        guard scansBack else { return }
        scannedLines = 0
        isSettled = false
        scanStart = .now
        settling = LabelScanSettling(at: scanStart)
        isScanning = true
        onScanLines([])
        if camera.isAvailable {
            camera.scanner.ignore(front: model.frontLines)
            camera.scanner.begin(label: labelFrame, preview: previewFrame) { progress in
                // The screen changes only with the count: most frames bring no new line.
                if scannedLines != progress.lines { scannedLines = progress.lines }
                settling.update(lines: progress.lines, words: progress.words, frames: progress.frames, at: .now)
                if let text = progress.text { onScanLines(text) }
            }
        } else {
            #if DEBUG
            sampleScan = Task { @MainActor in
                let counts = [1, 2, 4, 5, 7, 9, 10, 12, 13, 15, 16, 17, 18]
                // Frames keep coming once the label has passed, with nothing new on them.
                for frame in 1... {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    let count = counts[min(frame, counts.count) - 1]
                    scannedLines = count
                    settling.update(lines: count, words: count * 3, frames: frame, at: .now)
                }
            }
            #endif
        }
    }

    /// The scan so far, ended; nil when none was running.
    private func endScan() -> LabelScan? {
        guard isScanning else { return nil }
        isScanning = false
        isSettled = false
        #if DEBUG
        sampleScan?.cancel()
        sampleScan = nil
        #endif
        return camera.isAvailable ? camera.scanner.finish() : nil
    }

    /// Looks at the scan ten times a second: offered as done, then finished on its own as the second tap would, once
    /// the label has passed (`LabelScanSettling`). A new word takes it back to scanning.
    private func watchScan() async {
        while isScanning, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            guard isScanning, !Task.isCancelled else { return }
            switch settling.state(at: .now, isCovered: model.isScanCovered) {
            case .scanning:
                if isSettled { withAnimation { isSettled = false } }
            case .settled:
                if !isSettled { withAnimation { isSettled = true } }
            case .finished:
                shoot()
                return
            }
        }
    }

    // MARK: Taking

    /// The chosen photo, made into its two copies like one from the camera, off the main thread. A photo from the
    /// library is not of what the camera scanned: the scan is set aside.
    private func choose(_ item: PhotosPickerItem) {
        isTaking = true
        _ = endScan()
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            await finish(data, scan: nil)
        }
    }

    /// On the front, the photo. On the back, the first tap starts recording and the second (or the scan itself, once
    /// the label has passed) ends it with the photo.
    private func shoot() {
        // A tap landing as the scan finishes on its own must not start another.
        guard !isTaking else { return }
        if scansBack, !isScanning {
            beginScan()
            return
        }
        isTaking = true
        shots += 1
        withAnimation(.easeOut(duration: 0.06)) { flash = 0.8 } completion: {
            withAnimation(.easeOut(duration: 0.35)) { flash = 0 }
        }
        let side: LabelSide = model.step == .back ? .back : .front
        let scan = endScan()
        Task {
            await finish(camera.isAvailable ? await camera.takePhoto() : LabelCameraSample.photo(side), scan: scan)
        }
    }

    private func finish(_ data: Data?, scan: LabelScan?) async {
        let photo: LabelPhoto? = if let data { await Task.detached { LabelCamera.prepare(data) }.value } else { nil }
        isTaking = false
        // No photo: the shutter waits for another tap, which starts a new recording on the back.
        if let photo { onCapture(photo, scan) }
    }
}
#endif
