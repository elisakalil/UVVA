import Foundation

/// When the scan of the back label stops on its own (CELLAR-R17): once the camera reads no new word, for long enough
/// and over enough sharp frames for the label to have passed, and not a bottle that only paused. It is quicker when
/// the label has already said what the reading needs (`isCovered`). Otherwise the scan is first offered as done, then
/// finishes a moment later. Only new text, a bottle really turned, moves it on: until then it waits, up to
/// `longestUnturned`; once turned, it never runs past `longest`.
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
    /// The longest a scan runs once the bottle has turned: one that never settles (little text, dim light) finishes
    /// with what it read.
    static let longest = 8.0
    /// The new words of the back label it takes, at least, before the scan may end on its own: the front, still in
    /// view as the back begins, brings none (its words are left out), so the bottle has to turn first.
    static let minNewWords = 6
    /// The shortest a scan runs before it ends on its own: no back label passes the camera in less.
    static let shortest = 1.5
    /// Without the new words of a turned bottle, the longest it waits before it ends with what it has: a back label
    /// that barely shows is still waited for, never cut at `longest`.
    static let longestUnturned = 20.0
    /// CELLAR-R17: once turned, the accurate reads it gives the back label at most (two or three a second): then it
    /// finishes with what it has, quickly.
    static let backAttempts = 6
    /// The accurate reads in a row with no new word that end it, once the label has said what the reading needs.
    static let quietAttempts = 2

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
    /// When the new words first made a turned bottle (`minNewWords`): `longest` counts from then.
    private var turnedAt: Date?
    /// The accurate reads since the bottle turned, and those in a row that brought no new word.
    private var attempts = 0
    private var quietAttempts = 0

    /// CELLAR-R16f: the bottle has turned: the back label's own words are in view.
    var hasTurned: Bool { turnedAt != nil }

    init(at start: Date) {
        started = start
        lastNews = start
    }

    /// What the scan is sure of after a frame: a change in the words is news, and starts the quiet over.
    /// `isFine`: an accurate read, one attempt of the turned bottle's budget (`backAttempts`).
    mutating func update(lines: Int, words: Int, frames: Int, at now: Date, isFine: Bool = false) {
        self.lines = lines
        self.frames = frames
        let isNews = words != self.words
        if isFine, turnedAt != nil {
            attempts += 1
            quietAttempts = isNews ? 0 : quietAttempts + 1
        }
        guard isNews else { return }
        self.words = words
        lastNews = now
        framesAtNews = frames
        if turnedAt == nil, words >= Self.minNewWords { turnedAt = now }
    }

    func state(at now: Date, isCovered: Bool) -> State {
        let running = now.timeIntervalSince(started)
        // The bottle has not turned yet: the front's text is no back label, however much the reading says it covers.
        guard let turnedAt, running >= Self.shortest else {
            return turnedAt == nil && running >= Self.longestUnturned ? .finished : .scanning
        }
        if now.timeIntervalSince(turnedAt) >= Self.longest { return .finished }
        // CELLAR-R17: the attempts' budget: the label said what the reading needs and two reads found nothing new, or
        // every attempt is spent.
        if isCovered, quietAttempts >= Self.quietAttempts { return .finished }
        if attempts >= Self.backAttempts { return .finished }
        guard frames - framesAtNews >= Self.quietFrames else { return .scanning }
        let quiet = now.timeIntervalSince(lastNews)
        if isCovered, quiet >= Self.coveredQuiet { return .finished }
        guard lines >= Self.settledMinLines, quiet >= Self.settleQuiet else { return .scanning }
        return quiet >= Self.settleQuiet + Self.autoFinish ? .finished : .settled
    }
}
