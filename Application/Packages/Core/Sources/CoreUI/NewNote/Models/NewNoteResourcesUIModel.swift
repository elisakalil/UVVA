import Core
import Foundation

struct NewNoteResourcesUIModel {
    /// The words of the wine on paper, shared with the saved note.
    var paper = NotePaperResources()
    /// The rating under the photos and its sheet.
    var rating = NoteRatingResources()

    // MARK: Photos (CELLAR-R16, R17): a word or two, the motion says the rest
    /// CELLAR-R16b: the camera speaks as it records, one line at a time, in place of the steps: looking for a wine,
    /// none yet, reading the front, then turning the bottle for the back label.
    var frontTitleText = String(localized: "Looking for a wine", bundle: .module)
    var frontReadingText = String(localized: "Reading… hold steady", bundle: .module)
    /// The front read: the bottle is turned, and the back label is read under the same line.
    var turnBottleText = String(localized: "Turn the bottle, let’s read the label", bundle: .module)
    /// CELLAR-R16b: the small words beside the label as the bottle is to be turned.
    var turnCueText = String(localized: "Now the back", bundle: .module)
    /// CELLAR-R16e: no wine after a while: the camera says so, with "Fill in by hand" in the middle of the screen.
    /// CELLAR-R16h: the picture holds the reading back.
    var tooDarkText = String(localized: "It’s dark here. Try somewhere brighter", bundle: .module)
    var shakyText = String(localized: "Hold steady, the picture is blurry", bundle: .module)
    var frontNoLabelText = String(localized: "No wine found yet", bundle: .module)
    /// CELLAR-R21: the reading found no wine: the scanner says so, with "Fill in by hand" in the middle.
    var notIdentifiedText = String(localized: "I couldn’t identify this wine", bundle: .module)
    var backTitleText = String(localized: "Now the back", bundle: .module)
    /// CELLAR-R16c: who the wine is read for, over the camera, and the list to choose them.
    var companionsLabelText = String(localized: "For", bundle: .module)
    var companionsTitleText = String(localized: "Who’s the wine for?", bundle: .module)
    /// CELLAR-R16c: the line while the list of friends is open: the reading waits.
    var companionsWaitingText = String(localized: "Waiting for you to choose who’s drinking", bundle: .module)
    var companionsYouText = String(localized: "You", bundle: .module)
    var companionsChooseText = String(localized: "Choose friends", bundle: .module)
    var companionsLoadingText = String(localized: "Loading friends", bundle: .module)
    var companionsDoneText = String(localized: "Done", bundle: .module)
    func companionsChosen(_ count: Int) -> String {
        count == 1 ? String(localized: "You and 1 friend", bundle: .module)
                   : String(localized: "You and \(count) friends", bundle: .module)
    }
    func scannedLinesText(_ count: Int) -> String {
        count == 1 ? String(localized: "1 line", bundle: .module)
            : String(localized: "\(count) lines", bundle: .module)
    }
    var readingTitleText = String(localized: "Building the wine’s profile", bundle: .module)
    var frontStepText = String(localized: "Front", bundle: .module)
    var backStepText = String(localized: "Back label", bundle: .module)
    var shutterText = String(localized: "Take photo", bundle: .module)
    var libraryText = String(localized: "Choose from library", bundle: .module)
    var cameraUnavailableText = String(localized: "No camera on this device", bundle: .module)

    // MARK: Messages (CELLAR-R21, R22)
    var fillInByHandText = String(localized: "Fill in by hand", bundle: .module)
    var deniedTitleText = String(localized: "The camera is off", bundle: .module)
    var deniedBodyText = String(localized: "UVVA needs the camera to read labels. Turn it on in Settings, or add the wine by hand.", bundle: .module)
    var openSettingsText = String(localized: "Open Settings", bundle: .module)

    // MARK: By hand (CELLAR-R23)
    var manualBodyText = String(localized: "Type the name and choose the rest from the lists. The type and one more detail draw the map.", bundle: .module)
    var nameFieldText = String(localized: "Name", bundle: .module)
    var producerFieldText = String(localized: "Producer", bundle: .module)
    var regionFieldText = String(localized: "Region", bundle: .module)
    var vintageFieldText = String(localized: "Vintage", bundle: .module)
    var grapeFieldText = String(localized: "Grape", bundle: .module)
    var typeFieldText = String(localized: "Type", bundle: .module)
    var alcoholFieldText = String(localized: "Alcohol", bundle: .module)
    var alcoholPromptText = String(localized: "% vol", bundle: .module)
    var alcoholHintText = String(localized: "Between 4.5 and 23% vol", bundle: .module)
    var appellationFieldText = String(localized: "Appellation", bundle: .module)
    var designationFieldText = String(localized: "Legal term", bundle: .module)
    var notesFieldText = String(localized: "Tasting notes", bundle: .module)
    var oakFieldText = String(localized: "Time in oak", bundle: .module)
    var woodFieldText = String(localized: "Wood", bundle: .module)
    var awardsFieldText = String(localized: "Awards", bundle: .module)
    var removeText = String(localized: "Remove", bundle: .module)
    var mapBasisText = String(localized: "To draw the map, choose the type and at least a grape, region, appellation, tasting note or time in oak.", bundle: .module)
    var awardSourceText = String(localized: "Competition or critic", bundle: .module)
    var medalText = String(localized: "Medal", bundle: .module)
    var scoreText = String(localized: "Score", bundle: .module)
    var yearText = String(localized: "Year", bundle: .module)

    func vintageHint(_ year: Int) -> String {
        String(localized: "A year from 1900 to \(year)", bundle: .module)
    }

    func oakAging(_ aging: OakAging) -> String { paper.oakAging(aging) }

    func oakWood(_ wood: String) -> String { paper.oakWood(wood) }

    func medal(_ medal: WineAward.Medal) -> String {
        switch medal {
        case .trophy: String(localized: "Trophy", bundle: .module)
        case .platinum: String(localized: "Platinum", bundle: .module)
        case .doubleGold: String(localized: "Double Gold", bundle: .module)
        case .gold: String(localized: "Gold", bundle: .module)
        case .silver: String(localized: "Silver", bundle: .module)
        case .bronze: String(localized: "Bronze", bundle: .module)
        case .commended: String(localized: "Commended", bundle: .module)
        }
    }

    /// "Ouro · Decanter World Wine Awards · 2023", "95 pts · Robert Parker".
    func award(_ award: WineAward) -> String {
        let grade = award.medal.map(medal) ?? award.points.map { String(localized: "\($0) pts", bundle: .module) }
        return [grade, award.competition, award.year.map(String.init)].compactMap { $0 }.joined(separator: " · ")
    }

    /// How a chosen value reads: an aroma or a wood in the phone's language, anything else as the catalog writes it.
    func manualChip(_ value: String, field: NewNoteManualChipField) -> String {
        switch field {
        case .notes: WineCatalogText.notes(value)
        case .oakWoods: oakWood(value)
        case .region, .appellation, .designation, .grapes: value
        }
    }

    func manualChipField(_ field: NewNoteManualChipField) -> String {
        switch field {
        case .region: regionFieldText
        case .appellation: appellationFieldText
        case .designation: designationFieldText
        case .grapes: grapeFieldText
        case .notes: notesFieldText
        case .oakWoods: woodFieldText
        }
    }
    var continueText = String(localized: "Continue", bundle: .module)
    var manualErrorText = String(localized: "UVVA couldn’t read this wine. Try again.", bundle: .module)

    // MARK: The note (CELLAR-R18 to R20)
    var addText = String(localized: "Add", bundle: .module)
    var noOptionsText = String(localized: "No suggestions yet", bundle: .module)
    var checkingText = String(localized: "Checking…", bundle: .module)
    var didYouMeanText = String(localized: "Did you mean", bundle: .module)

    /// Over the closest chips, when none holds the search as typed.
    func closestText(_ query: String) -> String {
        String(localized: "Closest to “\(query)”", bundle: .module)
    }

    /// The field of a chip sheet for a word of one's own (CELLAR-R18a).
    func writePrompt(_ kind: ChipWordKind) -> String {
        switch kind {
        case .grape: String(localized: "Write a grape", bundle: .module)
        case .aroma: String(localized: "Write an aroma", bundle: .module)
        case .pairing: String(localized: "Write a dish", bundle: .module)
        case .region: String(localized: "Write a region", bundle: .module)
        case .appellation: String(localized: "Write an appellation", bundle: .module)
        }
    }

    /// Why a typed word was not taken (CELLAR-R18a).
    func chipWordRejection(_ rejection: ChipWordRejection, kind: ChipWordKind) -> String {
        switch rejection {
        case .notAWord, .unknown:
            switch kind {
            case .grape: String(localized: "This doesn’t look like a valid grape. Try another.", bundle: .module)
            case .aroma: String(localized: "This doesn’t look like a valid aroma. Try another.", bundle: .module)
            case .pairing: String(localized: "This doesn’t look like a valid dish. Try another.", bundle: .module)
            case .region: String(localized: "This doesn’t look like a valid wine region. Try another.", bundle: .module)
            case .appellation:
                String(localized: "This doesn’t look like a valid appellation. Try another.", bundle: .module)
            }
        case .modelUnavailable:
            String(localized: "We couldn’t read it on this iPhone. Turn on Apple Intelligence and try again.", bundle: .module)
        case .failed:
            String(localized: "Something went wrong checking this word. Try again.", bundle: .module)
        }
    }
    var tastedQuestionText = String(localized: "Have you had this wine?", bundle: .module)
    /// CELLAR-R17c: under a producer guessed from the label.
    var producerQuestionText = String(localized: "Is this the producer?", bundle: .module)
    /// CELLAR-R17d: when two texts of the label could be the name.
    var nameQuestionText = String(localized: "Is this the name?", bundle: .module)
    var correctReadingText = String(localized: "Correct it", bundle: .module)
    var saveReadingText = String(localized: "Save", bundle: .module)
    var cancelText = String(localized: "Cancel", bundle: .module)
    var yesText = String(localized: "Yes", bundle: .module)
    var noText = String(localized: "No", bundle: .module)
    var maybeText = String(localized: "Maybe", bundle: .module)
    var notePromptText = String(localized: "What stood out in the glass?", bundle: .module)
    var drinkAgainText = String(localized: "Would you drink it again?", bundle: .module)
    var addPhotoText = String(localized: "Add photo", bundle: .module)
    var changePhotoText = String(localized: "Change photo", bundle: .module)
    var photoTitleText = String(localized: "Photograph the wine", bundle: .module)
    var photoBodyText = String(localized: "The label, or the bottle as you remember it.", bundle: .module)
    var verdictRequiredText = String(localized: "Choose whether you would drink it again.", bundle: .module)
    var saveToCellarText = String(localized: "Save to cellar", bundle: .module)
    var addToCellarText = String(localized: "Add to cellar", bundle: .module)

    /// CELLAR-R13d: "Your cellar already has Ponto Forte 2022. Is it the same wine?"
    func vintageQuestionText(_ wine: String) -> String {
        String(localized: "Your cellar already has \(wine). Is it the same wine?", bundle: .module)
    }

    /// "No, it’s 2024": the vintage read.
    func otherVintageText(_ year: String) -> String {
        String(localized: "No, it’s \(year)", bundle: .module)
    }
    var saveErrorText = String(localized: "The wine wasn’t saved to your cellar. Try again.", bundle: .module)

    var libraryIcon = "photo.on.rectangle"
    var addPhotoIcon = "plus"

    /// The types of the catalog, in the artboard's order.
    static let types = ["Red", "White", "Rosé", "Sparkling", "Fortified"]

    func type(_ type: String) -> String {
        switch type {
        case "Red": String(localized: "Red", bundle: .module)
        case "White": String(localized: "White", bundle: .module)
        case "Rosé": String(localized: "Rosé", bundle: .module)
        case "Sparkling": String(localized: "Sparkling", bundle: .module)
        case "Fortified": String(localized: "Fortified", bundle: .module)
        default: type
        }
    }
}
