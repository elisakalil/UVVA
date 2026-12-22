import Combine
import Core
import Foundation
import Match
import OSLog

/// A new note (CELLAR.md §4): the two label photos, UVVA's reading, "Have you had this wine?" and the save.
@MainActor
public final class NewNoteViewModel: NewNoteViewModelProtocol, Identifiable {
    @Published public private(set) var uiModel = NewNoteUIModel()
    public nonisolated let id = UUID()

    private var flow = NewNoteFlow() { didSet { refresh() } }
    private var isWorking = false { didSet { refresh() } }
    private var errorText: String? { didSet { refresh() } }

    private var palate: PalateMap? { didSet { refresh() } }
    /// CELLAR-R13d: the Cellar's entry for the wine read in another vintage, asked about until answered.
    private var otherVintage: CellarEntry? { didSet { refresh() } }
    private var history: TasteHistory? { didSet { refresh() } }
    private let cellar: (any CellarRepository)?
    private let catalog: LabelCatalogCache?
    private let maps: (any PalateMapRepository)?
    private let prepareCamera: any PrepareCameraUseCaseProtocol
    private let readLabel: any ReadLabelUseCaseProtocol
    private let readManual: any ReadManualUseCaseProtocol
    private let saveNewNote: any SaveNewNoteUseCaseProtocol
    /// The note was kept: the Cellar refreshes the saved wine and says "Note saved".
    private let onSaved: (String) -> Void
    private let analytics: any Analytics
    /// Scan only (FRI-R12a): the wine read from the label is handed over instead of opening on paper.
    private let onScanned: ((Wine) -> Void)?
    /// Scan only: the label photos taken for the wine handed over, so a note saved from it keeps them.
    private let onScannedPhotos: ((_ wineID: String, _ front: Data?, _ back: Data?) -> Void)?
    private var hasScanned = false
    /// The full-size copies of the label photos, held only until they are read.
    private var readingFront: Data?
    private var readingBack: Data?
    /// The back label as the camera read it, moving over it (CELLAR-R17).
    private var backScan: LabelScan?
    /// The front photo's lines, read as soon as it is taken, while the back label is scanned (CELLAR-R17).
    private var frontReading: Task<[LabelLine]?, Never>?
    /// Its lines once read, for the scan to leave the front's words out of the back label's new text.
    private var frontLines: [LabelLine] = [] { didSet { refresh() } }
    /// The label as read so far says what the reading needs: the scan stops as soon as the label has passed.
    private var isScanCovered = false { didSet { refresh() } }
    /// The scan's latest lines, waiting for the check in progress to end; the scan they belong to.
    private var pendingScanLines: [LabelLine]?
    private var isCheckingScan = false
    private var scanNumber = 0
    /// CELLAR-R16b: what the recording has read of the wine so far, shown on the label while it goes on, and the
    /// printed line of the texts the label writes another way.
    private var liveTexts: (values: [String], sources: [String: String]) = ([], [:]) { didSet { refresh() } }
    /// CELLAR-R16f: when the front's texts were first shown: they stay in view for `frontShowing` at least.
    private var frontShownSince: Date?
    private let frontShowing: Duration
    /// The front has all it needs and only waits for its texts to be seen.
    private var isFrontClosing = false
    /// The front label's lines hold the wine's name: the front photo can be taken.
    private var isFrontFound = false { didSet { refresh() } }
    /// CELLAR-R16e: the front's text shows a sign of a wine label: the line says it is reading one.
    private var isFrontWineLike = false { didSet { if isFrontWineLike != oldValue { refresh() } } }
    private var pendingFrontLines: [LabelLine]?
    /// CELLAR-R16c: the friends the wine can be read for, and those it is read for, in the order chosen. Empty when
    /// the scanner is not for friends.
    private var companions: [ScanCompanion] = [] { didSet { refresh() } }
    private var isLoadingCompanions = false { didSet { refresh() } }
    public private(set) var companionIDs: [String] = [] { didSet { refresh() } }
    /// Opened from a friend or a table, one friend at least stays chosen; from the Home, none may be.
    private var keepsOneCompanion = true
    /// From the Home: with friends chosen, the wine read is handed over for them, with its label photos, instead of
    /// opening on paper (CELLAR-R16c).
    private var onReadForCompanions: ((_ wine: Wine, _ friendIDs: [String], _ front: Data?, _ back: Data?) -> Void)?
    private var isCheckingFront = false
    /// CELLAR-R16b: the name the front's lines gave, and when it was first given: the front is found once the same
    /// name holds for `frontConfirmation`, so a word the fast reading got wrong for a frame is never taken for it.
    private var frontCandidate: (name: String, since: Date)?
    /// The front's latest lines, to look again once the name has held long enough.
    private var lastFrontLines: [LabelLine] = []
    private let frontConfirmation: Duration
    private var frontScanNumber = 0
    /// CELLAR-R17: the accurate reads the front gets at most once its name holds, to fill what else it says; 0 finds
    /// the front as soon as the name holds.
    private let frontAttempts: Int
    /// The accurate reads in a row with nothing new that end the front's filling.
    static let quietFrontAttempts = 2
    /// However the reads go, the longest the front's filling takes.
    static let longestFrontFill: Duration = .seconds(3)
    /// The front being filled: the most it has said, the attempts made and those in a row
    /// with nothing new, whether the last check said something new, and the attempts not counted yet (they wait for
    /// the check of their lines).
    private var frontFill: (facts: LabelFacts, attempts: Int, quiet: Int, gained: Bool)?
    private var pendingFrontAttempts = 0
    /// The model's dishes for the wine read, asked once the note shows it (CELLAR-R17).
    private(set) var pairingSuggestion: Task<Void, Never>?
    /// The step "Reading your label" is at, and whether it has come to an end (CELLAR-R17).
    private var readingStage: LabelReadStage? { didSet { refresh() } }
    private var isReadingDone = false { didSet { refresh() } }
    /// How long the full reading line shows before the note opens, so the wait is seen to end.
    private let readingSettle: Duration
    /// What the last reading saw, for the debug section of the note (CELLAR-R17).
    private let readingLog: LabelReadingLog?
    /// The model on the phone, for a typed chip UVVA's lists do not have (CELLAR-R18a).
    private let wordChecker: any ChipWordChecking
    /// The typed chips UVVA took, kept on the phone (CELLAR-R18a).
    private let learnedWords: LearnedChipWords
    private var readingDebugText: String? { didSet { refresh() } }
    private var readingExport: LabelScanExport? { didSet { refresh() } }
    /// The OCR's lines of the last reading, front and back, and where the wine shown came from.
    private var readingOCR: (front: [String], back: [String], changes: [String])? { didSet { refresh() } }
    private var readingSource: String?
    private var producerProof: ProducerProof?
    private var nameProof: NameProof?
    /// CELLAR-R16h: the light and the sharpness of each side, for the debug table.
    private var imageMeasures: [String] = []
    private let logger = Logger(subsystem: "app.uvva", category: "cellar")

    /// `wine` is one the app already knows: the note opens on paper, asking "Rate it again?" when it was rated before
    /// with `ratedVerdict` (CELLAR-R14a).
    /// With `editing`, a saved note of the Cellar opens to be edited, on `wine` as it shows (CELLAR-R27).
    init(wine: Wine? = nil, ratedVerdict: Verdict? = nil, editing: CellarEntry? = nil,
         prepareCamera: any PrepareCameraUseCaseProtocol, readLabel: any ReadLabelUseCaseProtocol,
         readManual: any ReadManualUseCaseProtocol, saveNewNote: any SaveNewNoteUseCaseProtocol,
         maps: (any PalateMapRepository)? = nil, cellar: (any CellarRepository)? = nil,
         catalog: LabelCatalogCache? = nil, readingLog: LabelReadingLog? = nil, readingSettle: Duration = .milliseconds(450),
         frontConfirmation: Duration = .milliseconds(800), frontAttempts: Int = 4,
         frontShowing: Duration = .milliseconds(1500),
         wordChecker: any ChipWordChecking = NoChipWordChecker(), learnedWords: LearnedChipWords = LearnedChipWords(),
         photoFront: Data? = nil, photoBack: Data? = nil,
         onScanned: ((Wine) -> Void)? = nil,
         onScannedPhotos: ((_ wineID: String, _ front: Data?, _ back: Data?) -> Void)? = nil,
         onSaved: @escaping (String) -> Void, analytics: any Analytics = NoopAnalytics()) {
        self.analytics = analytics
        if let wine, let entry = editing {
            flow = NewNoteFlow(editing: wine, verdict: entry.verdict, score: entry.score, note: entry.note,
                               photoFront: entry.photoFront, photoBack: entry.photoBack)
        } else if let wine {
            flow = NewNoteFlow(wine: wine, ratedVerdict: ratedVerdict, photoFront: photoFront, photoBack: photoBack)
        }
        self.readingLog = readingLog
        self.wordChecker = wordChecker
        self.learnedWords = learnedWords
        self.readingSettle = readingSettle
        self.frontShowing = frontShowing
        self.frontConfirmation = frontConfirmation
        self.frontAttempts = frontAttempts
        self.maps = maps
        self.cellar = cellar
        self.catalog = catalog
        self.prepareCamera = prepareCamera
        self.readLabel = readLabel
        self.readManual = readManual
        self.saveNewNote = saveNewNote
        self.onSaved = onSaved
        self.onScanned = onScanned
        self.onScannedPhotos = onScannedPhotos
        refresh()
    }

    public convenience init(wine: Wine? = nil, ratedVerdict: Verdict? = nil,
                            editing: CellarEntry? = nil, cellar: any CellarRepository, maps: any PalateMapRepository,
                            labelCatalog: any LabelCatalogRepository, reader: any LabelReading,
                            structurer: any LabelStructuring, pairer: any PairingSuggesting,
                            wordChecker: any ChipWordChecking = NoChipWordChecker(),
                            camera: any CameraAuthorizing,
                            rewriter: any PalateHistoryRewriting, wines: any WineLookup,
                            now: @escaping () -> Date = Date.init,
                            photoFront: Data? = nil, photoBack: Data? = nil,
                            onScanned: ((Wine) -> Void)? = nil,
                            onScannedPhotos: ((_ wineID: String, _ front: Data?, _ back: Data?) -> Void)? = nil,
                            onSaved: @escaping (String) -> Void, analytics: any Analytics = NoopAnalytics()) {
        let catalog = LabelCatalogCache.shared(for: labelCatalog)
        #if DEBUG
        let readingLog: LabelReadingLog? = LabelReadingLog()
        #else
        let readingLog: LabelReadingLog? = nil
        #endif
        let recalculate = RecalculateMapUseCase(history: maps, rewriter: rewriter, wines: wines)
        self.init(
            wine: wine, ratedVerdict: ratedVerdict, editing: editing,
            prepareCamera: PrepareCameraUseCase(camera: camera),
            readLabel: ReadLabelUseCase(reader: reader, structurer: structurer, pairer: pairer, catalog: catalog,
                                        now: now, log: readingLog),
            readManual: ReadManualUseCase(catalog: catalog, pairer: pairer),
            saveNewNote: SaveNewNoteUseCase(cellar: cellar, catalog: labelCatalog, maps: maps,
                                            recalculate: recalculate, now: now),
            maps: maps, cellar: cellar, catalog: catalog, readingLog: readingLog, wordChecker: wordChecker,
            photoFront: photoFront, photoBack: photoBack,
            onScanned: onScanned, onScannedPhotos: onScannedPhotos, onSaved: onSaved, analytics: analytics)
    }

    public func start() async {
        // The catalog made ready while the camera starts: the first lines read are checked at once.
        if flow.step == .checkingCamera || flow.step == .front { catalog?.prepare() }
        if flow.step == .checkingCamera {
            flow.cameraChecked(await prepareCamera.execute())
        }
        // A wine given (from the Home, a friend or a wine list) that is already in the Cellar (CELLAR-R13b).
        if flow.step == .note { show(await lookUp(flow.wine)) }
        palate = try? await maps?.currentMap()
        if let entries = try? await cellar?.entrySummaries() {
            history = TasteHistory(entries: entries)
        }
    }

    public func capture(_ photo: Data, reading: Data?, scan: LabelScan?) async {
        switch flow.step {
        case .front:
            readingFront = reading
            // Read while the back label is scanned, and the catalog made ready for the scan's checks and the reading.
            frontReading?.cancel()
            frontLines = []
            frontReading = Task { [weak self, readLabel] in
                let lines = await readLabel.readFront(reading ?? photo)
                if !Task.isCancelled { self?.frontLines = lines ?? [] }
                return lines
            }
            Task { [catalog] in _ = try? await catalog?.load() }
        case .back:
            readingBack = reading
            backScan = scan
        default: break
        }
        flow.capture(photo)
        guard flow.step == .reading, let front = flow.photoFront, let back = flow.photoBack else { return }
        // The full-size copies are read when there are; the kept photos otherwise.
        readingStage = nil
        isReadingDone = false
        let frontLines = await frontReading?.value
        frontReading = nil
        let result = await readLabel.execute(front: readingFront ?? front, frontLines: frontLines,
                                             back: readingBack ?? back, backScan: backScan) { [weak self] stage in
            self?.readingStage = stage
        }
        readingFront = nil
        readingBack = nil
        backScan = nil
        refreshDiagnostics()
        if result != .failed {
            // The line fills to the end before the wine shows: a reading that stops at 90% looks stuck.
            isReadingDone = true
            try? await Task.sleep(for: readingSettle)
        }
        var found = CellarMatch()
        if let wine = result.wine { found = await lookUp(wine) }
        let labelResult: AnalyticsEvent.LabelResult = switch result {
        case .read, .readUnsure: .ok
        case .incomplete: .incomplete
        case .failed: .unreadable
        case .notWine: .notAWine
        }
        analytics.track(.labelRead(labelResult))
        // CELLAR-R21: no wine: the scanner reads the front again from scratch, with the notice.
        if result.wine == nil {
            self.frontLines = []
            scannedFront([])
        }
        flow.labelRead(result)
        show(found)
        readingStage = nil
        isReadingDone = false
        handOverIfScanned()
        if let wine = result.wine { suggestPairings(for: wine) }
    }

    public func scanned(_ lines: [LabelLine]) {
        guard !lines.isEmpty else {
            scanNumber += 1
            pendingScanLines = nil
            isScanCovered = false
            return
        }
        pendingScanLines = lines
        guard !isCheckingScan else { return }
        isCheckingScan = true
        Task { await checkScan() }
    }

    /// One check at a time, each on the scan's latest lines: those that came during a check wait for it to end.
    private func checkScan() async {
        defer { isCheckingScan = false }
        while let lines = pendingScanLines {
            pendingScanLines = nil
            let scan = scanNumber
            let front = await frontReading?.value ?? []
            if !isScanCovered {
                let covered = await readLabel.covers(front: front, back: lines)
                if covered, scan == scanNumber { isScanCovered = true }
            }
            // The chips grow with what the back label adds (CELLAR-R16b).
            if let facts = await readLabel.identify(front + lines), scan == scanNumber {
                let texts = NewNoteLiveChips.build(facts)
                let sources = await readLabel.sources(of: texts, in: front + lines)
                if scan == scanNumber { liveTexts = (texts, sources) }
            }
        }
    }

    /// CELLAR-R16c: the friends are being read and `offerCompanions` will bring them: the row shows at once, loading.
    public func awaitCompanions() { isLoadingCompanions = true }

    /// CELLAR-R16c: the friends the scanned wine can be read for, `selected` already chosen (the friend or the table
    /// the scanner was opened from).
    /// `keepsOne`: from a friend or a table, the last friend chosen stays; from the Home, all may be taken out.
    /// `onReadFor`: from the Home, where the wine goes when friends are chosen.
    public func offerCompanions(_ all: [ScanCompanion], selected: [String], keepsOne: Bool = true,
                                onReadFor: ((_ wine: Wine, _ friendIDs: [String], _ front: Data?, _ back: Data?) -> Void)? = nil) {
        keepsOneCompanion = keepsOne
        onReadForCompanions = onReadFor
        var all = all
        // The ones chosen are always offered, even when the list does not have them.
        for id in selected where !all.contains(where: { $0.id == id }) {
            all.append(ScanCompanion(id: id, name: id))
        }
        companions = all
        companionIDs = selected.filter { id in all.contains { $0.id == id } }
        isLoadingCompanions = false
    }

    /// The friends chosen elsewhere in the scan (WINELIST-R06): those already chosen keep their order.
    public func chooseCompanions(_ ids: Set<String>) {
        let kept = companionIDs.filter(ids.contains)
        let chosen = kept + companions.map(\.id).filter { ids.contains($0) && !kept.contains($0) }
        guard chosen != companionIDs, !chosen.isEmpty || !keepsOneCompanion else { return }
        companionIDs = chosen
    }

    /// Chooses a friend, or takes them out; the last one stays: a wine for friends is read for one at least.
    public func toggleCompanion(_ id: String) {
        guard companions.contains(where: { $0.id == id }) else { return }
        if let index = companionIDs.firstIndex(of: id) {
            guard companionIDs.count > 1 || !keepsOneCompanion else { return }
            companionIDs.remove(at: index)
        } else {
            companionIDs.append(id)
        }
    }

    public func scannedFront(_ lines: [LabelLine]) {
        guard !lines.isEmpty else {
            frontScanNumber += 1
            imageMeasures = []
            pendingFrontLines = nil
            frontCandidate = nil
            frontFill = nil
            pendingFrontAttempts = 0
            lastFrontLines = []
            isFrontFound = false
            isFrontWineLike = false
            liveTexts = ([], [:])
            frontShownSince = nil
            isFrontClosing = false
            return
        }
        guard !isFrontFound else { return }
        pendingFrontLines = lines
        lastFrontLines = lines
        guard !isCheckingFront else { return }
        isCheckingFront = true
        Task { await checkFront() }
    }

    /// As the back label's checks: one at a time, on the latest lines. The front is found once its lines name the
    /// wine and prove it is one.
    private func checkFront() async {
        defer { isCheckingFront = false }
        while let lines = pendingFrontLines, !isFrontFound {
            pendingFrontLines = nil
            let scan = frontScanNumber
            // One reading of the lines for every check: what they say, a sign of a label, a named wine.
            guard let check = await readLabel.checkFront(lines), scan == frontScanNumber else { continue }
            isFrontWineLike = check.hasSign
            // CELLAR-R16f: the name and one field that proves a wine, known to the catalog or not; nothing is shown of
            // the front before, and all it says from then on.
            guard check.facts.hasName, check.isLabel else {
                frontCandidate = nil
                continue
            }
            let sources = await readLabel.sources(of: check.texts, in: lines)
            guard scan == frontScanNumber, !isFrontFound else { continue }
            liveTexts = (check.texts, sources)
            if frontShownSince == nil { frontShownSince = .now }
            if isFrontClosing { continue }
            // CELLAR-R16b: and only once the name holds: the same name read again a moment later (by then the
            // accurate reading has gone over the frame too).
            guard isConfirmed(check.facts) else { continue }
            if frontAttempts == 0 || Self.isFrontComplete(check.facts) {
                findFront()
                continue
            }
            // CELLAR-R17: the name holds; a few accurate reads more fill what else the front says.
            if var fill = frontFill {
                if Self.filled(check.facts) > Self.filled(fill.facts) {
                    fill.facts = check.facts
                    fill.gained = true
                }
                frontFill = fill
            } else {
                frontFill = (check.facts, 0, 0, false)
                let scan = frontScanNumber
                Task { [weak self] in
                    try? await Task.sleep(for: Self.longestFrontFill)
                    guard let self, scan == self.frontScanNumber, self.frontFill != nil, !self.isFrontFound else { return }
                    self.findFront()
                }
            }
        }
        countFrontAttempts()
    }

    public func imageMeasured(_ summary: String) { imageMeasures.append(summary) }

    public func frontAttempted() {
        guard frontFill != nil, !isFrontFound else { return }
        pendingFrontAttempts += 1
        // An attempt that brought lines is counted once they are checked.
        if !isCheckingFront { countFrontAttempts() }
    }

    /// CELLAR-R17: the attempts made: the front is found once it is complete, two in a row said nothing new, or all
    /// of them are spent.
    private func countFrontAttempts() {
        while pendingFrontAttempts > 0, var fill = frontFill, !isFrontFound {
            pendingFrontAttempts -= 1
            fill.attempts += 1
            fill.quiet = fill.gained ? 0 : fill.quiet + 1
            fill.gained = false
            frontFill = fill
            if fill.attempts >= frontAttempts || fill.quiet >= Self.quietFrontAttempts { findFront() }
        }
        pendingFrontAttempts = 0
    }

    /// The front is read: found at once, or as soon as its texts have been in view long enough to be seen.
    private func findFront() {
        guard !isFrontFound, !isFrontClosing else { return }
        frontFill = nil
        pendingFrontAttempts = 0
        let shown = Duration.seconds(Date.now.timeIntervalSince(frontShownSince ?? .now))
        guard shown < frontShowing else {
            isFrontFound = true
            return
        }
        isFrontClosing = true
        let scan = frontScanNumber
        Task { [weak self, frontShowing] in
            try? await Task.sleep(for: frontShowing - shown)
            guard let self, scan == self.frontScanNumber else { return }
            self.isFrontClosing = false
            self.isFrontFound = true
        }
    }

    /// What a front can say in full: the name, the producer, the vintage and where it is from.
    static func isFrontComplete(_ facts: LabelFacts) -> Bool {
        facts.hasName && facts.producer != nil && facts.vintage != nil
            && (facts.appellation != nil || facts.region != nil)
    }

    /// How much the facts say: the fields filled.
    static func filled(_ facts: LabelFacts) -> Int {
        [facts.name != nil, facts.producer != nil, facts.vintage != nil, facts.appellation != nil,
         facts.region != nil, facts.country != nil, !facts.grapes.isEmpty, facts.alcohol != nil,
         facts.designation != nil, facts.type != nil].filter { $0 }.count
    }

    /// The same name as the last check, given `frontConfirmation` ago; otherwise it is kept as the one to confirm,
    /// and the lines are looked at again once that time has passed, new lines or not.
    private func isConfirmed(_ facts: LabelFacts) -> Bool {
        guard frontConfirmation > .zero else { return true }
        let name = WineText.tokens([facts.name, facts.producerProof?.isGuess == true ? nil : facts.producer].compactMap { $0 }.joined(separator: " "))
            .joined(separator: " ")
        let now = Date.now
        if let candidate = frontCandidate, candidate.name == name {
            let held = Duration.seconds(now.timeIntervalSince(candidate.since))
            if held >= frontConfirmation { return true }
        } else {
            frontCandidate = (name, now)
        }
        let scan = frontScanNumber
        Task { [weak self, frontConfirmation] in
            try? await Task.sleep(for: frontConfirmation)
            guard let self, scan == self.frontScanNumber, !self.isFrontFound, !self.lastFrontLines.isEmpty else { return }
            self.scannedFront(self.lastFrontLines)
        }
        return false
    }

    /// The note shows the wine at once; the model's dishes join its pairings when they come. Not for a scan only,
    /// which keeps nothing.
    private func suggestPairings(for wine: Wine) {
        guard onScanned == nil, !readsForCompanions, flow.step == .note else { return }
        pairingSuggestion = Task { [weak self, readLabel] in
            let dishes = await readLabel.suggestPairings(for: wine)
            guard let self else { return }
            flow.addSuggestedPairings(dishes, to: wine.id)
            refreshDiagnostics()
        }
    }

    public func fillInByHand() {
        errorText = nil
        flow.fillInByHand()
    }

    public func updateManual(_ field: NewNoteField, text: String) { flow.manual[field] = text }

    /// Tapping the chosen type again clears it.
    public func pickType(_ type: String) { flow.manual.type = flow.manual.type == type ? nil : type }

    public func manualChipOptions(for field: NewNoteManualChipField) async -> [String] {
        let learned = field.wordKind.map(learnedWords.words) ?? []
        guard let prepared = try? await catalog?.load() else { return learned }
        let wines = prepared.wines
        let options = await Task.detached(priority: .userInitiated) { field.options(in: wines) }.value
        return learned.adding(options)
    }

    public func validateManualChip(_ typed: String, for field: NewNoteManualChipField) async -> ChipWordResult {
        guard let kind = field.wordKind else { return .rejected(.notAWord) }
        return await validate(typed, as: kind, known: await manualChipOptions(for: field)) {
            field == .notes ? WineCatalogText.notes($0) : $0
        }
    }

    public func chooseManual(_ values: [String], for field: NewNoteManualChipField) {
        errorText = nil
        flow.manual.choose(values, for: field)
    }

    public func removeManual(_ value: String, from field: NewNoteManualChipField) { flow.manual.remove(value, from: field) }

    public func pickOakAging(_ aging: OakAging) {
        errorText = nil
        flow.manual.pick(aging)
    }

    public func addAward(_ award: WineAward) { flow.manual.add(award) }

    public func removeAward(_ award: WineAward) { flow.manual.remove(award) }

    public func continueManual() async {
        guard flow.canContinueManual, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let wine = try await readManual.execute(flow.manual.facts)
            errorText = nil
            let found = await lookUp(wine)
            flow.manualRead(wine)
            show(found)
            handOverIfScanned()
        } catch ReadManualUseCase.Failure.noMapBasis {
            // CELLAR-R23a: what was chosen matches no wine of that type in the catalog.
            errorText = uiModel.resources.mapBasisText
        } catch {
            logger.error("Wine not read by hand: \(error.localizedDescription, privacy: .public)")
            errorText = uiModel.resources.manualErrorText
        }
    }

    public func replacePhoto(_ photo: Data, side: NewNotePhotoSide) { flow.replacePhoto(photo, side: side) }

    public func answer(hasTasted: Bool) {
        errorText = nil
        flow.answer(hasTasted: hasTasted)
    }

    public func pick(_ verdict: Verdict) {
        errorText = nil
        flow.pick(verdict)
    }

    public func rate(_ verdict: Verdict, score: Int?) {
        errorText = nil
        flow.rate(verdict, score: score)
    }

    public func updateNote(_ text: String) { flow.note = text }

    public func chipOptions(for field: NewNoteChipField) async -> [String] {
        let learned = learnedWords.words(field.wordKind)
        guard let prepared = try? await catalog?.load() else { return learned }
        let wines = prepared.wines
        let options = await Task.detached(priority: .userInitiated) { field.options(in: wines) }.value
        return learned.adding(options)
    }

    public func validateChip(_ typed: String, for field: NewNoteChipField) async -> ChipWordResult {
        await validate(typed, as: field.wordKind, known: await chipOptions(for: field)) {
            field == .notes ? WineCatalogText.notes($0) : $0
        }
    }

    public func addChip(_ value: String, to field: NewNoteChipField) { flow.addChip(value, to: field) }

    /// A typed chip (CELLAR-R18a): the lists first, then the model; a word only the model knew is kept on the phone.
    private func validate(_ typed: String, as kind: ChipWordKind, known: [String],
                          display: @escaping @Sendable (String) -> String) async -> ChipWordResult {
        // Every aroma UVVA names, also those no wine on the phone has yet.
        let known = kind == .aroma ? known.adding(AromaVocabulary.common.values.sorted()) : known
        let validator = ChipWordValidator(known: known, kind: kind, display: display)
        let result = await validator.validate(typed, checker: wordChecker)
        // A word of the list comes back as the list writes it; any other was taken by the model.
        if case let .accepted(word) = result, !known.contains(word) { learnedWords.learn(word, as: kind) }
        return result
    }

    public func setIntensity(_ value: Double, for axis: PalateAxis) { flow.setIntensity(value, for: axis) }

    public func save() async {
        guard !isWorking else { return }
        guard let draft = flow.draft else {
            if flow.needsVerdict { errorText = uiModel.resources.verdictRequiredText }
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            try await saveNewNote.execute(draft)
            // The wine may be new to the catalog: the next scanner reads it.
            catalog?.invalidate()
            analytics.track(.noteSaved(verdict: draft.verdict,
                                       hasPhoto: draft.photoFront != nil || draft.photoBack != nil,
                                       hasText: !(draft.note ?? "").isEmpty, isUpdate: draft.replacesNote))
            onSaved(draft.wine.id)
        } catch {
            logger.error("New note not saved: \(error.localizedDescription, privacy: .public)")
            errorText = uiModel.resources.saveErrorText
        }
    }

    /// What the Cellar has of a wine read, typed or given (CELLAR-R13a).
    private struct CellarMatch {
        /// The wine itself: by its wineKey, or by its name and producer.
        var saved: CellarEntry?
        /// The same name and producer in another vintage, when the wine itself is not there (CELLAR-R13d).
        var otherVintage: CellarEntry?
    }

    /// Nothing for a note being edited, and for a scan only, which keeps nothing.
    private func lookUp(_ wine: Wine?) async -> CellarMatch {
        guard onScanned == nil, !flow.isEditing, let wine, let cellar else { return CellarMatch() }
        if let entry = try? await cellar.entry(wine.id) { return CellarMatch(saved: entry) }
        guard let summaries = try? await cellar.entrySummaries() else { return CellarMatch() }
        if let summary = summaries.first(where: { $0.isSameWine(as: wine) }) {
            return CellarMatch(saved: try? await cellar.entry(summary.id))
        }
        // Of several vintages, the one kept last.
        let other = summaries.filter { $0.isAnotherVintage(of: wine) }.max { $0.updatedAt < $1.updatedAt }
        return CellarMatch(otherVintage: other)
    }

    /// The saved note opens (CELLAR-R13b); without it, another vintage is asked about (CELLAR-R13d).
    private func show(_ found: CellarMatch) {
        if let saved = found.saved {
            reopen(saved)
        } else if flow.step == .note {
            otherVintage = found.otherVintage
        }
    }

    /// CELLAR-R13b: a wine already in the Cellar opens as its saved note, to be edited (CELLAR-R27): its verdict,
    /// score and note, its own copy of the wine with what was just read behind it, and the photos just taken in
    /// place of the old ones. Saving updates that entry, never a second one.
    private func reopen(_ entry: CellarEntry?) {
        guard let entry, flow.step == .note, let wine = flow.wine else { return }
        flow = NewNoteFlow(editing: entry.wine(over: wine), verdict: entry.verdict, score: entry.score,
                           note: entry.note, photoFront: flow.photoFront ?? entry.photoFront,
                           photoBack: flow.photoBack ?? entry.photoBack)
    }

    public func confirmProducer(_ producer: String) async {
        await settle { $0.confirmProducer(producer) }
    }

    public func confirmName(_ name: String) async { await settle { $0.confirmName(name) } }

    private func settle(_ change: (inout NewNoteFlow) -> Void) async {
        let read = flow.wine?.id
        change(&flow)
        // Another name or producer, another wine: the Cellar may have this one (CELLAR-R13).
        guard let wine = flow.wine, wine.id != read else { return }
        otherVintage = nil
        let found = await lookUp(wine)
        guard flow.wine?.id == wine.id else { return }
        show(found)
    }

    public func answerSameWine(_ isSame: Bool) async {
        guard let entry = otherVintage else { return }
        otherVintage = nil
        // Yes: the label's year was read wrong, and the note is the saved one (CELLAR-R13b). No: another vintage.
        guard isSame, let saved = try? await cellar?.entry(entry.id) else { return }
        reopen(saved)
    }

    /// Scan only: once the label (or the form) gives a wine, it goes to whoever asked, once.
    /// The wine read for friends chosen at the Home goes to them (CELLAR-R16c), as a scan only would.
    private var readsForCompanions: Bool { onReadForCompanions != nil && !companionIDs.isEmpty }

    private func handOverIfScanned() {
        if readsForCompanions, let onReadForCompanions, !hasScanned, flow.step == .note, let wine = flow.wine {
            hasScanned = true
            onReadForCompanions(wine, companionIDs, flow.photoFront, flow.photoBack)
            return
        }
        guard let onScanned, !hasScanned, flow.step == .note, let wine = flow.wine else { return }
        hasScanned = true
        onScannedPhotos?(wine.id, flow.photoFront, flow.photoBack)
        onScanned(wine)
    }

    /// What the note shows of the wine, field by field, for the "considered" table.
    private static func consideredRows(_ wine: Wine, source: String?, proof: ProducerProof?,
                                       nameProof: NameProof?) -> [NewNoteReadingRow] {
        let rows: [(String, String?)] = [
            ("Origem", source), ("Nome", wine.name),
            ("Nome por", nameProof.map(Self.proofText)), ("Produtor", wine.producer),
            ("Produtor por", proof.map(Self.proofText)),
            ("Safra", wine.vintage.map(String.init)), ("Tipo", wine.type), ("Denominação", wine.appellation),
            ("Região", wine.region), ("País", wine.country), ("Castas", wine.grapes.joined(separator: ", ")),
            ("Teor", wine.alcohol.map { "\($0)%" }), ("Classificação", wine.classification),
            ("Designação", wine.designation), ("Prêmios", wine.awards.map(\.text).joined(separator: ", ")),
            ("Madeira", wine.oakAging.map(\.rawValue)), ("Harmonizações", wine.pairings.joined(separator: ", ")),
            ("Notas", wine.note)
        ]
        return rows.map { NewNoteReadingRow(label: $0.0, value: ($0.1?.isEmpty ?? true) ? "—" : $0.1!) }
    }

    /// CELLAR-R17c: how the producer was told, for the debug table.
    private static func proofText(_ proof: ProducerProof) -> String {
        switch proof {
        case .bottledBy: "\"engarrafado por\" no rótulo"
        case .catalog: "produtor do catálogo escrito no rótulo"
        case .site: "site no rótulo"
        case .company: "nome da empresa no verso"
        case .brand: "marca de um só produtor no catálogo, a confirmar"
        case .likely: "palpite, a confirmar"
        }
    }

    private static func proofText(_ proof: NameProof) -> String {
        switch proof {
        case .own: "texto próprio do rótulo"
        case .doubtful: "dois textos possíveis, a confirmar"
        case .grape: "casta (sem nome próprio)"
        case .place: "lugar (sem nome próprio)"
        case .producer: "produtor (sem nome próprio)"
        }
    }

    /// The last reading, as text, for the debug section of the note.
    private func refreshDiagnostics() {
        readingDebugText = readingLog?.last.map(LabelReadingLog.text)
        readingExport = readingLog?.last?.export
        if let entry = readingLog?.last {
            producerProof = entry.producerProof
            nameProof = entry.nameProof
            readingSource = entry.match.map { "Catálogo: \($0)" } ?? "Lido do rótulo (fora do catálogo)"
            readingOCR = (entry.ocrFront, entry.ocrBack, entry.wordChanges)
        }
    }

    /// CELLAR-R13d: "Your cellar already has Ponto Forte 2022. Is it the same wine?", on the note of the wine read.
    private func vintageQuestion(_ resources: NewNoteResourcesUIModel) -> NewNoteVintageQuestionUIModel? {
        guard let entry = otherVintage, let saved = entry.vintage, flow.step == .note, !flow.isEditing,
              let read = flow.wine?.vintage else { return nil }
        return NewNoteVintageQuestionUIModel(text: resources.vintageQuestionText("\(entry.name) \(String(saved))"),
                                             sameText: resources.yesText,
                                             otherText: resources.otherVintageText(String(read)))
    }

    /// The chosen first, in the order chosen; then the others, by name.
    private static func companionRows(_ all: [ScanCompanion], selected: [String]) -> [NewNoteCompanionUIModel] {
        let chosen = selected.compactMap { id in all.first { $0.id == id } }
        let others = all.filter { !selected.contains($0.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return (chosen + others).map { companion in
            let initials = companion.name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init)
                .joined().uppercased()
            return NewNoteCompanionUIModel(id: companion.id, name: companion.name, initials: initials,
                                           photo: companion.photo, isSelected: selected.contains(companion.id))
        }
    }

    private func refresh() {
        var model = uiModel
        NewNotePresentationBuilder(flow: flow, palate: palate, history: history, resources: model.resources)
            .build(into: &model)
        model.isWorking = isWorking
        model.readingStage = readingStage
        model.isReadingDone = isReadingDone
        model.isScanCovered = isScanCovered
        model.isFrontFound = isFrontFound
        model.isFrontWineLike = isFrontWineLike || isFrontFound
        model.isNotIdentified = flow.isNotIdentified
        model.liveChips = liveTexts.values
        model.liveSources = liveTexts.sources
        model.companions = Self.companionRows(companions, selected: companionIDs)
        model.isLoadingCompanions = isLoadingCompanions
        model.frontLines = frontLines
        model.isScanOnly = onScanned != nil || readsForCompanions
        model.vintageQuestion = vintageQuestion(model.resources)
        model.readingDebugText = readingDebugText
        if flow.step == .note, let readingOCR, let wine = flow.wine {
            model.readingOCRRows = [
                NewNoteReadingRow(label: "Frente", value: readingOCR.front.isEmpty ? "—" : readingOCR.front.joined(separator: "\n")),
                NewNoteReadingRow(label: "Verso", value: readingOCR.back.isEmpty ? "—" : readingOCR.back.joined(separator: "\n")),
                // CELLAR-R17: the words put right (→) and the lines dropped as noise (✕) before the parser.
                NewNoteReadingRow(label: "Palavras", value: readingOCR.changes.isEmpty ? "—" : readingOCR.changes.joined(separator: "\n")),
                NewNoteReadingRow(label: "Imagem", value: imageMeasures.isEmpty ? "—" : imageMeasures.joined(separator: "\n"))
            ]
            model.readingConsideredRows = Self.consideredRows(wine, source: readingSource, proof: producerProof,
                                                             nameProof: nameProof)
        }
        model.readingExport = readingExport
        model.errorText = errorText
        uiModel = model
    }
}
