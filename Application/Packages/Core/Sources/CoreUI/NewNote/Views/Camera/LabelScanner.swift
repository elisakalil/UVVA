#if os(iOS)
@preconcurrency import AVFoundation
import Core
import CoreImage
import ImageIO
import Vision

/// Reads the back label off the camera's video while it moves over it (CELLAR-R17): one frame at a time, as fast as
/// the recognizer goes, the frames that arrive meanwhile dropped. Each frame's lines are votes in a `LabelScan`. It
/// reads only between `begin` and `finish`: on the front, the frames go by unread.
///
/// The video is read with Vision's fast recognizer, without language correction: several frames a second, so a word
/// is confirmed soon after it shows and the scan can tell quickly that the label has passed. The accurate recognizer,
/// about a frame a second on a photo-sized frame, left the scan running long after the label had passed. The back
/// photo, read accurately, is one frame more, and reads the small print the fast recognizer misses.
final class LabelScanner: NSObject, @unchecked Sendable {
    /// The languages of the labels UVVA expects, as `VisionLabelReader` reads the photos.
    static let languages = ["pt-PT", "pt-BR", "en-US", "fr-FR", "it-IT", "es-ES", "de-DE"]

    let output = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "app.uvva.label-scanner", qos: .userInitiated)
    private let lock = NSLock()
    private var scan = LabelScan()
    private var isActive = false
    /// The label being read: the front while its name is looked for, then the back (CELLAR-R16b).
    private var side = LabelSide.back
    typealias Report = @MainActor @Sendable (LabelScanProgress) -> Void

    private var onProgress: Report?
    /// The confirmed words last reported: the lines go with a report only when they changed.
    private var reportedWords = 0
    private var started = Date()
    /// When the last frame was read: the frames in between go by unread.
    private var lastRead = Date.distantPast
    /// At most this many frames a second: the fast recognizer could read more, at the cost of the phone's processor,
    /// which the camera's preview and the screen's animations share.
    static let framesPerSecond = 10.0
    /// The front label's words, to leave out of the new words (`LabelScan.ignoredWords`).
    private var frontWords: Set<String> = []
    /// The label frame and the preview on screen, to read only inside the frame.
    private var screen: (label: CGRect, preview: CGRect)?
    /// CELLAR-R16b: the frame of the side being read where the most text was found, as a JPEG, upright: that side's
    /// photo, taken from the recording with no shutter, flash, sound or frozen screen.
    private var bestFrame: (lines: Int, jpeg: Data)?
    private let context = CIContext()
    /// CELLAR-R16h: the camera the frames come from, for how well it is exposed; set as the session is put together.
    private weak var device: AVCaptureDevice?
    /// CELLAR-R16e: on the front, two frames a second are also read by the accurate recognizer, on its own queue: the fast
    /// one misses small print ("Vinho Regional Alentejano", the producer), which is what proves a label that shows
    /// little more than its name. Its lines join the confirmed ones.
    private let fineQueue = DispatchQueue(label: "app.uvva.label-scanner.fine", qos: .utility)
    static let fineInterval = 0.5
    /// CELLAR-R17: on the back, the accurate reads run as often as they can, two or three a second: they read the
    /// small print, and their lines join the scan's frames.
    static let backFineInterval = 0.35
    private var lastFine = Date.distantPast
    private var isReadingFinely = false
    /// The lines the accurate reads found on this side, each text once, the latest kept.
    private var fineLines: [LabelLine] = []
    /// Counts the scans begun: a fine read that ends after its scan does not reach the next one.
    private var generation = 0
    /// Who waits for a frame, whatever is in it (`nextFrame`).
    private var frameWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    private lazy var languages: [String] = {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        let supported = Set((try? request.supportedRecognitionLanguages()) ?? [])
        return Self.languages.filter(supported.contains)
    }()

    override init() {
        super.init()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
    }

    func watch(_ device: AVCaptureDevice) { lock.withLock { self.device = device } }

    /// How good the frame is for reading (CELLAR-R16h).
    private func quality(_ sample: CMSampleBuffer, _ buffer: CVPixelBuffer) -> LabelImageQuality {
        var quality = LabelImageQuality()
        let exif = CMGetAttachment(sample, key: kCGImagePropertyExifDictionary, attachmentModeOut: nil) as? [String: Any]
        quality.brightness = exif?[kCGImagePropertyExifBrightnessValue as String] as? Double
        quality.exposureOffset = lock.withLock { device }.map { Double($0.exposureTargetOffset) }
        // The light alone, the first plane of the camera's frames.
        guard CVPixelBufferIsPlanar(buffer), CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else {
            return quality
        }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        if let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) {
            quality.sharpness = LabelImageQuality.sharpness(
                luma: base.assumingMemoryBound(to: UInt8.self), width: CVPixelBufferGetWidthOfPlane(buffer, 0),
                height: CVPixelBufferGetHeightOfPlane(buffer, 0),
                bytesPerRow: CVPixelBufferGetBytesPerRowOfPlane(buffer, 0))
        }
        return quality
    }

    /// Waits for the next frame of the video, `limit` at most (CELLAR-R16g).
    func nextFrame(within limit: Duration) async {
        let id = UUID()
        await withCheckedContinuation { continuation in
            lock.withLock { frameWaiters[id] = continuation }
            Task {
                try? await Task.sleep(for: limit)
                let waiter = lock.withLock { frameWaiters.removeValue(forKey: id) }
                waiter?.resume()
            }
        }
    }

    /// Starts a new scan, reading only what shows inside `label` of the `preview` (both on screen); `onProgress`
    /// hears, on the main thread, what it is sure of so far. Gives the scan's number, for `finish`.
    @discardableResult
    func begin(side: LabelSide = .back, label: CGRect, preview: CGRect,
               onProgress: @escaping Report) -> Int {
        lock.withLock {
            self.side = side
            scan = LabelScan()
            // On the front there is no front to leave out yet.
            scan.ignoredWords = side == .back ? frontWords : []
            bestFrame = nil
            fineLines = []
            lastFine = .now
            generation += 1
            started = .now
            reportedWords = 0
            self.onProgress = onProgress
            screen = (label, preview)
            isActive = true
            return generation
        }
    }

    /// Stops the scan of that number and gives what was read. The camera goes from one scanner to the next: one that is
    /// leaving does not stop the scan the next one has begun.
    func finish(_ number: Int) -> LabelScan {
        lock.withLock {
            guard number == generation else { return LabelScan() }
            isActive = false
            onProgress = nil
            scan.seconds = Date.now.timeIntervalSince(started)
            return scan
        }
    }

    /// The camera is off: nothing of the last bottle is kept for the next.
    func forget() {
        lock.withLock {
            isActive = false
            onProgress = nil
            generation += 1
            scan = LabelScan()
            bestFrame = nil
            fineLines = []
            frontWords = []
        }
    }

    /// The best frame of the side last read, kept from the recording; nil before any text was read on it.
    var bestFrameJPEG: Data? { lock.withLock { bestFrame?.jpeg } }

    /// The frame, upright, as a JPEG: made only when a frame reads more than the best so far.
    private func jpeg(_ buffer: CVPixelBuffer) -> Data? {
        let image = CIImage(cvPixelBuffer: buffer).oriented(.right)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return context.jpegRepresentation(of: image, colorSpace: space,
                                          options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.9])
    }

    /// The front label's lines, once read: when the bottle has turned past the back label, its words in the frame
    /// are not new text.
    func ignore(front lines: [LabelLine]) {
        let words = LabelScan.words(of: lines)
        lock.withLock {
            frontWords = words
            scan.ignoredWords = words
        }
    }

    /// CELLAR-R17: the new words of the back label, real ones only. Under the lock.
    private func newWords() -> Int {
        guard let lexicon = LabelLexiconStore.shared.current else { return scan.confirmedWords }
        return scan.newWords(isReal: lexicon.isReal)
    }

    /// The lines to report: the confirmed ones, then on the front what the accurate reads added. Under the lock.
    private func reportedLines() -> [LabelLine] {
        let confirmed = scan.confirmedLines(side: side)
        guard side == .front, !fineLines.isEmpty else { return confirmed }
        let known = Set(confirmed.map { WineText.folded($0.text) })
        return confirmed + fineLines.filter { !known.contains(WineText.folded($0.text)) }
    }

    /// CELLAR-R16e: the front frame read by the accurate recognizer, off the fast reads' queue; its new lines are
    /// reported with the confirmed ones.
    private func readFinely(_ buffer: CVPixelBuffer, generation: Int) {
        fineQueue.async { [self] in
            let (lines, _, located) = read(buffer, accurate: true)
            let progress: (state: LabelScanProgress, report: Report)? = lock.withLock {
                isReadingFinely = false
                guard isActive, self.generation == generation else { return nil }
                if side == .back {
                    // One frame more of the scan, read well; reported even when empty: an attempt all the same.
                    if !lines.isEmpty { scan.add(lines) }
                    let words = newWords()
                    let text = words != reportedWords ? reportedLines() : nil
                    reportedWords = words
                    let state = LabelScanProgress(lines: scan.confirmedCount, words: words, frames: scan.frames,
                                                  text: text, isFine: true, located: located)
                    return onProgress.map { (state, $0) }
                }
                // CELLAR-R17: a text read alike again counts its reads: twice is steady, a fanciful name kept.
                var added: [LabelLine] = []
                var steadied = false
                for line in lines {
                    let key = WineText.folded(line.text)
                    if let index = fineLines.firstIndex(where: { WineText.folded($0.text) == key }) {
                        let reads = (fineLines[index].reads ?? 1) + 1
                        if (fineLines[index].reads ?? 1) < LabelLexicon.steadyReads, reads >= LabelLexicon.steadyReads {
                            steadied = true
                        }
                        fineLines[index].reads = reads
                    } else if !added.contains(where: { WineText.folded($0.text) == key }) {
                        added.append(line)
                    }
                }
                // Reported new lines or not: each accurate read is an attempt at filling the front.
                fineLines += added
                let state = LabelScanProgress(lines: scan.confirmedCount, words: newWords(), frames: scan.frames,
                                              text: !added.isEmpty || steadied ? reportedLines() : nil, isFine: true,
                                              located: located)
                return onProgress.map { (state, $0) }
            }
            if let progress {
                let state = progress.state
                let report = progress.report
                Task { @MainActor in report(state) }
            }
        }
    }

    /// The lines of one frame inside the label frame, upright as the phone is held.
    private func read(_ buffer: CVPixelBuffer, accurate: Bool = false)
        -> (lines: [LabelLine], points: [CGPoint], located: [LocatedText]) {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = accurate ? .accurate : .fast
        request.usesLanguageCorrection = accurate
        request.recognitionLanguages = languages
        // CELLAR-R17: the catalog's names, for the accurate reads to spell them as the catalog does.
        if accurate, let words = LabelLexiconStore.shared.current?.customWords, !words.isEmpty {
            request.customWords = words
        }
        // The buffer lies on its side: upright, its width is its height.
        let upright = CGSize(width: CVPixelBufferGetHeight(buffer), height: CVPixelBufferGetWidth(buffer))
        if let screen = lock.withLock({ screen }),
           let region = LabelScanRegion.normalized(label: screen.label, preview: screen.preview, frame: upright) {
            request.regionOfInterest = region
        }
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .right)
        guard (try? handler.perform([request])) != nil else { return ([], [], []) }
        let side = lock.withLock { self.side }
        let results = request.results ?? []
        let lines: [LabelLine] = results.compactMap { observation in
            // The accurate reads keep the recognizer's other candidates: the one with real words may be right.
            let candidates = observation.topCandidates(accurate ? 3 : 1)
            guard let best = candidates.first else { return nil }
            return LabelLine(best.string, side: side, confidence: Double(best.confidence),
                             visionBox: observation.boundingBox, alternatives: candidates.dropFirst().map(\.string))
        }
        // Where each line is, inside the frame, from its top left: the dots on screen (CELLAR-R16b). Vision gives the
        // boxes inside the region read, from the bottom left.
        let points = results.map { CGPoint(x: $0.boundingBox.midX, y: 1 - $0.boundingBox.midY) }
        // Each line's words with where they are, for the callouts that point at what was read.
        let located = results.compactMap { observation -> LocatedText? in
            guard let best = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            return LocatedText(text: best.string, point: CGPoint(x: box.midX, y: 1 - box.midY),
                               width: box.width)
        }
        return (lines, points, located)
    }
}

extension LabelScanner: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let waiters = lock.withLock {
            defer { frameWaiters = [:] }
            return Array(frameWaiters.values)
        }
        waiters.forEach { $0.resume() }
        let isDue = lock.withLock {
            guard isActive, Date.now.timeIntervalSince(lastRead) >= 1 / Self.framesPerSecond else { return false }
            lastRead = .now
            return true
        }
        guard isDue, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let fine: Int? = lock.withLock {
            let interval = side == .front ? Self.fineInterval : Self.backFineInterval
            guard !isReadingFinely, Date.now.timeIntervalSince(lastFine) >= interval else { return nil }
            isReadingFinely = true
            lastFine = .now
            return generation
        }
        if let fine { readFinely(buffer, generation: fine) }
        let (lines, points, located) = read(buffer)
        let quality = quality(sampleBuffer, buffer)
        let beatsBest = lock.withLock { isActive && lines.count > (bestFrame?.lines ?? 0) }
        if beatsBest, let data = jpeg(buffer) {
            lock.withLock { if isActive, lines.count > (bestFrame?.lines ?? 0) { bestFrame = (lines.count, data) } }
        }
        let progress: (state: LabelScanProgress, report: Report)? = lock.withLock {
            guard isActive else { return nil }
            // A blurred frame, the bottle turning too fast, is left out.
            scan.addFrame(lines)
            let words = newWords()
            let text = words != reportedWords ? reportedLines() : nil
            reportedWords = words
            let state = LabelScanProgress(lines: scan.confirmedCount, words: words, frames: scan.frames, text: text,
                                          points: points, located: located, quality: quality)
            return onProgress.map { (state, $0) }
        }
        if let progress {
            let state = progress.state
            let report = progress.report
            Task { @MainActor in report(state) }
        }
    }
}

/// What a scan of the back label is sure of so far, frame after frame (CELLAR-R17).
struct LabelScanProgress: Sendable {
    /// The lines, for the count on screen.
    var lines = 0
    /// The different words: they stop growing once the whole label has passed.
    var words = 0
    /// The sharp frames read: the label has passed only when several of them brought no new word.
    var frames = 0
    /// The lines themselves, when the words changed: for the reading to tell whether the label has said enough.
    var text: [LabelLine]?
    /// Where the frame's lines are, 0 to 1 inside the label frame from its top left: the dots of CELLAR-R16b.
    var points: [CGPoint] = []
    /// From an accurate read of the front (CELLAR-R16e): new lines only, no frame's dots to show.
    var isFine = false
    /// The frame's lines with where each is: what the callouts point at (CELLAR-R16b).
    var located: [LocatedText] = []
    /// How good the frame is for reading (CELLAR-R16h); nil from an accurate read.
    var quality: LabelImageQuality?
}

/// A line of one frame and where it is, 0 to 1 inside the label frame from its top left; `width` the line's share
/// of the frame's width.
struct LocatedText: Sendable, Equatable {
    var text: String
    var point: CGPoint
    var width: CGFloat
}
#endif
