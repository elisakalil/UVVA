import Core
import Foundation

/// Finds the wine of a label in the catalog on the phone (CELLAR-R17): by the words of its name and producer,
/// helped by the vintage and the type.
public enum LabelMatch {
    /// Under this a wine is not offered at all.
    static let minimumScore = 0.4
    /// From this up, with name and producer each half found, the match is taken as it is.
    static let confidentScore = 0.75

    public static func best(for facts: LabelFacts, in index: LabelCatalogIndex) -> LabelMatchResult? {
        let label = labelTokens(facts)
        let candidates = index.candidates(sharing: label)
        let scored = candidates
            .map { (entry: $0, score: score($0, label: label, facts: facts)) }
            .filter { $0.score.total >= minimumScore }
        guard let best = scored.min(by: { lhs, rhs in
            if lhs.score.total != rhs.score.total { return lhs.score.total > rhs.score.total }
            return lhs.entry.wine.id < rhs.entry.wine.id
        }) else { return sameWine(as: facts, among: candidates) }
        let confident = best.score.total >= confidentScore && best.score.name >= 0.5 && best.score.producer >= 0.5
            && best.score.found >= 2
        if !confident, let same = sameWine(as: facts, among: candidates) { return same }
        return LabelMatchResult(wine: wine(best.entry.wine, as: facts, confident: confident),
                                score: min(1, best.score.total), isConfident: confident)
    }

    /// CELLAR-R17d: the catalog's wine a label is of, only when it is that very wine: the same name's own words both
    /// ways, the same producer, the same quality term and type. The same producer's wine of the same grape and place
    /// with another name is another wine, maybe a new one. A wine without a name of its own must also share its grape
    /// and place. Without the producer, a name only one producer has.
    public static func recognized(_ facts: LabelFacts, in index: LabelCatalogIndex,
                                  words: WineNameWords) -> LabelMatchResult? {
        guard let name = facts.name, facts.hasName else { return nil }
        let labelQualities = WineNameWords.qualities(in: [name, facts.designation].compactMap { $0 }.joined(separator: " "))
        let producer = facts.producer.map(WineNameWords.telling) ?? []
        let labelGrapes = words.grapes(in: ([name] + facts.grapes).joined(separator: " "))
        let nameGrapes = words.grapes(in: name)
        let shared = WineText.significantTokens(name).union(producer)

        var sure: [LabelCatalogEntry] = [], unproven: [LabelCatalogEntry] = []
        for entry in index.candidates(sharing: shared) {
            let wine = entry.wine
            if let type = facts.type, !wine.type.isEmpty, type != wine.type { continue }
            guard WineNameWords.qualities(in: [wine.name, wine.designation].compactMap { $0 }.joined(separator: " "))
                    == labelQualities else { continue }
            let places = [facts.appellation, facts.region, facts.country, wine.appellation, wine.region, wine.country]
            let ownRead = words.own(name, producer: facts.producer, places: places)
            let own = words.own(wine.name, producer: wine.producer, places: places)
            let wineGrapes = words.grapes(in: wine.name)
            guard ownRead.isEmpty == own.isEmpty, WineNameWords.areSame(ownRead, own) else { continue }
            // A place in one of the names ("Castillo de Almansa") must be said by the other wine too.
            let labelSays = WineText.significantTokens(([name, facts.producer, facts.appellation, facts.region, facts.country]
                .compactMap { $0 }).joined(separator: " "))
            let wineSays = WineText.significantTokens(([wine.name, wine.producer, wine.appellation, wine.region, wine.country]
                .compactMap { $0 }).joined(separator: " "))
            let wineNamed = words.own(wine.name, producer: wine.producer, places: [])
            let labelNamed = words.own(name, producer: facts.producer, places: [])
            guard wineNamed.isEmpty || WineNameWords.isWithin(wineNamed, labelSays),
                  labelNamed.isEmpty || WineNameWords.isWithin(labelNamed, wineSays) else { continue }
            let made = WineNameWords.telling(producer: wine.producer)
            let isSameProducer = WineNameWords.isWithin(producer, made) || WineNameWords.isWithin(made, producer)
            if own.isEmpty {
                let labelPlaces = Set([name, facts.appellation, facts.region].compactMap { $0 }.flatMap(WineText.tokens))
                let winePlaces = entry.name.subtracting(wineGrapes).subtracting(entry.producer)
                    .filter { WineNameWords.qualities(in: $0).isEmpty }
                    .intersection(places.compactMap { $0 }.flatMap(WineText.tokens))
                guard isSameProducer, wineGrapes.isEmpty == nameGrapes.isEmpty, wineGrapes.isSubset(of: labelGrapes),
                      winePlaces.isSubset(of: labelPlaces) else { continue }
                sure.append(entry)
            } else {
                // Two grapes in the two names are two wines: "Oak Cask Syrah", "Oak Cask Malbec".
                if !wineGrapes.isEmpty, !labelGrapes.isEmpty, wineGrapes.isDisjoint(with: labelGrapes) { continue }
                if isSameProducer {
                    sure.append(entry)
                } else if own.count >= 2, producer.isEmpty || facts.producerProof?.isGuess == true {
                    unproven.append(entry)
                }
            }
        }
        if sure.isEmpty, Set(unproven.map(\.producer)).count == 1 { sure = unproven }
        // The same name in red and in white, and the label's color not read: which one, nobody can say.
        if facts.type == nil, Set(sure.map(\.wine.type)).count > 1 { return nil }
        func rank(_ entry: LabelCatalogEntry) -> Int {
            (WineText.tokens(entry.wine.name) == WineText.tokens(name) ? 8 : 0)
                + (words.grapes(in: entry.wine.name) == labelGrapes ? 4 : 0)
                + (entry.wine.vintage == facts.vintage ? 2 : entry.wine.vintage == nil ? 1 : 0)
        }
        let best = sure.max { (rank($0), $1.wine.id) < (rank($1), $0.wine.id) }
        return best.map { LabelMatchResult(wine: wine($0.wine, as: facts, confident: true), score: 1, isConfident: true) }
    }

    /// CELLAR-R13a: the catalog wine with the very name and producer read, ignoring case and accents, taken as sure
    /// when the words alone are not enough (a name of one word, a producer inside the name). A type read that is not
    /// the wine's makes another wine: a producer's red and white Reserva share the name. Of its vintages, the one read
    /// first, then one without a year; another vintage becomes the one read in `wine(_:as:confident:)`.
    private static func sameWine(as facts: LabelFacts, among candidates: [LabelCatalogEntry]) -> LabelMatchResult? {
        guard let name = facts.name, !WineText.tokens(name).isEmpty else { return nil }
        let identity = WineKey.make(producer: facts.producer ?? "", name: name, vintage: nil)
        let same = candidates.filter {
            WineKey.make(producer: $0.wine.producer, name: $0.wine.name, vintage: nil) == identity
                && (facts.type == nil || facts.type == $0.wine.type)
        }
        let found = same.first { $0.wine.vintage != nil && $0.wine.vintage == facts.vintage }
            ?? same.first { $0.wine.vintage == nil }
            ?? same.first
        return found.map { LabelMatchResult(wine: wine($0.wine, as: facts, confident: true), score: 1, isConfident: true) }
    }

    /// Every word of the lines that could be the name or producer, and of the appellation and region, since a wine
    /// can be named after them ("Douro").
    private static func labelTokens(_ facts: LabelFacts) -> Set<String> {
        let texts = facts.titleLines + [facts.name, facts.producer, facts.appellation, facts.region].compactMap { $0 }
        return texts.reduce(into: Set<String>()) { $0.formUnion(WineText.significantTokens($1)) }
    }

    private static func score(_ entry: LabelCatalogEntry, label: Set<String>,
                              facts: LabelFacts) -> (total: Double, name: Double, producer: Double, found: Int) {
        let foundName = entry.name.intersection(label).count
        let foundProducer = entry.producer.subtracting(entry.name).intersection(label).count
        let name = entry.name.isEmpty ? 0 : Double(foundName) / Double(entry.name.count)
        let producer = entry.producer.isEmpty ? name : Double(entry.producer.intersection(label).count) / Double(entry.producer.count)
        var total = 0.55 * name + 0.45 * producer
        if let vintage = facts.vintage, let wineVintage = entry.wine.vintage {
            total += vintage == wineVintage ? 0.1 : -0.05
        }
        if let type = facts.type, type != entry.wine.type { total -= 0.25 }
        return (total, name, producer, foundName + foundProducer)
    }

    /// The catalog wine as the label shows it: with what this reading adds to it (its grapes, notes and pairings),
    /// and another vintage makes another wine (CELLAR-R13a), with the same profile and the label's alcohol.
    private static func wine(_ wine: Wine, as facts: LabelFacts, confident: Bool) -> Wine {
        guard confident else { return wine }
        let wine = wine.adding(facts)
        guard let vintage = facts.vintage, vintage != wine.vintage else { return wine }
        var other = wine
        other.vintage = vintage
        other.id = WineKey.make(producer: wine.producer, name: wine.name, vintage: vintage)
        other.alcohol = facts.alcohol ?? wine.alcohol
        return other
    }
}
