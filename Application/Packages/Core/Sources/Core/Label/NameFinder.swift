import Foundation

/// CELLAR-R17d: where the wine's name comes from.
public enum NameProof: String, Equatable, Sendable {
    /// The label's own text, after everything that is something else is set aside.
    case own
    /// The same, with another text as likely: the person is asked.
    case doubtful
    /// The label has no name of its own: its grape, its place or its producer names the wine.
    case grape, place, producer

    public var isGuess: Bool { self == .doubtful }
    /// Named by what other wines have too.
    public var isStandIn: Bool { [.grape, .place, .producer].contains(self) }
}

struct NameFinding: Equatable {
    var name: String
    var proof: NameProof
}

/// CELLAR-R17d: the wine's name, told from the label alone, as labels are laid out: whatever is not the producer, the
/// grape, the place, the quality term, the color, a figure or a legal line can be the name, and the biggest type is
/// most often it. The catalog has no say: a name is each wine's own, and may be new.
struct NameFinder {
    /// What the other fields took from the label.
    var producer: String?
    var grapes: [String] = []
    /// The appellation, the region and the country.
    var places: [String] = []
    var designation: String?
    /// How much a text looks like a producer (`ProducerStyle`), asked only while the producer is not known: its name in
    /// big type is then easily taken for the wine's.
    var likeness: (@Sendable (String) -> Double)?

    /// The most lines a name runs over.
    static let mostLines = 4
    /// How big a line must be, against the biggest of the name, to be part of it: one with words of its own, and one
    /// that only says a grape, a place or a quality term, which has its own field.
    static let ownShare = 0.5
    static let otherShare = 0.6
    /// Two texts this close in points: either could be the name.
    static let doubtMargin = 0.5
    /// The same while the producer is not known: the other text may be the name, and this one the producer.
    static let unknownProducerMargin = 2.0
    /// A text alone on the front, this much like a producer, is one.
    static let sureLikeness = 2.5

    /// Lines about the bottle or the house, not its name.
    private static let notNames: [String] = [
        "limited edition", "edicao limitada", "edicion limitada", "edition limitee", "since", "desde", "depuis", "dal",
        "established", "est", "fundada em", "fundado em", "family owned", "mis en bouteille", "product of",
        "produce of", "produto de", "product de", "producto de", "prodotto in", "wine of", "vinho de portugal",
        "engarrafado", "embotellado", "imbottigliato", "bottled", "produzido", "produced", "elaborado", "unfiltered",
        "nao filtrado", "www", "handcrafted", "numbered", "garrafa n", "bottle n", "contem", "contains", "alc"
    ]

    /// A line's words by what they are.
    private enum Role { case own, other, link, producer, passed, none }

    func find(front: [LabelLine], back: [LabelLine], raw: [LabelLine]? = nil) -> NameFinding? {
        let lines = Self.topDown(front)
        let roles = lines.map(role)
        var candidates: [(block: Block, points: Double)] = []
        let biggest = lines.indices.filter { roles[$0] == .own }.map { lines[$0].height }.max() ?? 0
        let backText = WineText.folded(back.map(\.text).joined(separator: " "))
        for index in lines.indices where roles[index] == .own {
            let block = grow(from: index, lines, roles)
            guard !candidates.contains(where: { $0.block.lines == block.lines }) else { continue }
            candidates.append((block, points(block, lines, biggest: biggest, back: backText)))
        }
        candidates.sort { ($0.points, $1.block.anchor) > ($1.points, $0.block.anchor) }
        if let best = candidates.first {
            let rival = candidates.dropFirst().first { $0.block.lines.isDisjoint(with: best.block.lines) }
            let margin = producer == nil && likeness != nil ? Self.unknownProducerMargin : Self.doubtMargin
            let isDoubtful = rival.map { best.points - $0.points < margin }
                ?? (producer == nil && (likeness?(best.block.text) ?? 0) > 0)
            return NameFinding(name: best.block.text, proof: isDoubtful ? .doubtful : .own)
        }
        return standIn(lines, raw: raw ?? front)
    }

    /// The front's only text of its own, when it looks so much like a producer that it is one: the wine is then named
    /// by its grape or place.
    func loneProducer(front: [LabelLine]) -> String? {
        guard producer == nil, let likeness else { return nil }
        let lines = Self.topDown(front)
        let roles = lines.map(role)
        guard let first = lines.indices.first(where: { roles[$0] == .own }) else { return nil }
        let block = grow(from: first, lines, roles)
        let isAlone = lines.indices.allSatisfy { roles[$0] != .own || block.lines.contains($0) }
        let hasStandIn = roles.contains(.other) && !(grapes.isEmpty && places.isEmpty)
        return isAlone && hasStandIn && likeness(block.text) >= Self.sureLikeness ? block.text : nil
    }

    // MARK: What each line is

    private func role(_ line: LabelLine) -> Role {
        let text = line.text
        if CertificationKeywords.category(in: text) != nil { return .passed }
        let tokens = WineText.tokens(text)
        // "LE" over "MARQUIS": an article alone on its line.
        if !tokens.isEmpty, text.filter(\.isLetter).count < 4,
           tokens.allSatisfy({ LabelKeywords.sentenceStarts.contains($0) || Self.links.contains($0) }) { return .link }
        guard text.filter(\.isLetter).count >= 3, !text.contains("%"), !text.contains("@") else { return .none }
        if !tokens.isEmpty, tokens.allSatisfy(Self.isLegal) { return .passed }
        let folded = WineText.folded(text)
        if Self.notNames.contains(where: { folded.contains(" \($0) ") }) { return .none }
        // A figure with words is a founding date, a volume, a lot; "Quinta 1808" would be a name.
        if tokens.contains(where: { Int($0) != nil && $0.count != 4 && $0.count > 2 }) { return .none }
        let made = WineText.significantTokens(producer ?? "")
        let significant = WineText.significantTokens(text)
        if !made.isEmpty, !significant.isEmpty, significant.isSubset(of: made) { return .producer }
        let taken = Set((grapes + places + [designation].compactMap { $0 }).flatMap(WineText.tokens))
        let own = tokens.filter { token in
            Int(token) == nil && token.count > 1 && !taken.contains(token) && !WineNameWords.shared.contains(token)
                && !LabelKeywords.fortifiedPlaces.contains(token)
        }
        return own.isEmpty ? .other : .own
    }

    private static let links: Set<String> = ["de", "do", "da", "dos", "das", "du", "des", "del", "di", "d", "of", "et", "y"]

    /// The words of the law ("Denominação de Origem Controlada"), passed over inside a name.
    private static func isLegal(_ token: String) -> Bool {
        LabelKeywords.generic.contains(token) && WineNameWords.qualities[token] == nil
            && !WineNameWords.colors.contains(token)
    }

    // MARK: Blocks

    private struct Block {
        var anchor: Int
        var lines: Set<Int>
        var text: String
    }

    /// The label's lines from top to bottom; without positions, in the order given.
    private static func topDown(_ lines: [LabelLine]) -> [LabelLine] {
        lines.enumerated().sorted { lhs, rhs in
            switch (lhs.element.top, rhs.element.top) {
            case let (left?, right?) where left != right: left < right
            default: lhs.offset < rhs.offset
            }
        }.map(\.element)
    }

    /// The name over several lines ("CONDE DE" / "ARRAIOLOS" / "Superior"): those right above and below the anchor, in
    /// its column, in type about as big. The producer's line, a figure or a much smaller line ends it.
    private func grow(from anchor: Int, _ lines: [LabelLine], _ roles: [Role]) -> Block {
        let head = lines[anchor]
        var taken: Set<Int> = [anchor]
        var top = head.top, bottom = head.top.map { $0 + head.height }
        var left = head.left, right = head.left.flatMap { left in head.width.map { left + $0 } }

        func joins(_ index: Int) -> Bool {
            let line = lines[index]
            let share = roles[index] == .own ? Self.ownShare : Self.otherShare
            guard line.height >= head.height * share, head.height >= line.height * Self.ownShare else { return false }
            if let lineTop = line.top, let top, let bottom {
                let gap = lineTop >= bottom ? lineTop - bottom : top - (lineTop + line.height)
                if gap > min(head.height, line.height * 1.5) * 1.5 { return false }
            }
            if let lineLeft = line.left, let width = line.width, let left, let right,
               lineLeft > right || lineLeft + width < left { return false }
            return true
        }

        for step in [-1, 1] {
            var index = anchor + step
            while lines.indices.contains(index), taken.count < Self.mostLines {
                if roles[index] == .passed {
                    index += step
                    continue
                }
                guard [.own, .other, .link].contains(roles[index]), joins(index) else { break }
                let line = lines[index]
                taken.insert(index)
                if let lineTop = line.top {
                    top = min(top ?? lineTop, lineTop)
                    bottom = max(bottom ?? lineTop, lineTop + line.height)
                }
                if let lineLeft = line.left, let width = line.width {
                    left = min(left ?? lineLeft, lineLeft)
                    right = max(right ?? lineLeft, lineLeft + width)
                }
                index += step
            }
        }
        let text = taken.sorted().map { lines[$0].text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: " ")
        return Block(anchor: anchor, lines: taken, text: text)
    }

    /// The size counts most; then being in the middle, short, steady, and said again on the back. A sentence is no name.
    private func points(_ block: Block, _ lines: [LabelLine], biggest: Double, back: String) -> Double {
        let members = block.lines.map { lines[$0] }
        var points = 3 * (members.map(\.height).max() ?? 0) / max(biggest, .leastNonzeroMagnitude)
        let all = lines.compactMap { line in line.left.flatMap { left in line.width.map { (left, left + $0) } } }
        if let left = members.compactMap(\.left).min(), let start = all.map(\.0).min(), let end = all.map(\.1).max(),
           let right = members.compactMap({ line in line.left.flatMap { left in line.width.map { left + $0 } } }).max(),
           end > start {
            points += 0.5 * (1 - min(1, abs((left + right) - (start + end)) / (end - start)))
        }
        let words = WineText.significantTokens(block.text).subtracting(WineNameWords.shared)
        if words.count <= 3 { points += 0.5 }
        if producer == nil, let likeness { points -= 0.5 * min(2, max(-2, likeness(block.text))) }
        let tokens = WineText.tokens(block.text)
        let isSentence = tokens.count >= 5
            && (tokens.filter(LabelKeywords.sentenceStarts.contains).count >= 2 || block.text.hasSuffix("."))
        if tokens.count >= 7 || isSentence { points -= 1.5 }
        if members.allSatisfy({ ($0.reads ?? 1) >= 2 }) { points += 0.3 }
        if !words.isEmpty, words.allSatisfy({ back.contains(" \($0) ") }) { points += 0.5 }
        return points
    }

    // MARK: No name of its own

    /// "Alvarinho Reserva", "Douro Reserva", or the producer's: about one wine in three has no name of its own. Not
    /// while a bigger text of the front is still misread: that may be the name.
    private func standIn(_ lines: [LabelLine], raw: [LabelLine]) -> NameFinding? {
        let read = Set(lines.map { WineText.folded($0.text) })
        // "CRASTO" in big type and "Quinta do Crasto" under it: the house's name is the wine's.
        if let producer {
            let made = WineText.tokens(producer)
            let whole = lines.filter { WineText.tokens($0.text) == made }.map(\.height).max()
            if let whole, let short = lines.filter({ role($0) == .producer && WineText.tokens($0.text) != made
                                                        && $0.height > whole }).max(by: { $0.height < $1.height }) {
                return NameFinding(name: short.text.trimmingCharacters(in: .whitespacesAndNewlines), proof: .own)
            }
        }
        let shown = lines.filter { role($0) == .other || role($0) == .producer || role($0) == .passed }
        let biggest = shown.map(\.height).max() ?? 0
        let isMisread = raw.contains {
            $0.side == .front && $0.height > biggest && $0.text.filter(\.isLetter).count >= 3
                && !read.contains(WineText.folded($0.text))
        }
        guard !shown.isEmpty, !isMisread else { return nil }
        let text = WineText.folded(lines.map(\.text).joined(separator: " "))
        let term = designation.flatMap { text.contains(WineText.folded($0)) ? $0 : nil }
        func named(_ name: String) -> String {
            guard let term, !WineText.folded(name).contains(WineText.folded(term)) else { return name }
            return "\(name) \(term)"
        }
        let varieties = grapes.filter { text.contains(WineText.folded($0)) }
        if (1...3).contains(varieties.count) {
            return NameFinding(name: named(varieties.joined(separator: "-")), proof: .grape)
        }
        if let place = places.first(where: { text.contains(WineText.folded($0)) }) {
            return NameFinding(name: named(place), proof: .place)
        }
        if let producer, text.contains(WineText.folded(producer)) {
            return NameFinding(name: named(producer), proof: .producer)
        }
        return nil
    }
}
