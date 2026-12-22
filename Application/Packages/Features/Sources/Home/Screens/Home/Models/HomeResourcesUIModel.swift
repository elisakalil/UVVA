import Foundation
import Core
import DesignSystem
import SwiftUI

/// Localized content and asset identifiers shared by Home and its visual components.
struct HomeResourcesUIModel {
    var homeFooterVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        .map { String(localized: "version \($0)", bundle: .module) }
    var homeFooterCopyright: String {
        let year = Calendar(identifier: .gregorian).component(.year, from: .now)
        return String(localized: "© \(String(year)) UVVA", bundle: .module)
    }
    var homeFooterOrigin = String(localized: "Made in Portugal", bundle: .module)
    var homeHeaderBrand = String(localized: "UVVA", bundle: .module)
    var homeHeaderScanLabel = String(localized: "Scan a label", bundle: .module)
    var dailySuggestionCardFindWineTitle = String(localized: "Find the wine", bundle: .module)
    var dailySuggestionCardSavedTitle = String(localized: "In your cellar", bundle: .module)
    var dailySuggestionCardAddTitle = String(localized: "Add to cellar", bundle: .module)
    var glassMapCardTitle = String(localized: "Where your glass has been", bundle: .module)
    var glassMapCardEmptyText = String(localized: "Your first wine shows up here, at the place it was made.", bundle: .module)

    /// "8 regions · 5 countries" (HOME-R06).
    func glassMapCardSummary(_ model: GlassMapCardModel) -> String {
        let regions = model.regions == 1 ? String(localized: "1 region", bundle: .module)
            : String(localized: "\(model.regions) regions", bundle: .module)
        let countries = model.countries == 1 ? String(localized: "1 country", bundle: .module)
            : String(localized: "\(model.countries) countries", bundle: .module)
        return "\(regions) · \(countries)"
    }
    var friendsCardInviteTitle = String(localized: "Invite friends to discover their palate and find a wine you'll both love", bundle: .module)
    var friendsCardTableTitle = String(localized: "Find the perfect wine for everyone", bundle: .module)
    var continueLessonCardContinueTitle = String(localized: "Continue  →", bundle: .module)
    var learnShortcutsCardRegionEyebrow = String(localized: "Learn a region", bundle: .module)
    var learnShortcutsCardRegionTitle = String(localized: "Uco Valley", bundle: .module)
    var learnShortcutsCardRegionSubtitle = String(localized: "Malbec at altitude", bundle: .module)
    var learnShortcutsCardLessonCount = String(localized: "6 lessons", bundle: .module)
    var learnShortcutsCardGrapeEyebrow = String(localized: "Learn a grape", bundle: .module)
    var learnShortcutsCardGrapeTitle = String(localized: "Tempranillo", bundle: .module)
    var learnShortcutsCardGrapeSubtitle = String(localized: "Spain's great red", bundle: .module)

    /// The text of a small Learn shortcut. A grape: where it comes from, under its name (HOME-R18a). A module of the
    /// path: the only line, "Learn x and y", its short summary; without one, its description in the Learn catalog
    /// (HOME-R18b).
    func learnShortcutSubtitle(_ suggestion: HomeLessonSuggestion) -> String {
        guard suggestion.course.kind == .grape else {
            let course = suggestion.course
            if let summary = course.summary, !summary.isEmpty { return summary }
            return course.about.isEmpty ? suggestion.lesson.subtitle : course.about
        }
        return suggestion.grapeOrigin.map(grapeOriginText) ?? suggestion.lesson.title
    }

    /// "A grape from Rioja, in Spain" (pt-BR "Uma uva de Rioja, na Espanha"); only the country when no region course
    /// grows it: "A grape from Italy" (HOME-R18a). The phrases with "from" and "in" are in the strings catalog, one per
    /// region and country, so each language contracts them as it should ("do Douro", "em Portugal", "no Chile").
    func grapeOriginText(_ origin: GrapeOrigin) -> String {
        guard let region = origin.region else {
            return String(localized: "A grape \(phrase("from", origin.country))", bundle: .module)
        }
        return String(localized: "A grape \(phrase("from", region)), \(phrase("in", origin.country))", bundle: .module)
    }

    /// "from Rioja", "in Spain": the catalog's phrase for that place, or the plain one when it has none.
    private func phrase(_ preposition: String, _ place: String) -> String {
        let missing = "\u{0}"
        let found = Bundle.module.localizedString(forKey: "\(preposition) \(place)", value: missing, table: nil)
        if found != missing { return found }
        return preposition == "in" ? String(localized: "in \(place)", bundle: .module)
            : String(localized: "from \(place)", bundle: .module)
    }
    var learnShortcutsCardLessonEyebrow = String(localized: "Learn a lesson", bundle: .module)
    var learnShortcutsCardLessonTitle = String(localized: "Organic, biodynamic and natural", bundle: .module)
    var learnShortcutsCardLessonSubtitle = String(localized: "What the labels really mean", bundle: .module)
    var chooseYourWineCardTitle = String(localized: "Choose yourself", bundle: .module)
    var chooseYourWineFamiliarTitle = String(localized: "For my palate", bundle: .module)
    var chooseYourWineSurpriseTitle = String(localized: "Surprise me", bundle: .module)
    var chooseYourWineNoMatch = String(localized: "No wines match these choices. Try changing a filter.", bundle: .module)
    var chooseYourWineAnotherTitle = String(localized: "Another one", bundle: .module)
    var chooseYourWineCardTypeTitle = String(localized: "Type", bundle: .module)
    var chooseYourWinePairingTitle = String(localized: "Food pairing", bundle: .module)
    var chooseYourWineCardRegionTitle = String(localized: "Region", bundle: .module)
    var chooseYourWineCardNotesTitle = String(localized: "Notes", bundle: .module)
    var chooseYourWineCardNotesHint = String(localized: "Pick up to three", bundle: .module)
    var chooseYourWineCardFindTitle = String(localized: "Find my wine", bundle: .module)
    var wineMapPagerWineMapTitle = String(localized: "The map of this wine", bundle: .module)
    var wineMapPagerComparisonTitle = String(localized: "This wine and you", bundle: .module)
    var wineMapPagerWineLegend = String(localized: "This wine", bundle: .module)
    var wineMapPagerPalateLegend = String(localized: "Your map", bundle: .module)
    var wineFactsProducerTitle = String(localized: "Producer", bundle: .module)
    var wineFactsOriginTitle = String(localized: "Origin", bundle: .module)
    var wineFactsAppellationTitle = String(localized: "Appellation", bundle: .module)
    var wineFactsGrapesTitle = String(localized: "Grapes", bundle: .module)
    var wineFactsNotesTitle = String(localized: "Notes", bundle: .module)
    var wineFactsServingTitle = String(localized: "Serve at", bundle: .module)
    var wineFactsVintageTitle = String(localized: "Vintage", bundle: .module)

    var wineMapPagerOverlapLegend = String(localized: "In common", bundle: .module)
    var wineDetailPickTitle = String(localized: "Your pick", bundle: .module)
    var wineDetailShowAnother = String(localized: "Show another ›", bundle: .module)
    var wineDetailProducerTitle = String(localized: "Producer", bundle: .module)
    var wineDetailStyleTitle = String(localized: "Style", bundle: .module)
    var wineDetailPairingsTitle = String(localized: "Pairings", bundle: .module)
    var wineDetailNonVintage = String(localized: "Non-vintage", bundle: .module)
    var wineDetailServeTitle = String(localized: "How to serve", bundle: .module)

    var palateMatchTitle = String(localized: "With your palate", bundle: .module)
    var palateMatchCaption = String(localized: "match with your map", bundle: .module)
    var maximumNotes = 3

    func wineFilterLabel(_ key: String) -> String {
        String(localized: String.LocalizationValue(key), bundle: .module)
    }

    func mapChange(axis: PalateAxis, delta: Double) -> String {
        delta >= 0
            ? String(localized: "Your last wine raised your \(axis.rawValue) notes.", bundle: .module)
            : String(localized: "Your last wine lowered your \(axis.rawValue) notes.", bundle: .module)
    }

    // MARK: Notifications (HOME-R04a)

    var notificationsTitle = String(localized: "Notifications", bundle: .module)
    var notificationsClose = String(localized: "Close", bundle: .module)
    var notificationsEmpty = String(localized: "Nothing new yet. Requests and wines from friends, and changes to your map, will show here.", bundle: .module)
    var notificationsJustNow = String(localized: "Just now", bundle: .module)
    var notificationUnreadLabel = String(localized: "Unread", bundle: .module)

    func notificationText(_ kind: AppNotification.Kind) -> String {
        switch kind {
        case let .friendRequest(_, name):
            String(localized: "\(name) wants to compare palates with you", bundle: .module)
        case let .newFriend(_, name, compatibility):
            String(localized: "\(name) is now your friend. You are a \(compatibility)% match.", bundle: .module)
        case let .wineReceived(_, from, wine):
            String(localized: "\(from) sent you a wine: \(wine)", bundle: .module)
        case let .mapMoved(axis, delta):
            delta > 0
                ? String(localized: "Your palate map moved: more \(axis.rawValue)", bundle: .module)
                : String(localized: "Your palate map moved: less \(axis.rawValue)", bundle: .module)
        case let .lessonWaiting(_, course, lesson):
            String(localized: "\(course), lesson \(lesson) is waiting", bundle: .module)
        }
    }

    /// "Just now", "2 hours ago", "Yesterday", "3 days ago".
    func notificationWhen(_ date: Date, now: Date) -> String {
        guard now.timeIntervalSince(date) >= 60 else { return notificationsJustNow }
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }

    /// "Saved to Cellar · Pontoforte" (HOME-R28).
    func savedToCellarNotice(_ wine: Wine) -> String {
        String(localized: "Saved to Cellar · \(wine.name)", bundle: .module)
    }

    func compatibility(_ value: Int) -> String { "\(value)%" }
    /// The friend card's match is drawn as the number large and the sign small beside it.
    func compatibilityNumber(_ value: Int) -> String { "\(value)" }
    let compatibilitySign = "%"
    func friendMatch(_ name: String) -> String { String(localized: "match with \(name)", bundle: .module) }
    /// HOME-R11a: the scan on the match card, for VoiceOver.
    func lessonTotal(_ count: Int) -> String { "/\(count)" }
}
