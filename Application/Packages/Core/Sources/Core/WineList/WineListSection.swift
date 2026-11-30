import Foundation

/// The headings of a wine list and the type each one says (WINELIST-R04): "Tintos" is red, "Bubbles" sparkling.
public enum WineListSection {
    /// Folded heading words to the type they say, in the languages UVVA reads.
    static let keywords: [String: String] = [
        "tinto": "Red", "tintos": "Red", "red": "Red", "reds": "Red", "rouge": "Red", "rouges": "Red",
        "rosso": "Red", "rossi": "Red", "rotwein": "Red", "rotweine": "Red",
        "branco": "White", "brancos": "White", "white": "White", "whites": "White", "blanc": "White",
        "blancs": "White", "bianco": "White", "bianchi": "White", "blanco": "White", "blancos": "White",
        "weisswein": "White", "weissweine": "White",
        "rose": "Rosé", "roses": "Rosé", "rosado": "Rosé", "rosados": "Rosé", "rosato": "Rosé", "rosati": "Rosé",
        "espumante": "Sparkling", "espumantes": "Sparkling", "sparkling": "Sparkling", "champagne": "Sparkling",
        "champagnes": "Sparkling", "spumante": "Sparkling", "spumanti": "Sparkling", "cava": "Sparkling",
        "cavas": "Sparkling", "bubbles": "Sparkling", "espumosos": "Sparkling", "frisante": "Sparkling",
        "fortificado": "Fortified", "fortificados": "Fortified", "fortified": "Fortified", "generoso": "Fortified",
        "generosos": "Fortified", "porto": "Fortified", "port": "Fortified", "madeira": "Fortified",
        "sobremesa": "Fortified", "dessert": "Fortified", "jerez": "Fortified", "sherry": "Fortified"
    ]

    /// Words that may stand around a heading without making it a wine: "Vinhos tintos", "Red wines".
    static let filler: Set<String> = [
        "vinho", "vinhos", "wine", "wines", "vin", "vins", "vino", "vini", "vinos", "de", "do", "da", "the", "our",
        "nossos", "nossa", "nosso", "e", "and", "et", "y", "carta", "list", "por", "copo", "garrafa", "glass",
        "bottle", "taca", "garrafas", "copos", "glasses", "bottles", "preco", "price", "precos", "prices"
    ]

    /// The type a heading says, nil when the line is not a heading: every word is a type or a filler word, and one
    /// of them is a type. "Tinto Reserva do Produtor" is a wine, not a heading.
    public static func type(of line: String) -> String? {
        let words = WineText.tokens(line)
        guard !words.isEmpty, words.count <= 4 else { return nil }
        var type: String?
        for word in words {
            if let found = keywords[word] {
                type = type ?? found
            } else if !filler.contains(word) {
                return nil
            }
        }
        return type
    }
}

extension WineListSection {
    /// A line made only of the words around the wines, "Copo · Garrafa", "Our wines": neither a wine nor a heading.
    public static func isFiller(_ line: String) -> Bool {
        let words = WineText.tokens(line).filter { Int($0) == nil }
        return !words.isEmpty && words.allSatisfy { filler.contains($0) }
    }
}

extension WineListSection {
    /// Headings of the rest of a menu, folded: the drinks and dishes that are not wine.
    static let otherKeywords: Set<String> = [
        "bebidas", "bebida", "drinks", "drink", "beverages", "boissons", "bevande",
        "refrigerantes", "refrigerante", "refrescos", "softdrinks", "soft", "sodas", "soda",
        "aguas", "agua", "water", "waters", "eaux", "acqua",
        "sumos", "sumo", "sucos", "suco", "juices", "juice", "zumos",
        "cervejas", "cerveja", "beers", "beer", "bieres", "birre", "cervezas",
        "cocktails", "cocktail", "cocteis", "coqueteis", "mocktails", "drinques",
        "destilados", "spirits", "digestivos", "digestifs", "aperitivos", "aperitifs", "licores", "liqueurs",
        "gins", "gin", "whiskies", "whiskys", "whisky", "vodkas", "vodka", "rums", "rum", "cachacas", "aguardentes",
        "cafes", "cafe", "cafetaria", "coffee", "coffees", "chas", "teas", "tea", "infusoes", "infusions",
        "entradas", "starters", "appetizers", "couvert", "petiscos", "tapas", "snacks",
        "pratos", "prato", "mains", "plats", "piatti", "platos", "peixe", "peixes", "fish", "carne", "carnes", "meat",
        "sopas", "sopa", "soups", "saladas", "salads", "sobremesas", "desserts", "doces", "postres", "dolci",
        "sandes", "sandwiches", "pizzas", "massas", "pasta", "burgers", "hamburgueres", "acompanhamentos", "sides",
        "kids", "infantil", "vegetariano", "vegetarianos", "vegan"
    ]

    /// Words that stand around those headings: "Águas e refrigerantes", "Sumos naturais", "Cafés quentes".
    static let otherFiller: Set<String> = [
        "naturais", "natural", "frescos", "fresco", "quentes", "quente", "frias", "frios", "hot", "cold", "com", "sem",
        "gas", "alcool", "alcoholic", "non", "nacionais", "importadas", "importados", "artesanais", "craft",
        "principais", "main", "courses", "course", "classicos", "classics", "signature", "autor", "casa", "house",
        "outras", "outros", "other", "others", "draft", "pressao"
    ]

    /// A heading of the rest of the menu ("Refrigerantes", "Soft drinks", "Sobremesas"): what follows it is not wine.
    /// "Vinhos de sobremesa" and "Quinta da Água Alta" are not.
    public static func isOther(_ line: String) -> Bool {
        let words = WineText.tokens(line).filter { Int($0) == nil }
        guard !words.isEmpty, words.count <= 4, type(of: line) == nil else { return false }
        guard words.contains(where: otherKeywords.contains) else { return false }
        return words.allSatisfy { otherKeywords.contains($0) || otherFiller.contains($0) || filler.contains($0) }
            && !words.contains(where: wineWords.contains)
    }

    /// The words for wine a heading can have: "Carta de vinhos", "Wines by the glass".
    static let wineWords: Set<String> = ["vinho", "vinhos", "wine", "wines", "vin", "vins", "vino", "vini", "vinos"]

    /// A heading that opens wines without saying their type: "Carta de vinhos", "Vinhos a copo", "Our wines".
    public static func isWineHeading(_ line: String) -> Bool {
        isFiller(line) && WineText.tokens(line).contains(where: wineWords.contains)
    }

    /// Heading words that also name a city, an island, a flower or a course: alone they do not make a page a list.
    static let ambiguous: Set<String> = [
        "porto", "port", "madeira", "jerez", "sherry", "cava", "cavas", "champagne", "champagnes", "rose", "roses",
        "sobremesa", "dessert", "generoso", "generosos"
    ]

    /// A heading that alone says the page is a wine list: one with a word for wine ("Vinhos tintos", "Red wines"), or
    /// a type that is nothing else ("Tintos", "Espumantes"; not "Porto", which is a city too).
    public static func provesWineList(_ line: String) -> Bool {
        let words = WineText.tokens(line)
        if words.contains(where: wineWords.contains) { return type(of: line) != nil || isWineHeading(line) }
        guard type(of: line) != nil else { return false }
        return words.contains { keywords[$0] != nil && !ambiguous.contains($0) }
    }
}

extension WineListSection {
    /// The type of the wines under a sweet heading: the dessert wines are fortified, as "Sobremesa" says.
    static let sweetType = "Fortified"

    static let sweetWords: Set<String> = [
        "doce", "doces", "sweet", "sweets", "sobremesa", "sobremesas", "dessert", "desserts", "dulce", "dulces",
        "postre", "postres", "dolce", "dolci"
    ]

    /// A heading that may be sweet wines or desserts: "Doces (Sweet)", "Sobremesas". The lines under it count as wines
    /// only when they say so (`saysWine`).
    public static func isSweet(_ line: String) -> Bool {
        let words = WineText.tokens(line).filter { Int($0) == nil }
        guard !words.isEmpty, words.count <= 4, words.contains(where: sweetWords.contains) else { return false }
        return words.allSatisfy { sweetWords.contains($0) || filler.contains($0) || otherFiller.contains($0) }
    }

    /// Words that say a line is a wine: a word for wine, a winemaker's, a grape's, or a sweet wine's name.
    static let sweetWineWords: Set<String> = [
        "porto", "port", "jerez", "xerez", "sherry", "madeira", "moscatel", "muscat", "moscato", "marsala", "tokaji",
        "sauternes", "licoroso", "colheita", "tawny", "ruby", "lbv", "uva", "uvas", "casta", "castas", "grape", "grapes"
    ]

    public static func saysWine(_ text: String) -> Bool {
        let folded = WineText.folded(text)
        return [WineEvidence.wineWords, WineEvidence.producerWords, sweetWineWords].contains { words in
            words.contains { folded.contains(" \($0) ") }
        }
    }

    /// The servings a list prices a wine by: "Taça (150 ml)", "Garrafa (750 ml)", "Dose (50 ml)", "Meia garrafa".
    static let servingWords: Set<String> = [
        "taca", "tacas", "copo", "copos", "calice", "glass", "glasses", "garrafa", "garrafas", "bottle", "bottles",
        "meia", "half", "dose", "doses", "jarra", "jarro", "carafe", "magnum", "flute", "verre", "bouteille", "copa",
        "botella", "bicchiere", "bottiglia", "ml", "cl", "l", "lt", "litro", "litros", "de", "da", "do", "a", "o"
    ]

    /// A line that is only a serving and its size: the price on it is the wine's above, by that serving.
    public static func isServing(_ line: String) -> Bool {
        let words = WineText.tokens(line).filter { Int($0) == nil }
        guard !words.isEmpty, words.contains(where: { servingWords.contains($0) && $0.count > 2 }) else { return false }
        return words.allSatisfy(servingWords.contains)
    }

    /// The start of what a list says of a wine, under its title: "Vinho branco seco | 100% Sauvignon",
    /// "Espumante Brut | 70% Chardonnay".
    public static func saysWhatItIs(_ line: String) -> Bool {
        if line.contains("|") || line.contains("%") { return true }
        guard let first = WineText.tokens(line).first else { return false }
        // Only a word for wine: "Blanc 2021" and "Rosé de Syrah" end titles, they don't start what is said.
        return WineEvidence.wineWords.contains(first)
    }
}
