import Core
import Foundation

struct WineListResourcesUIModel {
    // MARK: The switch on the scan (WINELIST-R01)
    var labelModeText = String(localized: "Label", bundle: .module)
    var listModeText = String(localized: "Wine list", bundle: .module)
    var scanModeText = String(localized: "Scan mode", bundle: .module)

    // MARK: Camera (WINELIST-R03)
    var menuTitleText = String(localized: "Wine menu", bundle: .module)
    var menuSubtitleText = String(localized: "We’ll help you choose what to order at the restaurant.", bundle: .module)
    var captureTitleText = String(localized: "No wines yet", bundle: .module)
    var captureHintText = String(localized: "Fit one page in the frame, flat and in the light.", bundle: .module)
    var readingTitleText = String(localized: "Reading the list", bundle: .module)
    /// The page the camera is on: the next one to read.
    func pageText(_ number: Int) -> String { String(localized: "Page \(number)", bundle: .module) }
    func winesFoundText(_ count: Int) -> String {
        count == 1 ? String(localized: "1 wine found", bundle: .module)
            : String(localized: "\(count) wines found", bundle: .module)
    }
    var noWinesText = String(localized: "No wines on this page. Try it closer, flat and in the light.", bundle: .module)
    var notWineListText = String(localized: "This doesn’t look like a wine list. Point the camera at the wines page.",
                                 bundle: .module)
    var readFailedText = String(localized: "We couldn’t read this page. Try again.", bundle: .module)
    var useListText = String(localized: "Use this list", bundle: .module)
    var shutterText = String(localized: "Take photo", bundle: .module)
    var libraryText = String(localized: "Choose from library", bundle: .module)
    var libraryIcon = "photo.on.rectangle"
    var cameraUnavailableText = String(localized: "No camera on this device", bundle: .module)
    var deniedTitleText = String(localized: "The camera is off", bundle: .module)
    var deniedBodyText = String(localized: "UVVA needs the camera to read the wine list. Turn it on in Settings.", bundle: .module)

    // MARK: What's on the table? (WINELIST-R06)
    func winesOnListText(_ count: Int) -> String {
        count == 1 ? String(localized: "1 wine on the list", bundle: .module)
            : String(localized: "\(count) wines on the list", bundle: .module)
    }
    var dishLabelText = String(localized: "The dish", bundle: .module)
    var moreDishesText = String(localized: "More dishes", bundle: .module)
    var moreBudgetsText = String(localized: "More limits", bundle: .module)
    var morePeopleText = String(localized: "More friends", bundle: .module)
    var moreIcon = "plus"
    var searchDishesText = String(localized: "Search dishes", bundle: .module)
    var searchFriendsText = String(localized: "Search friends", bundle: .module)
    func budgetValueText(_ price: String) -> String { String(localized: "Up to \(price)", bundle: .module) }
    var useBudgetText = String(localized: "Use this limit", bundle: .module)
    var typeLabelText = String(localized: "Type of wine", bundle: .module)
    func typeText(_ type: String) -> String { NewNoteResourcesUIModel().type(type) }
    var budgetLabelText = String(localized: "A bottle, up to", bundle: .module)
    var noLimitText = String(localized: "No limit", bundle: .module)
    var peopleLabelText = String(localized: "Who’s drinking", bundle: .module)
    var youText = String(localized: "You", bundle: .module)
    var orderButtonText = String(localized: "Tell me what to order", bundle: .module)
    var backText = String(localized: "Back", bundle: .module)
    var closeText = String(localized: "Close", bundle: .module)

    func dishText(_ dish: MenuDish) -> String {
        switch dish {
        case .fish: String(localized: "Fish", bundle: .module)
        case .shellfish: String(localized: "Seafood", bundle: .module)
        case .poultry: String(localized: "Chicken", bundle: .module)
        case .pork: String(localized: "Pork", bundle: .module)
        case .redMeat: String(localized: "Red meat", bundle: .module)
        case .game: String(localized: "Game", bundle: .module)
        case .vegetables: String(localized: "Vegetables", bundle: .module)
        case .cheese: String(localized: "Cheese", bundle: .module)
        case .dessert: String(localized: "Dessert", bundle: .module)
        case .lamb: String(localized: "Lamb", bundle: .module)
        case .duck: String(localized: "Duck", bundle: .module)
        case .beef: String(localized: "Beef", bundle: .module)
        case .salmon: String(localized: "Salmon", bundle: .module)
        case .cod: String(localized: "Cod", bundle: .module)
        case .tuna: String(localized: "Tuna", bundle: .module)
        case .prawns: String(localized: "Prawns", bundle: .module)
        case .rawFish: String(localized: "Raw fish", bundle: .module)
        case .pasta: String(localized: "Pasta & risotto", bundle: .module)
        case .mushrooms: String(localized: "Mushrooms", bundle: .module)
        case .salad: String(localized: "Salad", bundle: .module)
        case .soup: String(localized: "Soup", bundle: .module)
        case .stew: String(localized: "Stew & ragù", bundle: .module)
        case .spicy: String(localized: "Spicy", bundle: .module)
        case .goatCheese: String(localized: "Goat’s cheese", bundle: .module)
        case .chocolateCake: String(localized: "Chocolate cake", bundle: .module)
        case .fruitTart: String(localized: "Fruit tart & crumble", bundle: .module)
        case .creams: String(localized: "Mousse & custard", bundle: .module)
        case .iceCream: String(localized: "Ice cream & sorbet", bundle: .module)
        }
    }

    // MARK: Why each wine (WINELIST-R07)
    /// What a wine is on one axis, plainly: "fruity", "light". Nil where there is no plain word for the low side.
    func traitText(_ axis: PalateAxis, high: Bool) -> String? {
        switch (axis, high) {
        case (.floral, true): String(localized: "floral", bundle: .module)
        case (.body, true): String(localized: "full-bodied", bundle: .module)
        case (.body, false): String(localized: "light", bundle: .module)
        case (.tannin, true): String(localized: "firm", bundle: .module)
        case (.tannin, false): String(localized: "smooth", bundle: .module)
        case (.spice, true): String(localized: "spicy", bundle: .module)
        case (.oak, true): String(localized: "oaky", bundle: .module)
        case (.sweetness, true): String(localized: "sweet", bundle: .module)
        case (.sweetness, false): String(localized: "dry", bundle: .module)
        case (.acidity, true): String(localized: "fresh", bundle: .module)
        case (.fruit, true): String(localized: "fruity", bundle: .module)
        default: nil
        }
    }
    /// What the trait feels like in the glass, for someone new to wine.
    func feelText(_ axis: PalateAxis, high: Bool) -> String? {
        switch (axis, high) {
        case (.fruit, true): String(localized: "It has plenty of fruit flavor.", bundle: .module)
        case (.acidity, true): String(localized: "It’s refreshing: it makes your mouth water and calls for another sip.", bundle: .module)
        case (.body, true): String(localized: "It fills the mouth, with a bold flavor.", bundle: .module)
        case (.body, false): String(localized: "It’s light and easy to drink.", bundle: .module)
        case (.tannin, true): String(localized: "It leaves the mouth a little dry, which is great with meat.", bundle: .module)
        case (.tannin, false): String(localized: "It’s smooth, without that drying feeling in the mouth.", bundle: .module)
        case (.sweetness, false): String(localized: "It’s dry, with no sugary taste.", bundle: .module)
        case (.sweetness, true): String(localized: "It has a sweet touch.", bundle: .module)
        case (.oak, true): String(localized: "Aged in wood, it has hints of vanilla and toast.", bundle: .module)
        case (.spice, true): String(localized: "It has a touch of spice, like pepper.", bundle: .module)
        case (.floral, true): String(localized: "It’s fragrant, with a scent of flowers.", bundle: .module)
        default: nil
        }
    }
    func tasteText(table: Bool) -> String {
        table ? String(localized: "the table’s taste", bundle: .module) : String(localized: "your taste", bundle: .module)
    }
    func likeText(table: Bool) -> String {
        table ? String(localized: "the way the table likes it", bundle: .module)
            : String(localized: "the way you like it", bundle: .module)
    }
    func bestText(taste: String, _ traits: String) -> String {
        String(localized: "Of the wines on this menu, it’s the one that best suits \(taste): \(traits).", bundle: .module)
    }
    func bestText(taste: String) -> String {
        String(localized: "Of the wines on this menu, it’s the one that best suits \(taste).", bundle: .module)
    }
    func sameStyleText(_ traits: String, for amount: String) -> String {
        String(localized: "The same style as the first one, \(traits), for \(amount) less.", bundle: .module)
    }
    func sameStyleText(for amount: String) -> String {
        String(localized: "The same style as the first one, for \(amount) less.", bundle: .module)
    }
    func itsText(_ traits: String, like: String) -> String {
        String(localized: "It’s \(traits), \(like).", bundle: .module)
    }
    func itsText(_ traits: String) -> String { String(localized: "It’s \(traits).", bundle: .module) }
    func asGrapeText(_ traits: String, _ grape: String) -> String {
        String(localized: "\(traits), as \(grape) usually is", bundle: .module)
    }
    func asPlaceText(_ traits: String, _ place: String) -> String {
        String(localized: "\(traits), as wines from \(place) usually are", bundle: .module)
    }
    func guessText(_ type: String) -> String {
        String(localized: "The menu only says it’s a \(type), so this one is a guess.", bundle: .module)
    }
    func goesWithText(_ dishes: String) -> String { String(localized: "And it goes well with \(dishes).", bundle: .module) }
    func insteadOfText(_ type: String, _ other: String) -> String {
        String(localized: "For a change: a \(type) instead of a \(other).", bundle: .module)
    }
    func otherGrapeText(_ grape: String) -> String {
        String(localized: "For a change: another grape, \(grape).", bundle: .module)
    }

    // MARK: The suggestions (WINELIST-R07)
    var orderThisText = String(localized: "Order this", bundle: .module)
    var cheaperText = String(localized: "Similar, cheaper", bundle: .module)
    var differentText = String(localized: "Different style", bundle: .module)
    var overBudgetText = String(localized: "Over budget", bundle: .module)
    /// "87% match", at the top right of the card.
    func matchText(_ percent: Int) -> String {
        String(localized: "\(percent)% match", bundle: .module)
    }
    var nothingInBudgetText = String(localized: "No wine on this list fits the budget. These are the closest.", bundle: .module)
    var emptyTitleText = String(localized: "No wine to suggest", bundle: .module)
    var emptyBodyText = String(localized: "We couldn’t tell any wine on this list apart. Try another photo of it.", bundle: .module)
}
