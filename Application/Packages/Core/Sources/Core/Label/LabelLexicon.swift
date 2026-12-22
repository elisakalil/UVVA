import Foundation

/// CELLAR-R17: the words a label may say, so that only real words reach the note: the catalog's (wine names,
/// producers, grapes, places, aromas, the label's own keywords) and a dictionary of the label languages, given by the
/// app. A word the camera misread ("ARRAIOLQS") is put right to the nearest catalog word; a line mostly of words that
/// are neither ("¥ ilt rrn") is noise.
public struct LabelLexicon: Sendable {
    /// Folded words of the catalog, three letters or more.
    public let words: Set<String>
    /// The catalog's words by their first letter, for the nearest one to a misread word.
    private let byInitial: [Character: [String]]
    /// The catalog's proper names (grapes, places, producers, wine names) as printed, to ask the text recognizer for
    /// (`customWords`): it then reads "Arraiolos", not "Arrai olos".
    public let customWords: [String]
    /// A word of one of the label languages, lowercased; the app's spell checker.
    private var dictionary: @Sendable (String) -> Bool
    /// The dictionary's word with the same letters and the accents the camera missed: "pássaros" for "passaros".
    private var accented: @Sendable (String) -> String?
    /// The words that are the same on every label: grapes, places, quality and legal terms.
    private let fixed: Set<String>

    /// The share of a line's words that must be real for the line to stay.
    public static let realShare = 0.6
    /// The reads from which a line of words found nowhere stays as read: the same text twice. A wine's fanciful
    /// name ("Xisto Ilimitado") is often in no dictionary.
    public static let steadyReads = 2
    /// A front line this big against the front's biggest is a title: the name or the producer, kept even when its
    /// words are found nowhere, though its misread words are still put right.
    public static let titleShare = 0.6
    /// Characters no wine label prints, which the recognizer makes of a pattern or a drawing.
    static let noiseCharacters: Set<Character> = ["¥", "£", "¢", "§", "¤", "©", "¶", "µ", "þ", "ð", "¬", "±"]
    /// The most custom words given to the recognizer: more slow it down.
    static let customWordLimit = 3000

    public init(words: Set<String>, customWords: [String] = [], fixed: Set<String> = [],
                dictionary: @escaping @Sendable (String) -> Bool = { _ in false },
                accented: @escaping @Sendable (String) -> String? = { _ in nil }) {
        self.words = words
        self.customWords = Array(customWords.prefix(Self.customWordLimit))
        self.dictionary = dictionary
        self.accented = accented
        self.fixed = fixed
        byInitial = Dictionary(grouping: words.filter { $0.count >= 4 }, by: { $0.first! })
    }

    /// The lexicon of a catalog: its wines and the names the parser looks for.
    public init(wines: [Wine], vocabulary: LabelVocabulary,
                dictionary: @escaping @Sendable (String) -> Bool = { _ in false },
                accented: @escaping @Sendable (String) -> String? = { _ in nil }) {
        var words = Set<String>()
        func add(_ text: String) {
            for token in WineText.tokens(text) where token.count >= 3 && Int(token) == nil { words.insert(token) }
        }
        for wine in wines {
            add(wine.name)
            add(wine.producer)
            add(wine.origin)
            wine.grapes.forEach(add)
        }
        let names = Array(vocabulary.grapeTypes.keys) + Array(vocabulary.appellationRegions.keys)
            + Array(vocabulary.regionCountries.keys) + Array(vocabulary.countries)
        names.forEach(add)
        vocabulary.grapes.values.forEach(add)
        vocabulary.aromas.values.forEach(add)
        vocabulary.producers.values.forEach(add)
        for keywords in [LabelKeywords.generic, LabelKeywords.producerMarks, CertificationKeywords.allWords] {
            keywords.forEach(add)
        }
        // The proper names the recognizer is told of: places and grapes first, then producers.
        var custom: [String] = []
        var seen = Set<String>()
        for name in names + Array(vocabulary.producers.values) {
            for word in name.split(separator: " ").map(String.init) where word.count >= 4 {
                if seen.insert(word.lowercased()).inserted { custom.append(word) }
            }
        }
        let fixed = Set((names + Array(vocabulary.grapes.values) + Array(LabelKeywords.generic)
            + Array(CertificationKeywords.allWords)).flatMap(WineText.tokens))
        self.init(words: words, customWords: custom, fixed: fixed,
                  dictionary: dictionary, accented: accented)
    }

    /// The same lexicon with another dictionary: one that does not wait, for the camera.
    public func with(dictionary: @escaping @Sendable (String) -> Bool) -> LabelLexicon {
        var lexicon = self
        lexicon.dictionary = dictionary
        return lexicon
    }

    // MARK: Words

    /// A real word: a number, a catalog word, or one of the dictionary's. Words under three letters ("de", "e")
    /// say too little to tell, and count as real.
    public func isReal(_ word: String) -> Bool {
        let folded = WineText.tokens(word).joined()
        if folded.isEmpty { return true }
        if folded.allSatisfy(\.isNumber) || folded.count < 3 { return true }
        if folded.contains(where: \.isNumber) {
            // "13,5%", "750ml", "2021": figures with their unit.
            return folded.filter(\.isLetter).count <= 3
        }
        if words.contains(folded) { return true }
        return dictionary(word.lowercased())
    }

    /// The catalog word a misread one is closest to: one letter off for words up to six letters, two for longer
    /// ones, with the same first letter. Nil when none is, or two are as close.
    public func nearest(_ word: String) -> String? {
        let folded = WineText.tokens(word).joined()
        guard folded.count >= 4, let initial = folded.first, let candidates = byInitial[initial] else { return nil }
        let limit = folded.count <= 6 ? 1 : 2
        let bytes = Array(folded.utf8)
        var best: (word: String, distance: Int)?
        var tied = false
        for candidate in candidates where abs(candidate.count - folded.count) <= limit {
            let distance = LabelScan.distance(bytes, Array(candidate.utf8), limit: limit)
            guard distance <= limit else { continue }
            if let current = best {
                if distance < current.distance {
                    best = (candidate, distance)
                    tied = false
                } else if distance == current.distance, candidate != current.word {
                    tied = true
                }
            } else {
                best = (candidate, distance)
            }
        }
        guard let best, !tied else { return nil }
        return best.word
    }

    /// Of the words a front is put right to: a grape, a place, a quality term. Every other word of it may be a name or a
    /// house nobody has heard of, and stays as the label writes it (CELLAR-R17d).
    private func nearestFixed(_ word: String) -> String? {
        nearest(word).flatMap { fixed.contains($0) ? $0 : nil }
    }

    private static let sureConfidence = 0.9

    /// Letters only, with a vowel, and in one case ("REDOMA", "Redoma"): it may well be a word, known or not.
    static func isWordlike(_ text: String) -> Bool {
        let words = text.split(separator: " ")
        return !words.isEmpty && words.allSatisfy { word in
            let rest = word.dropFirst()
            return word.allSatisfy { $0.isLetter || "-'’".contains($0) }
                && (word.count < 3 || WineText.tokens(String(word)).joined().contains { "aeiouy".contains($0) })
                && (rest.allSatisfy { !$0.isUppercase } || word.allSatisfy { !$0.isLowercase })
        }
    }

    // MARK: Lines

    /// What became of a line: kept as read, put right, or dropped, and why.
    public struct Change: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            /// A word put right: the word read, and the catalog's.
            case corrected(from: String, to: String)
            /// The line was dropped: too few real words, or a character no label prints.
            case dropped(String)
        }

        public var kind: Kind

        /// "ARRAIOLQS → Arraiolos", "✕ ¥ ilt rrn": for the reading tables.
        public var text: String {
            switch kind {
            case let .corrected(from, to): "\(from) → \(to)"
            case let .dropped(line): "✕ \(line)"
            }
        }
    }

    /// The lines with only real words: each misread word put right to the catalog's nearest, of the recognizer's
    /// candidates the one with the most real words, and the lines that are mostly noise dropped. A steady line
    /// (`steadyReads`) stays as read, even of words found nowhere: a fanciful name; a front title stays, given back
    /// its accents and nothing else.
    public func filter(_ lines: [LabelLine]) -> (lines: [LabelLine], changes: [Change]) {
        var kept: [LabelLine] = []
        var changes: [Change] = []
        let biggest = lines.filter { $0.side == .front }.map(\.height).max() ?? 0
        for line in lines {
            let isSteady = (line.reads ?? 1) >= Self.steadyReads
            let isTitle = line.side == .front && biggest > 0 && line.height >= biggest * Self.titleShare
            let chosen = bestCandidate(of: line)
            if chosen.contains(where: Self.noiseCharacters.contains) {
                changes.append(Change(kind: .dropped(chosen)))
                continue
            }
            var corrected: [String] = []
            var real = 0, counted = 0
            var lineChanges: [Change] = []
            for word in chosen.split(separator: " ", omittingEmptySubsequences: true).map(String.init) {
                let core = word.trimmingCharacters(in: .punctuationCharacters.union(.symbols))
                guard core.filter(\.isLetter).count >= 3 else {
                    corrected.append(word)
                    continue
                }
                counted += 1
                if isReal(core) {
                    real += 1
                    corrected.append(word)
                } else if isTitle, let written = accented(core.lowercased()) {
                    real += 1
                    let printed = Self.styled(written, like: core)
                    lineChanges.append(Change(kind: .corrected(from: core, to: printed)))
                    corrected.append(word.replacingOccurrences(of: core, with: printed))
                } else if !isSteady, !isTitle, let fix = line.side == .front ? nearestFixed(core) : nearest(core) {
                    real += 1
                    let printed = Self.styled(fix, like: core)
                    lineChanges.append(Change(kind: .corrected(from: core, to: printed)))
                    corrected.append(word.replacingOccurrences(of: core, with: printed))
                } else {
                    corrected.append(word)
                }
            }
            let share = counted == 0 ? 1 : Double(real) / Double(counted)
            // A name or a house nobody has heard of, printed small: the front keeps what was read surely.
            let isUnheardOf = line.side == .front && line.confidence >= Self.sureConfidence && Self.isWordlike(chosen)
            if share < Self.realShare, !isSteady, !isTitle, !isUnheardOf {
                changes.append(Change(kind: .dropped(chosen)))
                continue
            }
            changes += lineChanges
            var result = line
            result.text = corrected.joined(separator: " ")
            result.alternatives = nil
            kept.append(result)
        }
        return (kept, changes)
    }

    /// Of the text the recognizer gave and its other candidates, the one with the most real words; the first on a
    /// tie.
    private func bestCandidate(of line: LabelLine) -> String {
        let candidates = [line.text] + (line.alternatives ?? [])
        guard candidates.count > 1 else { return line.text }
        return candidates.max { realWords(in: $0) < realWords(in: $1) } ?? line.text
    }

    private func realWords(in text: String) -> Int {
        text.split(separator: " ").filter { word in
            let core = word.trimmingCharacters(in: .punctuationCharacters.union(.symbols))
            return core.filter(\.isLetter).count >= 3 && isReal(core)
        }.count
    }

    /// The catalog's folded word written as the label wrote the misread one: "ARRAIOLOS", "Arraiolos", "arraiolos".
    static func styled(_ word: String, like original: String) -> String {
        let letters = original.filter(\.isLetter)
        if !letters.isEmpty, letters.allSatisfy(\.isUppercase) { return word.uppercased() }
        if letters.first?.isUppercase == true { return word.prefix(1).uppercased() + word.dropFirst() }
        return word
    }
}

/// The lexicon of the catalog in use, for the camera's reads, which happen far from the catalog: set once the
/// catalog is ready.
public final class LabelLexiconStore: @unchecked Sendable {
    public static let shared = LabelLexiconStore()
    private let lock = NSLock()
    private var lexicon: LabelLexicon?

    public var current: LabelLexicon? {
        get { lock.withLock { lexicon } }
        set { lock.withLock { lexicon = newValue } }
    }
}
