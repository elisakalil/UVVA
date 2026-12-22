import Foundation

/// CELLAR-R17d: the words of a wine's name that are its own, and those any wine may share: its grape, its color, its
/// quality term, where it is from, who made it.
public struct WineNameWords: Sendable {
    /// Quality and ageing terms, with their spellings in other languages under one.
    static let qualities: [String: String] = [
        "reserva": "reserva", "reserve": "reserva", "riserva": "reserva", "grande": "grande", "gran": "grande",
        "grand": "grande", "crianza": "crianza", "roble": "roble", "superior": "superior", "superiore": "superior",
        "premium": "premium", "escolha": "escolha", "selection": "selecao", "seleccion": "selecao",
        "selecao": "selecao", "selecionada": "selecao", "seleccionada": "selecao", "cru": "cru", "premier": "premier",
        "kabinett": "kabinett", "spatlese": "spatlese", "auslese": "auslese", "classico": "classico",
        "especial": "especial", "special": "especial", "velhas": "velhas", "old": "velhas", "vieilles": "velhas"
    ]

    static let colors: Set<String> = Set(LabelKeywords.types.flatMap(\.words).filter { !$0.contains(" ") })
        .union(["blancs", "tinta", "sweet", "doce", "demi"])

    /// Words any wine may have in its name.
    static let shared: Set<String> = Set(qualities.keys).union(colors).union(LabelKeywords.generic)
        .union(CatalogWineNames.generic)

    private let grapes: Set<String>

    public init(vocabulary: LabelVocabulary) {
        grapes = Set(vocabulary.grapeTypes.keys.flatMap(WineText.tokens).filter { $0.count >= 4 })
    }

    /// The name's own words: what is left without the shared ones.
    public func own(_ name: String, producer: String?, places: [String?]) -> Set<String> {
        WineText.significantTokens(name).subtracting(Self.shared).subtracting(grapes)
            .subtracting(WineText.tokens(producer ?? ""))
            .subtracting(places.compactMap { $0 }.flatMap(WineText.tokens))
    }

    public func grapes(in text: String) -> Set<String> { grapes.intersection(WineText.tokens(text)) }

    public static func qualities(in text: String) -> Set<String> {
        Set(WineText.tokens(text).compactMap { qualities[$0] })
    }

    /// The words that tell a producer from another: not "Château" or "Quinta", unless there is nothing else.
    public static func telling(producer: String) -> Set<String> {
        let words = Set(WineText.tokens(producer)).subtracting(LabelKeywords.sentenceStarts)
            .subtracting(["de", "do", "da", "dos", "das", "du", "des", "del", "di", "et", "y", "of", "and", "d", "s", "l"])
        let telling = words.subtracting(LabelKeywords.producerMarks)
        return telling.isEmpty ? words : telling
    }

    /// The same words both ways, one letter wrong allowed in a word of five or more.
    public static func areSame(_ lhs: Set<String>, _ rhs: Set<String>) -> Bool {
        lhs.allSatisfy { isIn(rhs, $0) } && rhs.allSatisfy { isIn(lhs, $0) }
    }

    /// The words of one all in the other: "Ravasqueira" is "Monte da Ravasqueira".
    public static func isWithin(_ lhs: Set<String>, _ rhs: Set<String>) -> Bool {
        !lhs.isEmpty && lhs.allSatisfy { isIn(rhs, $0) }
    }

    private static func isIn(_ words: Set<String>, _ word: String) -> Bool {
        words.contains(word) || (word.count >= 5 && words.contains {
            $0.count >= 5 && abs($0.count - word.count) <= 1
                && LabelScan.distance(Array($0.utf8), Array(word.utf8), limit: 1) <= 1
        })
    }
}
