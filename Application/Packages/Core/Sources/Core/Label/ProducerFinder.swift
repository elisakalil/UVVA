import Foundation

/// CELLAR-R17c: what says that a text is the producer, for the certainty and the debug table.
public enum ProducerProof: String, Equatable, Sendable {
    /// "Engarrafado por…", on either label.
    case bottledBy
    /// A producer of the catalog, written on the label.
    case catalog
    /// The site or the e-mail: "anselmomendes.pt".
    case site
    /// The company's name: "…, Lda".
    case company
    /// The wine's name is a brand only one producer of the catalog has.
    case brand
    /// None of those: the text that looks most like a producer. The person is asked to confirm it.
    case likely

    /// The person is asked: a brand's producer is not on the label, and a producer the catalog lacks may use the same
    /// first words.
    public var isGuess: Bool { self == .likely || self == .brand }
}

public struct ProducerFinding: Equatable, Sendable {
    public var producer: String
    public var proof: ProducerProof
}

/// CELLAR-R17c: finds who made the wine. First the proofs, the strongest first; without one, every text of the front
/// that could be the producer gets points and the best is a guess, or nothing when it does not stand out.
public struct ProducerFinder: Sendable {
    /// How far a guess must stand out from the text that would be the name, and from a name in general.
    static let guessMargin = 1.0
    /// More when guessing splits one block of type in two: "RAVASQUEIRA" right over "Ponto Forte".
    static let splitMargin = 3.0

    private let style: ProducerStyle
    private let names: CatalogWineNames
    /// The catalog's producers by their folded words, and by those run together, as a site writes them.
    private let producers: [String: String]
    private let sites: [String: String]
    private let keysByLength: [Int: [(key: String, bytes: [UInt8])]]
    private let grapes: Set<String>
    /// The telling words of each producer's wines: one of them on the label too makes a one-word producer sure.
    private let wineWords: [String: Set<String>]

    public init(wines: [Wine], vocabulary: LabelVocabulary, names: CatalogWineNames) {
        let grapes = Set(vocabulary.grapeTypes.keys.flatMap(WineText.tokens))
        self.grapes = grapes
        style = ProducerStyle(wines: wines, grapes: grapes)
        self.names = names
        producers = vocabulary.producers
        sites = Dictionary(producers.map { ($0.key.replacingOccurrences(of: " ", with: ""), $0.value) },
                           uniquingKeysWith: { first, _ in first }).filter { $0.key.count >= 7 }
        keysByLength = Dictionary(grouping: producers.keys.filter(Self.isTelling).map { ($0, Array($0.utf8)) },
                                  by: { $0.1.count })
            .mapValues { $0.map { (key: $0.0, bytes: $0.1) } }
        var keys: [String: String] = [:]
        var words: [String: Set<String>] = [:]
        let shared = grapes.union(CatalogWineNames.generic)
        for wine in wines where !wine.producer.isEmpty {
            let key = keys[wine.producer] ?? WineText.tokens(wine.producer).joined(separator: " ")
            keys[wine.producer] = key
            // Only one-word producers need them.
            guard !key.contains(" ") else { continue }
            words[key, default: []].formUnion(WineText.tokens(wine.name).filter {
                $0.count >= 4 && Int($0) == nil && !shared.contains($0) && $0 != key
            })
        }
        wineWords = words
    }

    /// Two words that tell something, in eight letters: enough to be known a letter or two off.
    private static func isTelling(_ key: String) -> Bool {
        key.count >= 8 && WineText.significantTokens(key).count >= 2
    }

    /// `raw`: the lines before the cleaning, which drops the ones with a site. `known`: the words read as a grape, a
    /// place or a quality term. `titleBlock`: the front's name as its biggest type gives it.
    func find(in text: LabelText, raw: [LabelLine], known: Set<String>, titleBlock: String?) -> ProducerFinding? {
        let blocks = Self.blocks(text.front, known: known)
        if let bottler = LabelParser.bottler(front: text.front, back: text.back) {
            return ProducerFinding(producer: catalogProducer(startingWith: bottler) ?? Self.withoutCompany(bottler),
                                   proof: .bottledBy)
        }
        if let found = written(on: text, blocks: blocks, known: known) {
            return ProducerFinding(producer: found, proof: .catalog)
        }
        let addresses = Self.addresses(raw)
        if let found = addresses.lazy.compactMap({ siteProducer($0) }).first {
            return ProducerFinding(producer: found, proof: .site)
        }
        if let block = blocks.first(where: { block in
            let joined = WineText.tokens(block.text).joined()
            return joined.count >= 7 && addresses.contains { $0.contains(joined) }
        }), hasName(besides: block, in: blocks) {
            return ProducerFinding(producer: block.text, proof: .site)
        }
        let guess = guess(blocks, titleBlock: titleBlock, back: text.back)
        // Another wine may start with the same words: a text of the label that looks like a producer comes first.
        if guess == nil, let titleBlock, let brand = names.producer(named: titleBlock) {
            return ProducerFinding(producer: brand, proof: .brand)
        }
        if let company = Self.company(in: text.back + raw.filter { $0.side == .back }) {
            return ProducerFinding(producer: catalogProducer(startingWith: company) ?? company, proof: .company)
        }
        return guess.map { ProducerFinding(producer: $0, proof: .likely) }
    }

    /// How much a text looks like a producer, for telling the name while the producer is not known.
    var likeness: @Sendable (String) -> Double { { [style] in style.score($0) } }

    // MARK: The catalog's producers

    /// A producer of the catalog on the label: two telling words or more anywhere, the front first; a single word
    /// only alone on its line of the front, with one of its wines' words on the label or the word again on the back,
    /// since one name in thirty has another producer's word in it. Then a letter or two off.
    private func written(on text: LabelText, blocks: [Block], known: Set<String>) -> String? {
        for (texts, isWhole) in [(blocks.map(\.text), true), (text.back.map(\.text), false)] {
            let found = texts.compactMap { longestProducer(in: WineText.tokens($0), known: known, isWhole: isWhole) }
            if let best = found.max(by: { $0.count < $1.count }) { return producers[best] }
        }
        let said = Set(text.lines.flatMap { WineText.tokens($0.text) })
        let back = Set(text.back.flatMap { WineText.tokens($0.text) })
        for block in blocks where !block.isStacked {
            let tokens = WineText.tokens(block.text)
            guard tokens.count == 1, tokens[0].count >= 4, let producer = producers[tokens[0]],
                  hasName(besides: block, in: blocks) else { continue }
            if !(wineWords[tokens[0]] ?? []).isDisjoint(with: said) || back.contains(tokens[0]) { return producer }
        }
        for block in blocks {
            if let close = closest(to: WineText.tokens(block.text).joined(separator: " ")),
               hasName(besides: block, in: blocks) { return producers[close] }
        }
        return nil
    }

    /// `isWhole`: the line's other words may only be ones any label says: "Feudi di San Gregorio" is not San Gregorio.
    private func longestProducer(in tokens: [String], known: Set<String>, isWhole: Bool) -> String? {
        guard tokens.count >= 2 else { return nil }
        for count in stride(from: min(6, tokens.count), through: 2, by: -1) {
            for start in 0...(tokens.count - count) {
                let words = tokens[start..<(start + count)]
                let key = words.joined(separator: " ")
                guard producers[key] != nil, WineText.significantTokens(key).count >= 2,
                      !words.allSatisfy({ known.contains($0) || LabelKeywords.generic.contains($0) }) else { continue }
                let others = tokens[..<start] + tokens[(start + count)...]
                guard !isWhole || others.allSatisfy({
                    Int($0) != nil || $0.count < 3 || known.contains($0) || LabelKeywords.generic.contains($0)
                        || CatalogWineNames.generic.contains($0) || Self.houseWords.contains($0)
                }) else { continue }
                return key
            }
        }
        return nil
    }

    private static let houseWords: Set<String> = ["vinhos", "vinos", "wines", "vini", "vins", "winery", "bodegas", "adega"]

    /// The one catalog producer a letter or two off the text; nil when two are.
    private func closest(to key: String) -> String? {
        guard Self.isTelling(key) else { return nil }
        let bytes = Array(key.utf8)
        let allowed = Int((Double(bytes.count) * LabelScan.tolerance).rounded(.down))
        guard allowed > 0 else { return nil }
        var found: String?
        for length in (bytes.count - allowed)...(bytes.count + allowed) {
            for producer in keysByLength[length] ?? []
            where LabelScan.distance(bytes, producer.bytes, limit: allowed) <= allowed {
                guard found == nil else { return nil }
                found = producer.key
            }
        }
        return found
    }

    /// "Anselmo Mendes Vinhos, Lda" starts with the catalog's Anselmo Mendes.
    private func catalogProducer(startingWith text: String) -> String? {
        let tokens = WineText.tokens(text)
        for count in stride(from: min(6, tokens.count), through: 1, by: -1) {
            let key = tokens.prefix(count).joined(separator: " ")
            if let producer = producers[key], count == tokens.count || WineText.significantTokens(key).count >= 2 {
                return producer
            }
        }
        return nil
    }

    // MARK: Sites and companies

    /// "www.anselmomendes.pt", "geral@anselmo-mendes.com" → "anselmomendes".
    static func addresses(_ lines: [LabelLine]) -> [String] {
        let address = /([a-z0-9][a-z0-9\-]{3,})\.(?:com|pt|es|fr|it|de|wine|wines|vin|net|org|eu|br|ar|cl)\b/
        return lines.flatMap { line in
            line.text.lowercased().matches(of: address).map { $0.output.1.replacingOccurrences(of: "-", with: "") }
        }
    }

    private func siteProducer(_ address: String) -> String? {
        if let found = sites[address] { return found }
        for word in ["vinhos", "wines", "wine", "vinos", "vini", "vins"] {
            if address.hasSuffix(word), let found = sites[String(address.dropLast(word.count))] { return found }
            if address.hasPrefix(word), let found = sites[String(address.dropFirst(word.count))] { return found }
        }
        return nil
    }

    private static func companyMark(in text: String) -> Range<String.Index>? {
        let mark = /[,\s]+(?:[-–]\s*)?(?:Unipessoal|L\.?da\b|L\.?DA\b|Ltda\b|LTDA\b|S\.\s?A\.?|SA\b|S\.\s?L\.?|SL\b|S\.?r\.?l\b|S\.?R\.?L\b|S\.?p\.?A\b|GmbH\b|SARL\b|SAS\b)/
        return text.firstMatch(of: mark)?.range
    }

    /// The company a line of the back names, without its legal form.
    static func company(in lines: [LabelLine]) -> String? {
        for line in lines {
            guard let mark = companyMark(in: line.text) else { continue }
            let name = line.text[..<mark.lowerBound].split(whereSeparator: { ":;|".contains($0) }).last
                .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            let tokens = WineText.tokens(name)
            guard (1...6).contains(tokens.count), name.filter(\.isLetter).count >= 4,
                  !tokens.contains(where: { Int($0) != nil }) else { continue }
            return name
        }
        return nil
    }

    static func withoutCompany(_ name: String) -> String {
        guard let mark = companyMark(in: name), mark.lowerBound > name.startIndex else { return name }
        return String(name[..<mark.lowerBound])
    }

    // MARK: Points

    /// The front's text that looks most like the producer, when it stands out from the one left as the name.
    private func guess(_ blocks: [Block], titleBlock: String?, back: [LabelLine]) -> String? {
        let backText = WineText.folded(back.map(\.text).joined(separator: " "))
        let biggest = blocks.map(\.height).max() ?? 0
        let first = blocks.flatMap(\.lines).min() ?? 0, last = blocks.flatMap(\.lines).max() ?? 0
        let title = Set(WineText.tokens(titleBlock ?? ""))
        func points(_ block: Block) -> Double {
            let folded = WineText.folded(block.text)
            var points = style.score(block.text)
            // Apart from a much bigger name, at the top or the foot of the label: a small hint.
            if block.height <= biggest * 0.6, block.lines.contains(first) || block.lines.contains(last) { points += 0.5 }
            if producers[folded.trimmingCharacters(in: .whitespaces)] != nil { points += 3 }
            if backText.contains(folded) { points += 1 }
            return points
        }
        var best: (block: Block, points: Double)?
        // A text with a grape, a color or a quality term is a wine's, not a producer's.
        for block in blocks where WineText.tokens(block.text).allSatisfy({
            !grapes.contains($0) && !ProducerStyle.shared.contains($0)
        }) {
            // What would be left as the name: the biggest type that shares no line with it.
            guard let name = blocks.filter({ $0.lines.isDisjoint(with: block.lines) })
                .max(by: { ($0.height, $0.lines.count) < ($1.height, $1.lines.count) }) else { continue }
            let points = points(block)
            let isSplit = title.count > WineText.tokens(block.text).count
                && title.isSuperset(of: WineText.tokens(block.text))
            guard points >= Self.guessMargin,
                  points - style.score(name.text) >= (isSplit ? Self.splitMargin : Self.guessMargin) else { continue }
            if best.map({ points > $0.points }) ?? true { best = (block, points) }
        }
        return best?.block.text
    }

    // MARK: Blocks

    /// A line of the front, or a few stacked in type of the same size, that could be a producer.
    struct Block {
        var text: String
        var lines: Set<Int>
        var height: Double
        var isStacked: Bool { lines.count > 1 }
    }

    private func hasName(besides block: Block, in blocks: [Block]) -> Bool {
        blocks.contains { $0.lines.isDisjoint(with: block.lines) }
    }

    /// Every candidate: the lines that are not only a grape, a place, a quality term or a figure, each alone and
    /// with those stacked under it ("ANSELMO" / "MENDES"): type of about the same size, close, in the same column.
    static func blocks(_ front: [LabelLine], known: Set<String>) -> [Block] {
        let ordered = front.enumerated().sorted {
            ($0.element.top ?? 0, $0.offset) < ($1.element.top ?? 0, $1.offset)
        }.map(\.element)
        let isCandidate = ordered.map { line in
            let tokens = WineText.tokens(line.text)
            return line.text.filter(\.isLetter).count >= 3 && !line.text.contains("%") && tokens.count <= 6
                && CertificationKeywords.category(in: line.text) == nil
                && !tokens.allSatisfy { token in
                    Int(token) != nil || known.contains(token) || LabelKeywords.generic.contains(token)
                        || CatalogWineNames.generic.contains(token)
                        || LabelKeywords.types.contains { $0.words.contains(token) }
                }
        }
        var blocks: [Block] = []
        for start in ordered.indices where isCandidate[start] {
            var text = "", lines = Set<Int>(), height = 0.0
            for index in start..<min(start + 3, ordered.count) {
                guard isCandidate[index], index == start || isStacked(ordered[index - 1], ordered[index]) else { break }
                let line = ordered[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
                text += (text.isEmpty ? "" : " ") + line
                lines.insert(index)
                height = max(height, ordered[index].height)
                blocks.append(Block(text: text, lines: lines, height: height))
            }
        }
        return blocks
    }

    private static func isStacked(_ upper: LabelLine, _ lower: LabelLine) -> Bool {
        guard let upperTop = upper.top, let lowerTop = lower.top, let upperLeft = upper.left, let lowerLeft = lower.left,
              let upperWidth = upper.width, let lowerWidth = lower.width else { return false }
        let small = min(upper.height, lower.height), big = max(upper.height, lower.height)
        let center = abs((upperLeft + upperWidth / 2) - (lowerLeft + lowerWidth / 2))
        return big <= small * 1.5 && lowerTop - (upperTop + upper.height) <= small
            && (center <= max(upperWidth, lowerWidth) / 4 || abs(upperLeft - lowerLeft) <= small)
    }
}
