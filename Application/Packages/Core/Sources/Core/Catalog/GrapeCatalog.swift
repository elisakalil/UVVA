import Foundation

public struct GrapeProfile: Codable, Sendable {
    public let id: String
    public let name: String
    public let title: String
    public let aliases: [String]
    /// Nil until the editorial profile is published.
    public let paragraphs: [String]?
}

public struct GrapeCatalog: Decodable, Sendable {
    public let grapes: [GrapeProfile]
    private let names: [String: Int]
    private let normalizedNames: [String: Set<Int>]
    private let aliases: [String: Int]

    private enum CodingKeys: String, CodingKey { case grapes }

    public init(from decoder: any Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        let grapes = try data.decode([GrapeProfile].self, forKey: .grapes)
        var ids: Set<String> = []
        var names: [String: Int] = [:]
        var normalizedNames: [String: Set<Int>] = [:]
        var aliasCandidates: [String: Set<Int>] = [:]

        for (index, grape) in grapes.enumerated() {
            let name = Self.key(grape.name, ignoreAccents: false)
            guard !grape.id.isEmpty, ids.insert(grape.id).inserted, !name.isEmpty,
                  !Self.key(grape.title).isEmpty, names.updateValue(index, forKey: name) == nil,
                  grape.paragraphs.map({ !$0.isEmpty && $0.allSatisfy { !Self.key($0).isEmpty } }) ?? true else {
                throw DecodingError.dataCorruptedError(forKey: .grapes, in: data, debugDescription: "Invalid grape profile")
            }
            normalizedNames[Self.key(grape.name), default: []].insert(index)
            for alias in grape.aliases + [grape.title] {
                let key = Self.key(alias)
                if !key.isEmpty { aliasCandidates[key, default: []].insert(index) }
            }
        }
        guard !grapes.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .grapes, in: data, debugDescription: "Empty grape catalog")
        }
        self.grapes = grapes
        self.names = names
        self.normalizedNames = normalizedNames
        self.aliases = aliasCandidates.compactMapValues { $0.count == 1 ? $0.first : nil }
    }

    public func profile(named name: String) -> GrapeProfile? {
        if let index = names[Self.key(name, ignoreAccents: false)] { return grapes[index] }
        let key = Self.key(name)
        if let candidates = normalizedNames[key] {
            return candidates.count == 1 ? candidates.first.map { grapes[$0] } : nil
        }
        return aliases[key].map { grapes[$0] }
    }

    private static func key(_ value: String, ignoreAccents: Bool = true) -> String {
        var options: String.CompareOptions = [.caseInsensitive, .widthInsensitive]
        if ignoreAccents { options.insert(.diacriticInsensitive) }
        return value.folding(options: options, locale: Locale(identifier: "en_US_POSIX"))
            .precomposedStringWithCanonicalMapping
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
