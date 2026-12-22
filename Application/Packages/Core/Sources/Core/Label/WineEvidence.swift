import Foundation

/// Whether the photos show a wine's label at all (CELLAR-R21a): a bag of sugar has a name in big type too, and
/// without this it would be read as a wine the catalog does not know, with the catalog's average map.
///
/// Judged only on what was read on the photos and what the parser made of it, never on the model's reading: the
/// model fills in a wine whatever it is shown.
///
/// - A strong sign is enough: a grape, a word for wine ("vinho", "vin", "espumante"…), or the alcohol written as
///   wine writes it ("13,5% vol").
/// - Otherwise it takes three weak ones, each of which food labels also carry: an appellation or wine region, an
///   appellation category (DOC, IGP), a colour word ("branco"), a wine producer's word ("Quinta", "Château"),
///   sulfites, a legal ageing term, a medal.
/// - Beer, spirits, cider, vinegar and juice say "% vol" and "tinto" too: with one of their words, only a grape or
///   a word for wine makes it a wine.
public enum WineEvidence {
    static let weakSignsNeeded = 3
    /// The strength of still, sparkling and fortified wines; beer starts lower, spirits higher.
    public static let wineStrength = 4.5...23.0

    public static func isWine(_ text: LabelText, facts: LabelFacts) -> Bool {
        let folded = WineText.folded(text.lines.map(\.text).joined(separator: " "))
        let says = { (words: Set<String>) in words.contains { folded.contains(" \($0) ") } }
        let namesWine = says(wineWords)
        if says(otherProducts), !namesWine, facts.grapes.isEmpty { return false }
        let alcohol = LabelParser.labeledAlcohol(in: text.lines, within: wineStrength) != nil
        if namesWine || !facts.grapes.isEmpty || alcohol { return true }
        let weak = [
            facts.appellation != nil || facts.region != nil,
            text.lines.contains { CertificationKeywords.category(in: $0.text) != nil },
            facts.type != nil,
            says(producerWords),
            says(sulfites),
            facts.designation != nil,
            !facts.awards.isEmpty
        ]
        return weak.filter { $0 }.count >= weakSignsNeeded
    }

    /// CELLAR-R16e: whether what the camera reads is a wine's label, not any text that names a wine. A screen, a
    /// page or a menu says "wine" too ("Let's find the wines you'll love"): the word alone proves nothing. A grape, or
    /// the alcohol as wine writes it ("13% vol"), is enough, as for `isWine`; otherwise it takes two signs only a
    /// label carries: a vintage, an appellation or region, an appellation category (DOC, IGP), a wine producer's word ("Quinta"), or a word for wine alone on a short
    /// line ("VINHO VERDE", "Vin de France"). Never a label with a word of another drink and no grape.
    public static func isLabel(_ text: LabelText, facts: LabelFacts) -> Bool {
        let folded = WineText.folded(text.lines.map(\.text).joined(separator: " "))
        let says = { (words: Set<String>) in words.contains { folded.contains(" \($0) ") } }
        if says(otherProducts), facts.grapes.isEmpty { return false }
        if !facts.grapes.isEmpty || LabelParser.labeledAlcohol(in: text.lines, within: wineStrength) != nil {
            return true
        }
        let shortWineLine = text.lines.contains { line in
            let tokens = WineText.tokens(line.text)
            let lineFolded = " " + tokens.joined(separator: " ") + " "
            return tokens.count <= 4 && wineWords.contains { lineFolded.contains(" \($0) ") }
        }
        let signs = [
            facts.vintage != nil,
            facts.appellation != nil || facts.region != nil,
            text.lines.contains { CertificationKeywords.category(in: $0.text) != nil },
            says(producerWords),
            shortWineLine
        ]
        return signs.filter { $0 }.count >= 2
    }

    /// CELLAR-R16f: whether the front shows one field that proves a wine: a grape, the alcohol as wine writes it, a
    /// place, a category (DOC, IGP), a producer's word ("Quinta") or a word for wine on a short line. A vintage alone
    /// is a year on any page, and proves nothing. With the name, it is all the front needs.
    public static func hasProof(_ text: LabelText, facts: LabelFacts) -> Bool {
        if isOtherProduct(text), facts.grapes.isEmpty { return false }
        return !facts.grapes.isEmpty
            || LabelParser.labeledAlcohol(in: text.lines, within: wineStrength) != nil
            || facts.appellation != nil || facts.region != nil
            || text.lines.contains { CertificationKeywords.category(in: $0.text) != nil }
            || !provingLines(in: text).isEmpty
    }

    /// The short lines that prove a wine as they are printed, to show them: "VINHO VERDE", "Quinta do Vale".
    public static func provingLines(in text: LabelText) -> [String] {
        text.lines.map(\.text).filter { line in
            let tokens = WineText.tokens(line)
            let folded = " " + tokens.joined(separator: " ") + " "
            guard !folded.contains(" quinta feira ") else { return false }
            return (tokens.count <= 4 && wineWords.contains { folded.contains(" \($0) ") })
                || (tokens.count <= 6 && producerWords.contains { folded.contains(" \($0) ") })
        }
    }

    private static func isOtherProduct(_ text: LabelText) -> Bool {
        let folded = WineText.folded(text.lines.map(\.text).joined(separator: " "))
        return otherProducts.union(oils).contains { folded.contains(" \($0) ") }
    }

    /// Olive oil has a place and a category as wine does ("Azeite do Alentejo DOP"). Only for the front: a back label
    /// may pair the wine with it.
    private static let oils: Set<String> = ["azeite", "olive oil", "aceite de oliva", "olio extra vergine", "huile d olive"]

    /// CELLAR-R16e: any one sign of a wine label in the text, for the scanner to say it is reading one: a grape, the
    /// alcohol, a vintage, a place, a category, a producer's word or the word wine. Less than `isLabel` asks: only
    /// enough to tell a label being read from any text in view.
    public static func hasLabelSign(_ text: LabelText, facts: LabelFacts) -> Bool {
        let folded = WineText.folded(text.lines.map(\.text).joined(separator: " "))
        let says = { (words: Set<String>) in words.contains { folded.contains(" \($0) ") } }
        if says(otherProducts), facts.grapes.isEmpty { return false }
        return !facts.grapes.isEmpty
            || LabelParser.labeledAlcohol(in: text.lines, within: wineStrength) != nil
            || facts.vintage != nil
            || facts.appellation != nil || facts.region != nil
            || text.lines.contains { CertificationKeywords.category(in: $0.text) != nil }
            || says(producerWords) || says(wineWords)
    }

    /// Folded, matched as whole words.
    static let wineWords: Set<String> = [
        "vinho", "vinhos", "wine", "wines", "vin", "vins", "vino", "vini", "vinos", "wein", "weine", "weisswein",
        "rotwein", "rosewein", "schaumwein", "espumante", "espumoso", "champagne", "prosecco", "cremant", "sekt",
        "spumante", "franciacorta", "vinho do porto", "port wine", "vin doux naturel", "vinho generoso"
    ]

    /// Drinks and foods whose labels look like a wine's.
    static let otherProducts: Set<String> = [
        "cerveja", "beer", "biere", "birra", "cerveza", "bier", "pilsner", "pils", "lager", "stout", "malte", "malt",
        "lupulo", "hops", "hopfen", "vodka", "gin", "whisky", "whiskey", "rum", "rhum", "tequila", "mezcal",
        "cachaca", "brandy", "cognac", "grappa", "licor", "liqueur", "liquore", "cidra", "cider", "cidre", "sidra",
        "vinagre", "vinegar", "vinaigre", "aceto", "essig", "balsamico", "sumo", "suco", "juice", "succo", "zumo",
        "saft", "nectar", "refrigerante", "soda"
    ]

    /// The producer's words only a wine label uses ("Casa", "Monte" or "Family" name anything).
    static let producerWords: Set<String> = [
        "quinta", "chateau", "domaine", "bodega", "bodegas", "herdade", "tenuta", "weingut", "cantina", "cantine",
        "winery", "vineyard", "vineyards", "adega", "clos", "fattoria", "azienda agricola", "vinicola", "vitivinicola"
    ]

    static let sulfites: Set<String> = [
        "sulfitos", "sulfites", "sulphites", "solfiti", "sulfiti", "sulfite", "sulfito", "sulfiet", "sulfiete"
    ]
}
