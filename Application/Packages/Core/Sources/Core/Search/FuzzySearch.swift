import Foundation

/// A search that forgives a typo and never comes back empty while there is something to show.
///
/// 1. **As typed**: every word of the query is in one of the fields, ignoring case and accents ("dao" finds "Dão").
///    The items keep the order they came in.
/// 2. **Close**: when nothing holds the query as typed, each word may be a letter or two off a word of the fields, or
///    off its start while it is still being typed ("Malbek" finds "Malbec", "Joao Sliva" finds "João Silva").
/// 3. **Nearest**: when nothing is that close either, the few items nearest to the query, so the search always offers
///    something instead of "nothing found".
///
/// The first field is the item's name: at the same distance, a name beats a match in its other fields.
public enum FuzzySearch {
    public struct Results<Item> {
        public var items: [Item]
        /// Nothing holds the query as typed: these are the closest instead ("Closest to …").
        public var isApproximate: Bool

        public init(items: [Item], isApproximate: Bool) {
            self.items = items
            self.isApproximate = isApproximate
        }
    }

    /// How many items "nearest" offers.
    public static let suggestionLimit = 5

    /// The items for `query`, searched in `fields` (the name first). A blank query keeps every item.
    public static func search<Item>(_ items: [Item], query: String, limit: Int = suggestionLimit,
                                    fields: (Item) -> [String]) -> Results<Item> {
        let words = words(query)
        guard !words.isEmpty, !items.isEmpty else { return Results(items: items, isApproximate: false) }
        let candidates = items.map { Candidate(fields: fields($0).map(folded)) }

        let asTyped = items.indices.filter { candidates[$0].holds(words) }
        if !asTyped.isEmpty { return Results(items: asTyped.map { items[$0] }, isApproximate: false) }

        let scores = items.indices.map { (index: $0, score: candidates[$0].score(words)) }
        let close = scores.filter(\.score.isClose).sorted { ($0.score.cost, $0.score.outsideName, $0.index)
            < ($1.score.cost, $1.score.outsideName, $1.index) }
        if !close.isEmpty { return Results(items: close.map { items[$0.index] }, isApproximate: true) }

        let nearest = scores.sorted { ($0.score.closeness, $0.score.outsideName, $0.index)
            < ($1.score.closeness, $1.score.outsideName, $1.index) }
        return Results(items: nearest.prefix(max(limit, 1)).map { items[$0.index] }, isApproximate: true)
    }

    // MARK: Text

    /// The words of a query, folded.
    public static func words(_ text: String) -> [String] {
        folded(text).split(separator: " ").map(String.init)
    }

    /// Lowercase, no accents, words split on anything but letters: "Grüner-Veltliner" and "gruner veltliner" match.
    public static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// How many letters may be off: none for a short word, where one letter makes another word.
    public static func tolerance(for word: String) -> Int? {
        switch word.count {
        case ..<4: nil
        case 4...6: 1
        default: 2
        }
    }

    /// The letters to change, add, take out or swap with the next to turn one into the other: "syrha" is one off
    /// "syrah" (Levenshtein, with a swap counted once).
    public static func distance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        guard !a.isEmpty else { return b.count }
        guard !b.isEmpty else { return a.count }
        var beforePrevious = [Int]()
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    current[j] = min(current[j], beforePrevious[j - 2] + 1)
                }
            }
            beforePrevious = previous
            previous = current
        }
        return previous[b.count]
    }
}

private extension FuzzySearch {
    struct Candidate {
        /// Folded; the name first.
        var fields: [String]
        var fieldWords: [[String]]

        init(fields: [String]) {
            self.fields = fields
            fieldWords = fields.map { $0.split(separator: " ").map(String.init) }
        }

        func holds(_ words: [String]) -> Bool {
            words.allSatisfy { word in fields.contains { $0.contains(word) } }
        }

        func score(_ words: [String]) -> Score {
            var score = Score()
            for word in words {
                let (cost, inName) = best(word)
                score.cost += cost
                score.closeness += Double(cost) / Double(word.count)
                if !inName { score.outsideName += 1 }
                if cost > (FuzzySearch.tolerance(for: word) ?? 0) { score.isClose = false }
            }
            return score
        }

        /// The fewest letters off for one word, and whether the name gives it; the name wins a tie.
        private func best(_ word: String) -> (cost: Int, inName: Bool) {
            var best = (cost: Int.max, inName: false)
            for (index, field) in fields.enumerated() {
                let cost = field.contains(word) ? 0 : fieldWords[index].map { Self.cost(word, $0) }.min() ?? word.count
                if cost < best.cost { best = (cost, index == 0) }
                if best.cost == 0 { break }
            }
            return best.cost == .max ? (word.count, false) : best
        }

        /// Off the whole word, or off its start while it is still being typed ("malbe" → "malbec").
        private static func cost(_ word: String, _ fieldWord: String) -> Int {
            let whole = FuzzySearch.distance(word, fieldWord)
            guard fieldWord.count > word.count else { return whole }
            return min(whole, FuzzySearch.distance(word, String(fieldWord.prefix(word.count))))
        }
    }

    struct Score {
        var cost = 0
        /// Letters off for each letter typed, for the nearest.
        var closeness = 0.0
        /// Words found only outside the name.
        var outsideName = 0
        /// Every word within its tolerance.
        var isClose = true
    }
}
