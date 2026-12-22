import Core
import Foundation

/// CELLAR-R16b, R16f: what the recording has read of the wine so far, each value with its line out of the label, in
/// the order a label says it: the name, the producer when it is not the name, the place, the vintage, the grapes, the
/// alcohol, then the quality term and the lines that prove a wine ("VINHO VERDE"), when nothing before says them.
enum NewNoteLiveChips {
    static let mostGrapes = 4
    /// CELLAR-R16f: the name and what proves the wine, at least.
    static let fewest = 2

    static func build(_ facts: LabelFacts?, provingLines: [String] = []) -> [String] {
        guard let facts else { return [] }
        var chips: [String] = []
        func add(_ value: String?) {
            guard let value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty,
                  !chips.contains(where: { $0.localizedCaseInsensitiveCompare(value) == .orderedSame }) else { return }
            chips.append(value)
        }
        /// Only when no value shown has all of its words already.
        func addNew(_ value: String?) {
            guard let value else { return }
            let words = Set(WineText.tokens(value))
            guard !words.isEmpty, !chips.contains(where: { words.isSubset(of: WineText.tokens($0)) }) else { return }
            add(value)
        }
        add(facts.name)
        add(facts.producer)
        add(facts.appellation ?? facts.region)
        add(facts.vintage.map(String.init))
        facts.grapes.prefix(mostGrapes).forEach { add($0) }
        add(facts.alcohol.map { "\($0.formatted(.number.precision(.fractionLength(0...1))))%" })
        addNew(facts.designation)
        provingLines.forEach { addNew($0) }
        return chips
    }
}
