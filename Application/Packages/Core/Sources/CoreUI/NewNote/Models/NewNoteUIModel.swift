import Core
import Foundation

public struct NewNoteUIModel {
    var step = NewNoteStep.checkingCamera
    /// Scan only (FRI-R12a): the note never opens on paper; the wine is handed over once read.
    var isScanOnly = false

    // MARK: Camera
    var captureTitle = ""
    var captureSteps: [NewNoteCaptureStepUIModel] = []
    /// The back photo, held still while it is read.
    var readingPhoto: Data?
    /// The step the reading is at, nil before it starts; done once it has an answer (CELLAR-R17).
    var readingStage: LabelReadStage?
    var isReadingDone = false
    /// The label as read so far (the front, and the back label's lines the scan is sure of) says what the reading
    /// needs: the scan stops as soon as the label has passed (CELLAR-R17).
    var isScanCovered = false
    /// CELLAR-R16b: the recording found the wine's name on the front: the front photo is taken on its own.
    var isFrontFound = false
    /// CELLAR-R16e: the front's text shows a sign of a wine label, before it is found.
    var isFrontWineLike = false
    /// CELLAR-R21: the last reading found no wine: the scanner says so, with "Fill in by hand".
    var isNotIdentified = false
    /// CELLAR-R16b, R16f: what the recording has read so far, each pointed at on the label: name, place, vintage,
    /// grapes, alcohol. On the front, from the moment it gives the name and what proves a wine.
    var liveChips: [String] = []
    /// The printed line of the values the label writes another way.
    var liveSources: [String: String] = [:]
    /// CELLAR-R16c: the friends the wine can be read for, the chosen first; empty when the scanner is not for friends.
    var companions: [NewNoteCompanionUIModel] = []
    /// They are being read: the row holds its place, a ring turning where the `+` will be.
    var isLoadingCompanions = false
    /// The front label's lines, once read: their words in the scan's frame are not new text of the back label.
    var frontLines: [LabelLine] = []

    // MARK: By hand
    var manualFields: [NewNoteManualFieldUIModel] = []
    var types: [NewNoteTypeUIModel] = []
    /// Region, appellation, legal term, grapes and notes, chosen from the catalog's lists.
    var manualChipRows: [NewNoteManualChipRowUIModel] = []
    var oakAgings: [NewNoteOakUIModel] = []
    /// The woods, once some time in wood is chosen.
    var oakWoodsRow: NewNoteManualChipRowUIModel?
    var awards: [NewNoteAwardUIModel] = []
    /// Why there is no map yet (CELLAR-R23a); nil once there is a base for it.
    var mapBasisHint: String?
    var canContinue = false

    // MARK: The note
    var title = ""
    var wine: Wine?
    var palate: PalateMap?
    /// The wine on paper, as the saved note shows it too.
    var content: NotePaperContent?
    var facts: [NoteFactUIModel] = []
    var tasting = NewNoteTasting.asking
    /// A wine from the Home rated before: the first question is "Rate it again?" (CELLAR-R14a).
    var isRatedBefore = false
    /// The verdict the note goes in with as it stands: the one given here, or the one a wine rated before keeps.
    var currentVerdict: Verdict?
    /// The score that goes with it, 0 to 5.
    var currentScore: Int?
    var verdicts: [NoteVerdictUIModel] = []
    var draftNote = ""
    var canSave = false
    /// A saved note opened to be edited (CELLAR-R27): its button is "Save to cellar"; a new note's is "Add to cellar".
    var isEditing = false
    /// CELLAR-R13d: the Cellar has the wine in another vintage; nil once answered.
    var vintageQuestion: NewNoteVintageQuestionUIModel?
    var photoFront: Data?
    var photoBack: Data?
    var findURL: URL?

    /// What the label reading saw at each step, in debug builds (CELLAR-R17).
    var readingDebugText: String?
    /// At the end of the note of a wine just scanned: what the OCR read, and what the note shows after the cleaning,
    /// the parser and the catalog.
    /// CELLAR-R17c, R17d: what to ask about the wine read, the name before the producer.
    var doubt: LabelDoubt?
    var readingOCRRows: [NewNoteReadingRow] = []
    var readingConsideredRows: [NewNoteReadingRow] = []
    /// The reading as the camera gave it, to replay it in a test: made into JSON only when it is exported.
    var readingExport: LabelScanExport?

    var isWorking = false
    var errorText: String?
    var resources = NewNoteResourcesUIModel()
}

/// A row of the note's reading tables: what it is, and its value.
struct NewNoteReadingRow: Equatable, Identifiable {
    var label: String
    var value: String
    var id: String { label }
}
