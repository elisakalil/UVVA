import Foundation

/// CELLAR-R16e: the catalog's wine names, as a proof that the text in view is a wine label. A front that shows only
/// its name ("POUCA ROUPA") has no grape, alcohol or region to prove it; the very name of a catalog wine does.
/// Only names that tell a wine apart count: "Pouca Roupa Tinto" counts as "pouca roupa", "Reserva" alone never.
public struct CatalogWineNames: Sendable {
    /// Folded core names, their words joined by single spaces.
    private let names: Set<String>
    /// The most words a core name has, for the phrases to look for in the text.
    private let longest: Int
    /// CELLAR-R17: a brand, the first words of a core name ("conde arraiolos"), with its one producer ("Herdade das
    /// Mouras"); a brand two producers share is left out.
    private let brands: [String: String]

    public init(wines: [Wine]) {
        let names = Set(wines.compactMap { Self.core($0.name) })
        self.names = names
        longest = names.map { $0.split(separator: " ").count }.max() ?? 0
        var producers: [String: Set<String>] = [:]
        for wine in wines where !wine.producer.isEmpty {
            guard let core = Self.core(wine.name) else { continue }
            let words = core.split(separator: " ").map(String.init)
            for count in 1...words.count {
                let brand = words.prefix(count).joined(separator: " ")
                guard Self.isBrand(brand) else { continue }
                producers[brand, default: []].insert(wine.producer)
            }
        }
        brands = producers.compactMapValues { $0.count == 1 ? $0.first : nil }
    }

    /// A brand tells a wine apart: two words or more, or one long one, of eight letters or more in all.
    private static func isBrand(_ brand: String) -> Bool {
        let letters = brand.filter(\.isLetter).count
        return letters >= 8 && (brand.contains(" ") || letters >= 9)
    }

    /// CELLAR-R17: who makes the wine a name names, when the catalog has its brand from one producer only: "Conde
    /// de Arraiolos Superior" is Herdade das Mouras', as the catalog's "Conde de Arraiolos Premium" is. The longest
    /// brand wins.
    public func producer(named name: String) -> String? {
        guard let core = Self.core(name) else { return nil }
        let words = core.split(separator: " ").map(String.init)
        for count in stride(from: words.count, through: 1, by: -1) {
            if let producer = brands[words.prefix(count).joined(separator: " ")] { return producer }
        }
        return nil
    }

    /// The name without the words every wine shares (its color, "Reserva", the year), or nil when what is left
    /// could be anything: one short word, or nothing.
    static func core(_ name: String) -> String? {
        let words = WineText.tokens(name).filter { Int($0) == nil && !generic.contains($0) }
        guard !words.isEmpty else { return nil }
        if words.count == 1, words[0].count < 6 { return nil }
        return words.joined(separator: " ")
    }

    /// True when the lines, read in order, hold a catalog wine's core name as whole words.
    public func isNamed(in lines: [LabelLine]) -> Bool {
        guard longest > 0 else { return false }
        let tokens = WineText.tokens(lines.map(\.text).joined(separator: " "))
        guard !tokens.isEmpty else { return false }
        for start in tokens.indices {
            for count in 1...min(longest, tokens.count - start) {
                if names.contains(tokens[start..<(start + count)].joined(separator: " ")) { return true }
            }
        }
        return false
    }

    /// Words of a wine's name that do not tell it from another.
    static let generic: Set<String> = [
        "tinto", "branco", "rose", "rosado", "red", "white", "blanc", "blanco", "rouge", "rosso", "bianco", "tinta",
        "reserva", "reserve", "riserva", "grande", "gran", "grand", "colheita", "selecionada", "selection",
        "selecao", "classico", "classic", "superiore", "brut", "extra", "seco", "dry", "doce", "sweet", "espumante",
        "sparkling", "vinho", "vino", "vin", "wine", "wein", "doc", "docg", "aoc", "igp", "igt", "do", "de", "da",
        "di", "del", "du", "la", "le", "el", "the", "of", "e", "et", "y", "and", "magnum", "edicao", "edition",
        "limited", "limitada", "especial", "special", "old", "vines", "vinhas", "velhas", "estate", "cuvee", "nature",
        "superior", "premium"
    ]
}
