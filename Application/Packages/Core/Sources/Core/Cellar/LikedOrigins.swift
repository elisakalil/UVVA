import Foundation

/// The grapes and regions of the wines the user rated Yes or Maybe, as friends see them on their Map (FRI-R11d): the
/// ones on the most of those wines first, then the most recent. Names are compared folded ("Touriga-Nacional" is
/// "Touriga Nacional") and shown as written on the latest wine.
public struct LikedOrigins: Equatable, Sendable {
    /// The maximum of each shown on a friend’s map.
    public static let limit = 6

    public var grapes: [String]
    public var regions: [String]

    public init(grapes: [String] = [], regions: [String] = []) {
        self.grapes = grapes
        self.regions = regions
    }

    /// `entries` newest first, as the Cellar gives them. Only a wine tasted and rated Yes or Maybe counts (2026-12-05:
    /// Maybe counts too). The personal map can show all ranked grapes.
    public init(entries: [CellarEntry], includeAllGrapes: Bool = false) {
        let liked = entries.filter { $0.status == .tasted && ($0.verdict == .yes || $0.verdict == .maybe) }
        let rankedGrapes = Self.ranked(liked.map(\.grapes))
        grapes = includeAllGrapes ? rankedGrapes : Array(rankedGrapes.prefix(Self.limit))
        regions = Array(Self.ranked(liked.map { $0.region.map { [$0] } ?? [] }).prefix(Self.limit))
    }

    public var isEmpty: Bool { grapes.isEmpty && regions.isEmpty }

    /// Each name once, by how many wines have it; on a tie, the one met first (the newest wine) first.
    private static func ranked(_ names: [[String]]) -> [String] {
        var counts: [String: (name: String, count: Int, first: Int)] = [:]
        var order = 0
        for wine in names {
            var seen: Set<String> = []
            for name in wine {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let key = WineText.tokens(trimmed).joined(separator: " ")
                guard !key.isEmpty, seen.insert(key).inserted else { continue }
                if let known = counts[key] {
                    counts[key]?.count = known.count + 1
                } else {
                    counts[key] = (trimmed, 1, order)
                    order += 1
                }
            }
        }
        return counts.values
            .sorted { $0.count == $1.count ? $0.first < $1.first : $0.count > $1.count }
            .map(\.name)
    }
}
