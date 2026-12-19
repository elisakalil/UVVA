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
    private let logger = Logger(subsystem: "app.uvva", category: "cellar")

    /// `wine` is one the app already knows: the note opens on paper, asking "Rate it again?" when it was rated before
    /// with `ratedVerdict` (CELLAR-R14a).
    /// With `editing`, a saved note of the Cellar opens to be edited, on `wine` as it shows (CELLAR-R27).
    init(wine: Wine? = nil, ratedVerdict: Verdict? = nil, editing: CellarEntry? = nil,
         prepareCamera: any PrepareCameraUseCaseProtocol, readLabel: any ReadLabelUseCaseProtocol,
         readManual: any ReadManualUseCaseProtocol, saveNewNote: any SaveNewNoteUseCaseProtocol,
         maps: (any PalateMapRepository)? = nil, cellar: (any CellarRepository)? = nil,
         catalog: LabelCatalogCache? = nil, readingLog: LabelReadingLog? = nil, readingSettle: Duration = .milliseconds(450),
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
        let catalog = LabelCatalogCache(catalog: labelCatalog)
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
        if case let .read(wine) = result { found = await lookUp(wine) }
        let labelResult: AnalyticsEvent.LabelResult = switch result {
        case .read: .ok
        case .incomplete: .incomplete
        case .failed: .unreadable
        case .notWine: .notAWine
        }
        analytics.track(.labelRead(labelResult))
        flow.labelRead(result)
        show(found)
        readingStage = nil
        isReadingDone = false
        handOverIfScanned()
        if case let .read(wine) = result { suggestPairings(for: wine) }
    }

    public func scanned(_ lines: [LabelLine]) {
        guard !lines.isEmpty else {
            scanNumber += 1
            pendingScanLines = nil
            isScanCovered = false
            return
        }
        guard !isScanCovered else { return }
        pendingScanLines = lines
        guard !isCheckingScan else { return }
        isCheckingScan = true
        Task { await checkScan() }
    }

    /// One check at a time, each on the scan's latest lines: those that came during a check wait for it to end.
    private func checkScan() async {
        defer { isCheckingScan = false }
        while let lines = pendingScanLines, !isScanCovered {
            pendingScanLines = nil
            let scan = scanNumber
            let front = await frontReading?.value ?? []
            let covered = await readLabel.covers(front: front, back: lines)
            if covered, scan == scanNumber { isScanCovered = true }
        }
    }

    /// The note shows the wine at once; the model's dishes join its pairings when they come. Not for a scan only,
    /// which keeps nothing.
    private func suggestPairings(for wine: Wine) {
        guard onScanned == nil, flow.step == .note else { return }
        pairingSuggestion = Task { [weak self, readLabel] in
            let dishes = await readLabel.suggestPairings(for: wine)
            guard let self else { return }
            flow.addSuggestedPairings(dishes, to: wine.id)
            refreshDiagnostics()
        }
    }

    public func tryAgain() {
        frontReading?.cancel()
        frontReading = nil
        frontLines = []
        flow.tryAgain()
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

    public func answerSameWine(_ isSame: Bool) async {
        guard let entry = otherVintage else { return }
        otherVintage = nil
        // Yes: the label's year was read wrong, and the note is the saved one (CELLAR-R13b). No: another vintage.
        guard isSame, let saved = try? await cellar?.entry(entry.id) else { return }
        reopen(saved)
    }

    /// Scan only: once the label (or the form) gives a wine, it goes to whoever asked, once.
    private func handOverIfScanned() {
        guard let onScanned, !hasScanned, flow.step == .note, let wine = flow.wine else { return }
        hasScanned = true
        onScannedPhotos?(wine.id, flow.photoFront, flow.photoBack)
        onScanned(wine)
    }

    /// The last reading, as text, for the debug section of the note.
    private func refreshDiagnostics() {
        readingDebugText = readingLog?.last.map(LabelReadingLog.text)
        readingExport = readingLog?.last?.export
    }

    /// CELLAR-R13d: "Your cellar already has Ponto Forte 2022. Is it the same wine?", on the note of the wine read.
    private func vintageQuestion(_ resources: NewNoteResourcesUIModel) -> NewNoteVintageQuestionUIModel? {
        guard let entry = otherVintage, let saved = entry.vintage, flow.step == .note, !flow.isEditing,
              let read = flow.wine?.vintage else { return nil }
        return NewNoteVintageQuestionUIModel(text: resources.vintageQuestionText("\(entry.name) \(String(saved))"),
                                             sameText: resources.yesText,
                                             otherText: resources.otherVintageText(String(read)))
    }

    private func refresh() {
        var model = uiModel
        NewNotePresentationBuilder(flow: flow, palate: palate, history: history, resources: model.resources)
            .build(into: &model)
        model.isWorking = isWorking
        model.readingStage = readingStage
        model.isReadingDone = isReadingDone
        model.isScanCovered = isScanCovered
        model.frontLines = frontLines
        model.isScanOnly = onScanned != nil
        model.vintageQuestion = vintageQuestion(model.resources)
        model.readingDebugText = readingDebugText
        model.readingExport = readingExport
        model.errorText = errorText
        uiModel = model
    }
}
