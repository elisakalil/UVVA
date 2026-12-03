import Foundation

/// When the scan of the back label stops on its own (CELLAR-R17): once the camera reads no new word, for long enough
/// and over enough sharp frames for the label to have passed, and not a bottle that only paused. It is quicker when
/// the label has already said what the reading needs (`isCovered`). Otherwise the scan is first offered as done
/// ("Tap to finish"), then finishes a moment later. It never runs past `longest`.
struct LabelScanSettling: Equatable {
    /// With the label's alcohol and its grapes or place read, how long without a new word for it to have passed.
    static let coveredQuiet = 0.5
    /// Without them, how long without a new word before the scan is offered as done.
    static let settleQuiet = 1.0
    /// Once offered as done, how long it waits for a tap, or one more word, before it finishes on its own.
    static let autoFinish = 0.5
    /// The sharp frames read since the last new word, at least: a quiet moment between two frames is not a pause.
    static let quietFrames = 2
    /// Fewer lines than this and the scan is not offered as done, however still it is.
    static let settledMinLines = 6
    /// The longest a scan runs: one that never settles (little text, dim light) finishes with what it read.
    static let longest = 8.0

    enum State: Equatable {
        case scanning
        /// Offered as done: the stop square beats and the title says to tap it.
        case settled
        case finished
    }

    private let started: Date
    private var lastNews: Date
    private var words = 0
    private var frames = 0
    private var framesAtNews = 0
    private var lines = 0

    init(at start: Date) {
        started = start
        lastNews = start
    }

    /// What the scan is sure of after a frame: a change in the words is news, and starts the quiet over.
    mutating func update(lines: Int, words: Int, frames: Int, at now: Date) {
        self.lines = lines
        self.frames = frames
        guard words != self.words else { return }
        self.words = words
        lastNews = now
        framesAtNews = frames
    }

    func state(at now: Date, isCovered: Bool) -> State {
        if now.timeIntervalSince(started) >= Self.longest { return .finished }
        guard frames - framesAtNews >= Self.quietFrames else { return .scanning }
        let quiet = now.timeIntervalSince(lastNews)
        if isCovered, quiet >= Self.coveredQuiet { return .finished }
        guard lines >= Self.settledMinLines, quiet >= Self.settleQuiet else { return .scanning }
        return quiet >= Self.settleQuiet + Self.autoFinish ? .finished : .settled
    }
}
