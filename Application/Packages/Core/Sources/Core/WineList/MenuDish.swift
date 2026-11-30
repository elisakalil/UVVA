import Foundation

/// What is on the table at the restaurant (WINELIST-R06), as the recipes of the catalog group their dishes: by what
/// they are built on (`Recipe.mainIngredient`), and for the dishes behind the "+", by what the recipe is (its id,
/// the English title, the same in every language). The wines of the list are paired with those recipes.
public enum MenuDish: String, CaseIterable, Identifiable, Sendable {
    case fish, shellfish, poultry, pork, redMeat, game, vegetables, cheese, dessert
    case lamb, duck, beef, salmon, cod, tuna, prawns, rawFish, pasta, mushrooms, salad, soup, stew, spicy, goatCheese
    case chocolateCake, fruitTart, creams, iceCream

    public var id: Self { self }

    /// The dishes shown first.
    public static let main: [MenuDish] = [.fish, .shellfish, .poultry, .pork, .redMeat, .game, .vegetables, .cheese,
                                          .dessert]
    /// The dishes behind the "+", savoury first, then cheese and sweets.
    public static let more: [MenuDish] = [.lamb, .duck, .beef, .salmon, .cod, .tuna, .prawns, .rawFish, .pasta,
                                          .mushrooms, .salad, .soup, .stew, .spicy, .goatCheese, .chocolateCake,
                                          .fruitTart, .creams, .iceCream]

    /// Whether `recipe` is one of this dish's: of one of its courses, and built on its main ingredient or named by
    /// one of its words.
    public func matches(_ recipe: Recipe) -> Bool {
        guard courses.contains(recipe.course) else { return false }
        if mainIngredients.contains(recipe.mainIngredient) { return true }
        guard !idWords.isEmpty else { return false }
        if let only = onlyBuiltOn, !only.contains(recipe.mainIngredient) { return false }
        if self == .duck, recipe.id.contains("duck-fat") { return false }
        // "rack-of-lamb-with-…": a meat or fish is the dish only before "with"; "salmon-with-…-mushrooms" is
        // mushrooms all the same.
        let words = recipe.id.split(separator: "-").map(String.init)
        let head = isTheDishItself ? Array(words.prefix { $0 != "with" }) : words
        return !idWords.isDisjoint(with: head)
    }

    /// The recipes' `mainIngredient` values this dish stands for.
    public var mainIngredients: Set<String> {
        switch self {
        case .fish: ["fish"]
        case .shellfish: ["shellfish"]
        case .poultry: ["poultry", "egg"]
        case .pork: ["pork"]
        case .redMeat: ["red meat"]
        case .game: ["game"]
        case .vegetables: ["vegetable"]
        case .cheese: ["cheese"]
        case .dessert: ["chocolate", "fruit"]
        default: []
        }
    }

    /// The words of a recipe's id that make it this dish.
    var idWords: Set<String> {
        switch self {
        case .lamb: ["lamb", "mutton"]
        case .duck: ["duck", "goose"]
        case .beef: ["beef", "steak", "ribeye", "sirloin", "entrecote", "tenderloin", "ribs", "burger", "burgers"]
        case .salmon: ["salmon", "trout"]
        case .cod: ["cod", "bacalhau", "bacalao"]
        case .tuna: ["tuna"]
        case .prawns: ["prawn", "prawns", "shrimp", "langoustine", "langoustines"]
        case .rawFish: ["sushi", "sashimi", "ceviche", "crudo", "tartare", "carpaccio", "tiradito"]
        case .pasta: ["pasta", "spaghetti", "linguine", "tagliatelle", "pappardelle", "penne", "rigatoni",
                      "orecchiette", "ravioli", "gnocchi", "lasagne", "lasagna", "fettuccine", "tagliolini", "tajarin",
                      "orzo", "tortellini", "bucatini", "paccheri", "agnolotti", "carbonara", "macaroni", "risotto",
                      "paella", "arroz", "pilaf"]
        case .mushrooms: ["mushroom", "mushrooms", "porcini", "chanterelle", "chanterelles", "morel", "morels", "ceps",
                          "truffle", "truffled"]
        case .salad: ["salad"]
        case .soup: ["soup", "broth", "bisque", "gazpacho", "veloute", "chowder", "consomme"]
        case .stew: ["stew", "ragu", "casserole", "tagine", "cassoulet", "daube", "goulash", "bourguignon", "braise"]
        case .spicy: ["curry", "chilli", "chili", "spicy", "harissa", "jerk", "vindaloo", "szechuan", "sichuan",
                      "gochujang", "nduja", "arrabbiata", "piri", "peri", "diavola", "sriracha", "kimchi", "laksa",
                      "jalapeno", "chipotle"]
        case .goatCheese: ["goat", "goats", "chevre"]
        case .chocolateCake: ["cake", "torte", "fondant", "brownies", "brownie"]
        case .fruitTart: ["tart", "tarte", "galette", "tatin", "pie", "pies", "frangipane", "strudel", "clafoutis",
                          "kuchen", "baklava", "crumble"]
        case .creams: ["mousse", "pots", "posset", "panna", "cotta", "brulee", "catalana", "fool", "pudding", "trifle",
                       "tiramisu", "souffle", "custard", "flan"]
        case .iceCream: ["sorbet", "granita", "ice", "semifreddo", "gelato"]
        default: []
        }
    }

    /// The main ingredients its recipes must be built on, when its words alone could name another dish: a tartare
    /// of beetroot is not raw fish, a goat's cheese is not goat, a cake of almonds not a chocolate cake.
    private var onlyBuiltOn: Set<String>? {
        switch self {
        case .rawFish: ["fish", "shellfish"]
        case .beef: ["red meat"]
        case .goatCheese: ["cheese"]
        case .chocolateCake: ["chocolate"]
        case .fruitTart: ["fruit"]
        default: nil
        }
    }

    /// A meat or a fish is the dish only when the recipe is built on it, not when it is a garnish.
    private var isTheDishItself: Bool { [.lamb, .duck, .beef, .salmon, .cod, .tuna, .prawns].contains(self) }

    /// The courses its recipes count from: a cheese is any cheese recipe, a sweet only a dessert, a salad, a soup or
    /// a spicy dish any savoury course, the rest the starters and mains.
    public var courses: Set<String> {
        switch self {
        case .cheese, .goatCheese: ["cheese", "starter", "main", "snack"]
        case .dessert, .chocolateCake, .fruitTart, .creams, .iceCream: ["dessert"]
        case .salad, .spicy, .rawFish, .soup, .tuna, .prawns: ["starter", "main", "snack"]
        default: ["starter", "main"]
        }
    }
}
