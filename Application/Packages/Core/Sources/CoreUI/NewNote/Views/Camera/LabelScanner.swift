#if os(iOS)
@preconcurrency import AVFoundation
import Core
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

    /// Starts a new scan, reading only what shows inside `label` of the `preview` (both on screen); `onProgress`
    /// hears, on the main thread, what it is sure of so far.
    func begin(label: CGRect, preview: CGRect,
               onProgress: @escaping Report) {
        lock.withLock {
            scan = LabelScan()
            scan.ignoredWords = frontWords
            started = .now
            reportedWords = 0
            self.onProgress = onProgress
            screen = (label, preview)
            isActive = true
        }
    }

    /// Stops reading and gives what was read.
    func finish() -> LabelScan {
        lock.withLock {
            isActive = false
            onProgress = nil
            scan.seconds = Date.now.timeIntervalSince(started)
            return scan
        }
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

    /// The lines of one frame inside the label frame, upright as the phone is held.
    private func read(_ buffer: CVPixelBuffer) -> [LabelLine] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        request.recognitionLanguages = languages
        // The buffer lies on its side: upright, its width is its height.
        let upright = CGSize(width: CVPixelBufferGetHeight(buffer), height: CVPixelBufferGetWidth(buffer))
        if let screen = lock.withLock({ screen }),
           let region = LabelScanRegion.normalized(label: screen.label, preview: screen.preview, frame: upright) {
            request.regionOfInterest = region
        }
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .right)
        guard (try? handler.perform([request])) != nil else { return [] }
        return (request.results ?? []).compactMap { observation in
            guard let best = observation.topCandidates(1).first else { return nil }
            return LabelLine(best.string, side: .back, height: Double(observation.boundingBox.height),
                             confidence: Double(best.confidence))
        }
    }
}

extension LabelScanner: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let isDue = lock.withLock {
            guard isActive, Date.now.timeIntervalSince(lastRead) >= 1 / Self.framesPerSecond else { return false }
            lastRead = .now
            return true
        }
        guard isDue, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let lines = read(buffer)
        let progress: (state: LabelScanProgress, report: Report)? = lock.withLock {
            guard isActive else { return nil }
            // A blurred frame, the bottle turning too fast, is left out.
            scan.addFrame(lines)
            let words = scan.confirmedWords
            let text = words != reportedWords ? scan.confirmedLines() : nil
            reportedWords = words
            let state = LabelScanProgress(lines: scan.confirmedCount, words: words, frames: scan.frames, text: text)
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
}
#endif
