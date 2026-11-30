import Core
import Foundation
import Match

/// Why the user will like a wine on the suggestions (WINELIST-R07), told plainly and always on the bright side, in up
/// to three short sentences: what it is that matches their taste ("fruity, fresh and light"), with what UVVA knows of
/// it said inside ("as an Alvarinho usually is"); what that feels like in the glass; and the dish, when it goes well
/// with it. The suggestions after the first say first what sets them apart: the same style for less, or something
/// different that still suits. Nothing is said against a wine.
struct WineListReason {
    let resources: WineListResourcesUIModel
    /// The palates at the table crossed into one; nil without any.
    let table: PalateMap?
    /// More than one palate at the table.
    let isTable: Bool
    /// The dishes chosen, "fish, cheese"; empty with none.
    let dishes: String
    let format: WineListPriceFormat

    /// How far, in positions on the ruler (0...9), the wine may be from the table on an axis and still match it.
    static let close = 2.0
    /// The dishes' score from which a wine goes well with them.
    static let goodDish = 65
    /// How many traits are named at most.
    static let traitsNamed = 3

    func text(for pick: WineListPick, role: WineListPresentationBuilder.Role, best: WineListPick?) -> String {
        let listed = pick.wine
        let place: String? = switch role {
        case .cheaper: cheaper(pick, than: best)
        case .different: different(pick, from: best)
        default: nil
        }
        guard listed.basis.isSuggestable else {
            return [place, resources.guessText(resources.typeText(listed.wine.type).lowercased())]
                .compactMap { $0 }.joined(separator: " ")
        }
        let shared = table.map { Self.shared(listed.wine.profile, with: $0) } ?? []
        let traits = shared.isEmpty ? Self.own(listed.wine.profile) : shared
        let words = traits.compactMap { resources.traitText($0.axis, high: $0.high) }.prefix(Self.traitsNamed)
        let list = words.isEmpty ? nil : basisPhrase(Array(words).formatted(.list(type: .and)), of: listed)
        let feel = traits.first.map { resources.feelText($0.axis, high: $0.high) } ?? nil
        // What it is: "…, the way you like it" only for a wine UVVA knows that shares it with the table.
        let its = list.map { shared.isEmpty || listed.basis != .known ? resources.itsText($0)
            : resources.itsText($0, like: resources.likeText(table: isTable)) }
        let opening: [String?] = switch role {
        case .best where shared.isEmpty: [resources.bestText(taste: taste), its]
        case .best: [list.map { resources.bestText(taste: taste, $0) }]
        case .cheaper: cheaperOpening(pick, than: best, list: shared.isEmpty ? nil : list)
            + (shared.isEmpty ? [its] : [])
        case .different, .also, .another, .rest: [place, its]
        }
        return (opening + [feel, dish(pick)]).compactMap { $0 }.prefix(3).joined(separator: " ")
    }

    private var taste: String { resources.tasteText(table: isTable) }

    // MARK: What it is

    /// The axes where the table leans one way and the wine goes with it, the most marked first: high ("fruity") or
    /// low ("dry").
    static func shared(_ wine: PalateMap, with table: PalateMap) -> [(axis: PalateAxis, high: Bool)] {
        PalateAxis.allCases.compactMap { axis -> (axis: PalateAxis, high: Bool, weight: Double)? in
            let (mine, its) = (position(table, axis), position(wine, axis))
            guard abs(mine - its) <= close else { return nil }
            if mine >= 5.5, its >= 5 { return (axis, true, mine - 4.5) }
            if mine <= 3.5, its <= 4 { return (axis, false, 4.5 - mine) }
            return nil
        }
        .sorted { $0.weight > $1.weight }
        .map { ($0.axis, $0.high) }
    }

    /// What the wine is most, on its own, for a wine that shares nothing marked with the table.
    static func own(_ wine: PalateMap) -> [(axis: PalateAxis, high: Bool)] {
        PalateAxis.allCases.compactMap { axis -> (axis: PalateAxis, high: Bool, weight: Double)? in
            let its = position(wine, axis)
            if its >= 6 { return (axis, true, its - 4.5) }
            if its <= 2.5 { return (axis, false, 4.5 - its) }
            return nil
        }
        .sorted { $0.weight > $1.weight }
        .map { ($0.axis, $0.high) }
    }

    private static func position(_ map: PalateMap, _ axis: PalateAxis) -> Double {
        WineRuler.position(of: map[axis], on: axis)
    }

    /// The traits, with what they rest on when the wine is not in the catalog: its grape, or its region.
    private func basisPhrase(_ traits: String, of listed: WineListWine) -> String {
        switch listed.basis {
        case .grape, .grapeAndPlace:
            listed.wine.grapes.first.map { resources.asGrapeText(traits, $0) } ?? traits
        case .place:
            (listed.wine.appellation ?? listed.wine.region).map { resources.asPlaceText(traits, $0) } ?? traits
        case .known, .typeOnly:
            traits
        }
    }

    // MARK: Its place against the first

    private func cheaperOpening(_ pick: WineListPick, than best: WineListPick?, list: String?) -> [String?] {
        guard let amount = saving(pick, than: best) else { return [] }
        return [list.map { resources.sameStyleText($0, for: amount) } ?? resources.sameStyleText(for: amount)]
    }

    private func cheaper(_ pick: WineListPick, than best: WineListPick?) -> String? {
        saving(pick, than: best).map { resources.sameStyleText(for: $0) }
    }

    private func saving(_ pick: WineListPick, than best: WineListPick?) -> String? {
        guard let price = pick.wine.entry.price, let top = best?.wine.entry.price, top > price else { return nil }
        return format.text(top - price)
    }

    private func different(_ pick: WineListPick, from best: WineListPick?) -> String? {
        guard let best else { return nil }
        let (wine, first) = (pick.wine.wine, best.wine.wine)
        if wine.type != first.type {
            return resources.insteadOfText(resources.typeText(wine.type).lowercased(),
                                           resources.typeText(first.type).lowercased())
        }
        return wine.grapes.first.map(resources.otherGrapeText)
    }

    // MARK: The dishes

    private func dish(_ pick: WineListPick) -> String? {
        guard !dishes.isEmpty, let score = pick.dishPercent, score >= Self.goodDish else { return nil }
        return resources.goesWithText(dishes)
    }
}
