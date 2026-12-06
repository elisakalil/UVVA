import Core
import Foundation
import Match

/// The words of a table, for two or for a group.
struct TableResourcesUIModel {
    var openTogetherText = String(localized: "Open this together", bundle: .module)
    var buildingText = String(localized: "Reading the maps at the table…", bundle: .module)
    var noBottlesText = String(localized: "No bottle on your phone fits this table yet.", bundle: .module)
    /// The title of the table's sheet (FRI-R15a).
    var perfectDinnerText = String(localized: "The perfect dinner", bundle: .module)
    var backText = String(localized: "Back", bundle: .module)

    var whatsAppText = String(localized: "WhatsApp", bundle: .module)
    var instagramText = String(localized: "Instagram", bundle: .module)
    var saveImageText = String(localized: "Save image", bundle: .module)
    var shareTitleText = String(localized: "Share this table", bundle: .module)
    /// The table sheet's buttons at its foot (FRI-R15a).
    var shareButtonText = String(localized: "Share", bundle: .module)
    var saveForLaterText = String(localized: "Save for later", bundle: .module)
    var savedText = String(localized: "Saved", bundle: .module)
    /// FRI-R15b: the kept tables with a friend, on their Compatibility.
    var savedDinnersText = String(localized: "Saved dinners", bundle: .module)
    /// FRI-R15b: the trash beside the title of a kept table, and the question before it goes.
    var deleteDinnerText = String(localized: "Delete dinner", bundle: .module)
    var deleteDinnerTitleText = String(localized: "Delete this dinner?", bundle: .module)
    var deleteDinnerBodyText = String(localized: "It leaves your saved dinners. This can’t be undone.", bundle: .module)
    var deleteText = String(localized: "Delete", bundle: .module)
    var cancelText = String(localized: "Cancel", bundle: .module)
    var invitedText = String(localized: "You're invited to dinner", bundle: .module)
    var tonightText = String(localized: "Tonight's table", bundle: .module)
    var guideText = String(localized: "What to buy", bundle: .module)
    var shareFooterText = String(localized: "Open the menu on UVVA · uvva.app", bundle: .module)
    var bothLine = String(localized: "Dinner at mine? I built the menu from both our palate maps. Three courses, three bottles.", bundle: .module)
    var allLine = String(localized: "Dinner at mine? I built the menu from all our palate maps. Three courses, three bottles.", bundle: .module)

    func askFor(_ wine: String) -> String { String(localized: "Ask for: \(wine)", bundle: .module) }

    /// "Starter · Alvarinho, Soalheiro — Grilled sardines".
    func menuLine(_ course: String, _ wine: String, _ dish: String) -> String { "\(course) · \(wine) — \(dish)" }

    func course(_ course: TableCourse) -> String {
        switch course {
        case .starter: String(localized: "Starter", bundle: .module)
        case .cheese: String(localized: "Cheese", bundle: .module)
        case .main: String(localized: "Main", bundle: .module)
        case .dessert: String(localized: "Dessert", bundle: .module)
        }
    }

    /// FRI-R15a "Selected wines": how the wine is, as the guests' palates ask for it ("fresh", "full-bodied"), for a
    /// band of an axis; nil where the band says only what the wine lacks.
    func palate(_ axis: PalateAxis, _ band: AxisBand) -> String? {
        switch (axis, band) {
        case (.acidity, .high): String(localized: "fresh", bundle: .module)
        case (.acidity, .middle): String(localized: "balanced", bundle: .module)
        case (.acidity, .low): String(localized: "soft", bundle: .module)
        case (.fruit, .high): String(localized: "fruity", bundle: .module)
        case (.body, .high): String(localized: "full-bodied", bundle: .module)
        case (.body, .low): String(localized: "light", bundle: .module)
        case (.tannin, .high): String(localized: "firm", bundle: .module)
        case (.tannin, .middle): String(localized: "rounded", bundle: .module)
        case (.tannin, .low): String(localized: "smooth", bundle: .module)
        case (.sweetness, .high): String(localized: "sweet", bundle: .module)
        case (.sweetness, .middle): String(localized: "off-dry", bundle: .module)
        case (.sweetness, .low): String(localized: "dry", bundle: .module)
        case (.oak, .high): String(localized: "oaky", bundle: .module)
        case (.spice, .high): String(localized: "spicy", bundle: .module)
        case (.floral, .high): String(localized: "floral", bundle: .module)
        default: nil
        }
    }

    /// What in the wine meets the dish: "fresh acidity", "ripe fruit".
    func note(_ axis: PalateAxis) -> String {
        switch axis {
        case .acidity: String(localized: "fresh acidity", bundle: .module)
        case .fruit: String(localized: "ripe fruit", bundle: .module)
        case .body: String(localized: "body", bundle: .module)
        case .tannin: String(localized: "tannin", bundle: .module)
        case .sweetness: String(localized: "a touch of sweetness", bundle: .module)
        case .oak: String(localized: "notes of oak", bundle: .module)
        case .spice: String(localized: "spice", bundle: .module)
        case .floral: String(localized: "a floral aroma", bundle: .module)
        }
    }

    /// FRI-R15a: the app's own sentence for a wine, when the model on the phone writes none: how the wine is for the
    /// guests' palates and the ingredients it goes with, in one of three shapes, so the courses don't open alike.
    /// "Fresh, just as your palates ask, Alvarinho goes beautifully with watermelon, feta and Aleppo pepper."
    func why(shape: Int, wine: String, palate: String, note: String, ingredients: [String]) -> String {
        let list = ingredients.formatted(.list(type: .and))
        switch ingredients.count > 1 ? shape % 3 : shape % 2 {
        case 0:
            return String(localized: "\(palate.capitalizedFirst), just as your palates ask, \(wine) goes beautifully with \(list).", bundle: .module)
        case 1:
            return String(localized: "\(wine) is \(palate), just the way you like it, with \(note) to go with \(list).", bundle: .module)
        default:
            return String(localized: "\(list.capitalizedFirst) call for a wine with \(note), and \(wine), \(palate) just as you like it, has plenty.", bundle: .module)
        }
    }

    /// A dish's title inside a sentence: "Grilled sardines" → "grilled sardines". A first word that is a name keeps
    /// its capital ("Thai green curry").
    static func inSentence(_ title: String) -> String {
        guard let first = title.first, first.isUppercase else { return title }
        let firstWord = title.prefix { !$0.isWhitespace }
        if properFirstWords.contains(String(firstWord)) { return title }
        let second = title.dropFirst().first
        if second?.isUppercase == true { return title }
        return first.lowercased() + title.dropFirst()
    }

    private static let properFirstWords: Set<String> = ["Thai"]

    /// FRI-R12, R19: the axis the table is furthest apart on, after what it shares.
    func difference(_ axis: PalateAxis) -> String {
        switch axis {
        case .acidity: String(localized: "The biggest difference is in acidity.", bundle: .module)
        case .fruit: String(localized: "The biggest difference is in fruit.", bundle: .module)
        case .body: String(localized: "The biggest difference is in body.", bundle: .module)
        case .tannin: String(localized: "The biggest difference is in tannin.", bundle: .module)
        case .sweetness: String(localized: "The biggest difference is in sweetness.", bundle: .module)
        case .oak: String(localized: "The biggest difference is in oak.", bundle: .module)
        case .spice: String(localized: "The biggest difference is in spice.", bundle: .module)
        case .floral: String(localized: "The biggest difference is in floral.", bundle: .module)
        }
    }

    /// "acidity, fruit and spice".
    func joined(_ head: String, _ last: String) -> String {
        String(localized: "\(head) and \(last)", bundle: .module)
    }
}

private extension String {
    /// "fresh" → "Fresh".
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
