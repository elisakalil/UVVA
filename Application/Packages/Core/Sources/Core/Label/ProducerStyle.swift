import Foundation

/// CELLAR-R17c: how much a text looks like a producer and not like a wine's name, learned from the catalog's own
/// producers and names: their words, the first and the last, the words' endings and how many there are. Over catalog
/// producers it had never seen, it told the two apart 88% of the time (82% in Portugal), 97% when it was sure.
struct ProducerStyle: Sendable {
    /// Under this many producers there is nothing to learn from.
    static let fewestProducers = 200
    /// How much each trait says: they come together ("quinta" is a word and the first one), so each counts half.
    private static let traitWeight = 0.5

    private var weights: [String: Double] = [:]
    private var lengths: [Double] = []

    init(wines: [Wine], grapes: Set<String>) {
        var asProducer: [String: Double] = [:], asName: [String: Double] = [:]
        var producerLengths = [Double](repeating: 1, count: 6), nameLengths = producerLengths
        var producers: [String: [String]] = [:]
        var names = Set<String>()
        for wine in wines where !wine.producer.isEmpty {
            let producer = producers[wine.producer] ?? {
                let words = Self.words(wine.producer)
                producers[wine.producer] = words
                guard !words.isEmpty else { return words }
                Self.traits(words).forEach { asProducer[$0, default: 0] += 1 }
                producerLengths[min(words.count, 5)] += 1
                return words
            }()
            // The name's own words: not its producer's, its grape's or its color's.
            let name = Self.words(wine.name).filter {
                !producer.contains($0) && !grapes.contains($0) && !Self.shared.contains($0)
            }
            guard name.contains(where: { $0.count >= 4 }),
                  names.insert(wine.producer + "|" + name.joined(separator: " ")).inserted else { continue }
            Self.traits(name).forEach { asName[$0, default: 0] += 1 }
            nameLengths[min(name.count, 5)] += 1
        }
        guard producers.count >= Self.fewestProducers, !names.isEmpty else { return }
        let producerCount = Double(producers.count), nameCount = Double(names.count)
        for trait in Set(asProducer.keys).union(asName.keys) {
            let first = asProducer[trait] ?? 0, second = asName[trait] ?? 0
            // Seen once: an accident, not a trait.
            guard first + second >= 2 else { continue }
            weights[trait] = Self.traitWeight * (log((first + 0.5) / (producerCount + 1)) - log((second + 0.5) / (nameCount + 1)))
        }
        lengths = zip(producerLengths, nameLengths).map { log($0 / (producerCount + 5)) - log($1 / (nameCount + 5)) }
    }

    /// Above 0, more like a producer; below, more like a wine's name; 0 when it cannot tell.
    func score(_ text: String) -> Double {
        let words = Self.words(text)
        guard !words.isEmpty, !lengths.isEmpty else { return 0 }
        return Self.traits(words).reduce(lengths[min(words.count, 5)]) { $0 + (weights[$1] ?? 0) }
    }

    private static func words(_ text: String) -> [String] { WineText.tokens(text).filter { Int($0) == nil } }

    private static func traits(_ words: [String]) -> Set<String> {
        var traits = Set(words.map { "w:" + $0 })
        if let first = words.first { traits.insert("i:" + first) }
        if let last = words.last { traits.insert("f:" + last) }
        for word in words where word.count >= 4 { traits.insert("s:" + word.suffix(3)) }
        return traits
    }

    /// Words of a wine, never of who made it.
    static let shared: Set<String> = [
        "tinto", "branco", "rose", "rosado", "red", "white", "blanc", "blanco", "rouge", "rosso", "bianco", "tinta",
        "reserva", "reserve", "riserva", "brut", "vinho", "vino", "vin", "wine", "doc", "docg", "aoc", "igt", "igp",
        "superior", "premium", "colheita", "classico"
    ]
}
