import Core
import Foundation

/// What each appellation means to someone who knows nothing of wine (CELLAR-R30): why the place makes good grapes and
/// earned its seal, which grapes it grows and, when the place has its own, how the wine must be made. Read from the
/// `Appellations-<country>.json` files, written once per appellation of the catalog, in every language the app speaks.
public struct AppellationGuide: Sendable {
    public struct Entry: Equatable, Sendable, Decodable {
        /// "The Douro is a valley in the north of Portugal…", ending on why it earned its seal.
        public var region: String?
        /// "Every grape must be picked in the Douro. …"
        public var grapes: String?
        /// The rules this place adds to its category's: Barolo's three years. Nil: the category's say it all.
        public var method: String?
        /// How a regional wine's title names the place: "da Toscana", "do Tejo", "from Tuscany".
        public var from: String?

        public init(region: String? = nil, grapes: String? = nil, method: String? = nil, from: String? = nil) {
            self.region = region
            self.grapes = grapes
            self.method = method
            self.from = from
        }
    }

    private struct Record: Decodable {
        var aliases: [String]?
        var texts: [String: Entry]

        private enum CodingKeys: String, CodingKey { case aliases }

        init(from decoder: Decoder) throws {
            let keyed = try decoder.container(keyedBy: CodingKeys.self)
            aliases = try keyed.decodeIfPresent([String].self, forKey: .aliases)
            let any = try decoder.container(keyedBy: AnyKey.self)
            texts = try Dictionary(uniqueKeysWithValues: any.allKeys.filter { $0.stringValue != "aliases" }
                .map { ($0.stringValue, try any.decode(Entry.self, forKey: $0)) })
        }
    }

    private struct AnyKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    private let entries: [String: Entry]

    /// The texts in `language` ("pt-BR", "en"), English where a record has none in it.
    public init(records: [String: [String: Entry]], aliases: [String: [String]] = [:], language: String) {
        var entries: [String: Entry] = [:]
        for (name, texts) in records {
            guard let entry = texts[language] ?? texts["en"] else { continue }
            for key in [name] + (aliases[name] ?? []) {
                entries[Self.key(key)] = entry
            }
        }
        self.entries = entries
    }

    /// The bundle's guide, in the language the app is shown in.
    public static let shared = bundled(
        language: Bundle.module.preferredLocalizations.first.map { $0.hasPrefix("pt") ? "pt-BR" : "en" } ?? "en")

    /// The texts of every `Appellations-*.json` in the bundle, in `language`.
    static func bundled(language: String) -> AppellationGuide {
        AppellationGuide(records: bundledRecords.records, aliases: bundledRecords.aliases, language: language)
    }

    /// Every record of the bundle's files: its texts by language, and the other names it goes by.
    static let bundledRecords: (records: [String: [String: Entry]], aliases: [String: [String]]) = {
        var records: [String: [String: Entry]] = [:]
        var aliases: [String: [String]] = [:]
        let files = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        for url in files where url.lastPathComponent.hasPrefix("Appellations-") {
            guard let data = try? Data(contentsOf: url),
                  let file = try? JSONDecoder().decode([String: Record].self, from: data) else { continue }
            for (name, record) in file {
                records[name] = record.texts
                aliases[name] = record.aliases
            }
        }
        return (records, aliases)
    }()

    /// The entry of "Douro", "Douro Superior" or "Rías Baixas": the appellation's name without its category, matched
    /// whatever its accents or case.
    public func entry(for appellation: String?) -> Entry? {
        guard let appellation else { return nil }
        return entries[Self.key(appellation)]
    }

    private static func key(_ name: String) -> String {
        WineText.tokens(name).joined(separator: " ")
    }
}
