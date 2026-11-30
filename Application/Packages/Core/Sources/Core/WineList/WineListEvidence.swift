import Foundation

/// Whether a photo is a wine list, and which of its priced lines are wines (WINELIST-R04a). A menu prices water,
/// sodas and dishes too, and any page has a "Porto" or a "Red" somewhere: without this, a soda under the reds took
/// their type and was matched like a wine, and a page that is no list at all gave wines.
///
/// Judged only on what was read, never on what the catalog or the estimate made of it.
public enum WineListEvidence {
    /// The drinks and the rest of a menu a line can name, folded, matched as whole words: the words of the other
    /// products a label can be (`WineEvidence.otherProducts`), and the waters, sodas, coffees and cocktails of a menu.
    static let otherItems: Set<String> = WineEvidence.otherProducts.union([
        "agua", "aguas", "water", "acqua", "eau", "agua com gas", "agua sem gas", "agua das pedras", "pedras salgadas",
        "luso", "vitalis", "perrier", "pellegrino", "san pellegrino", "evian", "vimeiro", "monchique", "fiji",
        "coca cola", "coca", "cola", "pepsi", "fanta", "sprite", "7up", "seven up", "sumol", "compal", "nestea",
        "lipton", "schweppes", "ginger ale", "ginger beer", "red bull", "monster", "guarana", "ice tea", "iced tea",
        "limonada", "lemonade", "orangina", "kombucha",
        "super bock", "sagres", "heineken", "estrella", "corona", "carlsberg", "guinness", "budweiser", "imperial",
        "cafe", "cafes", "expresso", "espresso", "cappuccino", "capuccino", "latte", "descafeinado", "galao",
        "abatanado", "carioca", "chocolate quente", "hot chocolate", "tea", "teas", "infusao", "infusoes",
        "cha preto", "cha verde", "cha gelado", "milkshake", "smoothie", "batido",
        "cocktail", "cocktails", "mocktail", "mojito", "caipirinha", "caipiroska", "caipirao", "margarita",
        "negroni", "cosmopolitan", "daiquiri", "pina colada", "aperol", "campari", "baileys", "amarguinha",
        "ginjinha", "jagermeister", "shot", "shots"
    ])

    /// Mixed drinks made with wine: wine is in them, but they are not a wine to order by the bottle.
    static let mixedDrinks: Set<String> = [
        "sangria", "sangrias", "spritz", "mimosa", "bellini", "kir", "kir royal", "tonico", "tonica", "tonic",
        "porto tonico", "white port tonic", "vinho quente", "mulled wine", "gluhwein", "vin chaud", "tinto de verano",
        "clerico"
    ]

    /// A line that names another drink, a dish or a mix (WINELIST-R04a): "Coca-Cola", "Água das Pedras", "Gin
    /// tónico", "Sangria". A grape, a word for wine or a wine producer's word ("Quinta da Água Alta") keep it a wine,
    /// unless it is a mix.
    public static func isOtherItem(_ entry: WineListEntry, grapes: [String]) -> Bool {
        let folded = WineText.folded(([entry.name] + entry.details).joined(separator: " "))
        let says = { (words: Set<String>) in words.contains { folded.contains(" \($0) ") } }
        if says(mixedDrinks) { return true }
        guard says(otherItems) else { return false }
        return grapes.isEmpty && !says(WineEvidence.wineWords) && !says(WineEvidence.producerWords)
    }

    /// Whether the page is a wine list (WINELIST-R04a), after its lines were taken for wines:
    /// - a heading that only a wine list prints ("Tintos", "Carta de vinhos", "Red wines"), or two that say
    ///   different types ("Porto" alone is a city as well);
    /// - otherwise, two wines it is sure of (the catalog's, or with a grape on the line), or one that is a good part
    ///   of what the page lists.
    /// A page with almost nothing read is left to "try closer": it may be a list, out of focus.
    public static func isWineList(_ contents: WineListContents, wines: [WineListWine]) -> Bool {
        if wines.isEmpty && contents.rowCount < 3 { return true }
        if contents.wineHeadings.contains(where: WineListSection.provesWineList) { return true }
        if Set(contents.wineHeadings.compactMap(WineListSection.type(of:))).count >= 2 { return true }
        let sure = wines.filter { $0.isKnown || !$0.wine.grapes.isEmpty }.count
        return sure >= 2 || (sure == 1 && wines.count * 2 >= contents.entries.count)
    }
}
