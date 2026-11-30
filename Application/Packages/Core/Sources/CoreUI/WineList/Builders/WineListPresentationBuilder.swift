import Core
import Foundation
import Match

/// Turns the wine list's state into what its screens draw (WINELIST.md).
struct WineListPresentationBuilder {
    let state: WineListState
    let resources: WineListResourcesUIModel


    private var format: WineListPriceFormat { WineListPriceFormat(currency: state.currency) }

    func build(into model: inout WineListUIModel) {
        model.step = state.step
        buildCapture(into: &model)
        buildQuestions(into: &model)
        buildResults(into: &model)
    }

    // MARK: Camera (WINELIST-R03)

    private func buildCapture(into model: inout WineListUIModel) {
        model.isReading = state.isReading
        model.readingPhoto = state.readingPhoto
        model.pagesRead = state.pagesRead
        model.wineCount = state.wines.count
        model.pageMessage = state.pageMessage
        model.captureTitle = state.wines.isEmpty ? resources.captureTitleText
            : resources.winesFoundText(state.wines.count)
        model.captureBody = state.isReading ? resources.captureHintText : state.pageMessage ?? resources.captureHintText
    }

    // MARK: What's on the table? (WINELIST-R06)

    private func buildQuestions(into model: inout WineListUIModel) {
        model.wineCountText = resources.winesOnListText(state.wines.count)
        // Each question: its first chips and the ones chosen from behind the "+", then the "+" with the rest.
        let dish = { (dish: MenuDish) in
            WineListChipUIModel(id: dish.rawValue, text: resources.dishText(dish), isSelected: state.dishes.contains(dish))
        }
        let chosenMore = MenuDish.more.filter(state.dishes.contains)
        model.dishes = (MenuDish.main + chosenMore).map(dish)
        model.moreDishes = MenuDish.more.filter { !state.dishes.contains($0) }.map(dish)

        // Every kind of wine, one to choose at most; those the list doesn't have show, but can't be chosen.
        let onList = Set(state.listTypes)
        model.types = NewNoteResourcesUIModel.types.map { type in
            WineListChipUIModel(id: type, text: resources.typeText(type), isSelected: state.type == type,
                                isEnabled: onList.contains(type))
        }

        // The budget: its two limits, the one set in the sheet when it is another, and no limit. The sheet is a
        // slider over the list's prices.
        let options = state.budgetOptions
        let chosen = state.budget.map { options.contains($0) ? [] : [$0] } ?? []
        let limit = { (price: Double) in
            WineListChipUIModel(id: String(price), text: format.text(price), isSelected: state.budget == price)
        }
        model.budgets = options.isEmpty ? [] : (options + chosen).sorted().map(limit)
            + [WineListChipUIModel(id: "none", text: resources.noLimitText, isSelected: state.budget == nil)]
        model.priceRange = options.isEmpty ? nil : state.budgetRange
        model.budget = state.budget
        model.priceText = { [format] in format.text($0) }

        // The friends: the chosen ones first, then the others, the most recent first. The screen shows what fits in
        // two lines and puts the rest behind the "+".
        let friend = { (friend: Friend) in
            WineListChipUIModel(id: friend.id, text: friend.name, isSelected: state.people.contains(friend.id))
        }
        let chosenFriends = state.friends.filter { state.people.contains($0.id) }
        let otherFriends = state.friends.filter { !state.people.contains($0.id) }
        model.people = state.friends.isEmpty ? [] : [
            WineListChipUIModel(id: "you", text: resources.youText, isSelected: true, isFixed: true)
        ] + (chosenFriends + otherFriends).map(friend)
    }

    // MARK: The suggestions (WINELIST-R07)

    /// How far down the ranking the similar cheaper one and the different one are looked for, so they stay good bets.
    static let lookAhead = 8

    private func buildResults(into model: inout WineListUIModel) {
        let palates = state.palates
        let reason = WineListReason(resources: resources, table: palates.isEmpty ? nil : TableMatch.crossed(palates),
                                    isTable: palates.count > 1, dishes: dishNames, format: format)
        let ordered = Self.ordered(from: state.picks)
        let best = ordered.first?.pick
        model.wines = ordered.map { pick($0.pick, role: $0.role, reason: reason.text(for: $0.pick, role: $0.role, best: best)) }
        model.budgetNote = ordered.first.map { $0.pick.fitsBudget ? nil : resources.nothingInBudgetText } ?? nil
    }

    enum Role: Equatable { case best, cheaper, also, different, another, rest }

    /// Every wine on the list, in the order the screen shows them: the suggestions first, then the others as ranked.
    static func ordered(from picks: [WineListPick]) -> [(pick: WineListPick, role: Role)] {
        let chosen = suggestions(from: picks)
        let ids = Set(chosen.map(\.pick.id))
        return chosen + picks.filter { !ids.contains($0.id) }.map { ($0, .rest) }
    }

    /// Up to three wines, each for its own reason: the one most your style; one of the same type for less, or else
    /// the next best; and one of another type or grape, or else the next best. Only wines UVVA knows something of; a
    /// menu of types alone leaves its best guesses.
    static func suggestions(from picks: [WineListPick]) -> [(pick: WineListPick, role: Role)] {
        let known = picks.filter { $0.wine.basis.isSuggestable }
        let pool = known.isEmpty ? picks : known
        guard let best = pool.first else { return [] }
        var chosen: [(pick: WineListPick, role: Role)] = [(best, .best)]
        var left = Array(pool.dropFirst().prefix(lookAhead))
        let bestPrice = best.wine.entry.price
        if let index = left.firstIndex(where: { other in
            other.wine.wine.type == best.wine.wine.type && other.fitsBudget
                && (other.wine.entry.price.flatMap { price in bestPrice.map { price < $0 } } ?? false)
        }) {
            chosen.append((left.remove(at: index), .cheaper))
        } else if !left.isEmpty {
            chosen.append((left.removeFirst(), .also))
        }
        let grapes = Set(best.wine.wine.grapes.map { $0.lowercased() })
        if let index = left.firstIndex(where: { other in
            other.wine.wine.type != best.wine.wine.type
                || (!grapes.isEmpty && !other.wine.wine.grapes.isEmpty
                    && grapes.isDisjoint(with: other.wine.wine.grapes.map { $0.lowercased() }))
        }) {
            chosen.append((left.remove(at: index), .different))
        } else if !left.isEmpty {
            chosen.append((left.removeFirst(), .another))
        }
        return chosen
    }

    /// "Order this" on the first; on the others, only what can be said plainly against it.
    private func label(_ role: Role) -> String? {
        switch role {
        case .best: resources.orderThisText
        case .cheaper: resources.cheaperText
        case .different: resources.differentText
        case .also, .another, .rest: nil
        }
    }

    private func pick(_ pick: WineListPick, role: Role, reason: String) -> WineListPickUIModel {
        let price = pick.wine.entry.price.map(format.text)
        return WineListPickUIModel(id: pick.id, name: pick.wine.entry.name, detail: detail(of: pick.wine),
                                   price: price, match: resources.matchText(pick.percent),
                                   isOverBudget: !pick.fitsBudget, label: label(role), reason: reason,
                                   facts: facts(of: pick.wine) + [price].compactMap { $0 })
    }

    /// What the reading found of the wine, once each: its type, its grapes, its region, its country, and its vintage
    /// when the name doesn't already print it.
    func facts(of listed: WineListWine) -> [String] {
        let wine = listed.wine
        let name = listed.entry.name.lowercased()
        let type = wine.type.isEmpty ? nil : resources.typeText(wine.type)
        let place = wine.appellation ?? wine.region
        let country = wine.country.map(Self.countryName)
        let vintage = wine.vintage.map(String.init).flatMap { name.contains($0) ? nil : $0 }
        var seen = Set<String>()
        return ([type] + wine.grapes.prefix(3).map { Optional($0) } + [place, country, vintage])
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    /// The country in the app's language: the catalog and the reading name it in English, "Brazil".
    static func countryName(_ name: String) -> String {
        let english = Locale(identifier: "en")
        let language = Locale(identifier: Bundle.module.preferredLocalizations.first ?? "en")
        guard let region = Locale.Region.isoRegions.first(where: {
            english.localizedString(forRegionCode: $0.identifier)?.caseInsensitiveCompare(name) == .orderedSame
        }) else { return name }
        return language.localizedString(forRegionCode: region.identifier) ?? name
    }

    /// The grape and the place; the list's own line under the name when neither is known.
    private func detail(of listed: WineListWine) -> String {
        let wine = listed.wine
        let grapes = wine.grapes.prefix(2).joined(separator: ", ")
        let place = wine.appellation ?? wine.region ?? (wine.origin.isEmpty ? nil : wine.origin)
        let parts = [grapes.isEmpty ? nil : grapes, place].compactMap { $0 }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        return listed.entry.details.first ?? resources.typeText(wine.type)
    }

    private var orderedDishes: [MenuDish] { MenuDish.allCases.filter(state.dishes.contains) }

    private var dishNames: String {
        orderedDishes.map(resources.dishText).map { $0.lowercased() }.joined(separator: ", ")
    }
}
