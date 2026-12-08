import Core
import Foundation
import Match

/// The bottles of a table as the screens show them, shared by the table for two and the group table.
struct TableBottlesBuilder {
    var resources: TableResourcesUIModel

    /// `maps`: every map at the table, the user's included. Why a bottle (FRI-R15a): what the model on the phone
    /// wrote for it (`written`, by `key`), or else the app's own sentence from the same facts (`briefs`).
    func rows(_ bottles: [TableBottle], maps: [PalateMap], written: [String: String] = [:]) -> [TableBottleUIModel] {
        zip(bottles, briefs(bottles, maps: maps)).map { bottle, brief in
            let axis = bottle.axis
            return TableBottleUIModel(
                id: bottle.wine.id,
                courseText: brief.courseText,
                wineName: bottle.wine.name,
                producer: bottle.wine.producer,
                axisText: axis.localizedLabel,
                why: written[Self.key(bottle)] ?? brief.fallback,
                dishTitle: bottle.recipe.title,
                levelText: AxisLevels.word(MapReading.level(bottle.wine.profile, axis), on: axis),
                grapes: bottle.wine.grapes,
                region: Self.region(bottle.wine))
        }
    }

    /// Why each wine was picked, from what the table was chosen by (`TableMatch.tableBottles`): the dish is the
    /// recipe closest to the guests' palates, and the wine the one closest to both. So the sentence says how the wine
    /// is as their palates ask (`palateAxis`), what in it meets the dish (`bridgeAxis`), and the ingredients that
    /// carry the dish (`ingredients`).
    func briefs(_ bottles: [TableBottle], maps: [PalateMap]) -> [PairingBrief] {
        var said: Set<PalateAxis> = []
        return bottles.enumerated().map { index, bottle in
            let (axis, band) = palateAxis(bottle.wine, maps: maps, avoiding: said)
            said.insert(axis)
            let palate = resources.palate(axis, band) ?? ""
            let note = resources.note(Self.bridgeAxis(bottle.wine, bottle.recipe, besides: axis))
            let ingredients = Self.ingredients(of: bottle.recipe)
            let wine = bottle.wine.name
            return PairingBrief(wineName: wine, courseText: resources.course(bottle.course), dish: bottle.recipe.title,
                                palate: palate, note: note, ingredients: ingredients,
                                fallback: resources.why(shape: index, wine: wine, palate: palate, note: note,
                                                        ingredients: ingredients),
                                index: index)
        }
    }

    /// How the wine is as the guests' palates ask for it: a reading the whole table agrees on and the wine has in the
    /// same band (what they reach for before what they only put up with), one not said yet for another course; else
    /// the reading where the wine is in the band of the table's palates, the one they ask for most. Only a band with
    /// a word of its own ("fresh"), not one that only says what the wine lacks.
    func palateAxis(_ wine: Wine, maps: [PalateMap], avoiding said: Set<PalateAxis>) -> (PalateAxis, AxisBand) {
        let byBand = TableMatch.agreements(maps).enumerated().sorted { lhs, rhs in
            lhs.element.band != rhs.element.band ? lhs.element.band > rhs.element.band : lhs.offset < rhs.offset
        }.map(\.element)
        let agreed = byBand.filter { AxisBand(wine.profile, $0.axis) == $0.band && resources.palate($0.axis, $0.band) != nil }
            .map { ($0.axis, $0.band) }
        let table = TableMatch.crossed(maps)
        let near = PalateAxis.allCases
            .filter { AxisBand(wine.profile, $0) == AxisBand(table, $0) && resources.palate($0, AxisBand(table, $0)) != nil }
            .sorted { MapReading.level(table, $0) > MapReading.level(table, $1) }
            .map { ($0, AxisBand(table, $0)) }
        let all = agreed + near
        if let pick = all.first(where: { !said.contains($0.0) }) ?? all.first { return pick }
        // The wine is far from the table on every reading with a word: what it is clearly marked by.
        let strongest = wine.profile.ranked.first { resources.palate($0, .high) != nil } ?? .fruit
        return (strongest, .high)
    }

    /// What in the wine meets the dish: the reading where both are strongest, which is what brought them together,
    /// besides the one already said of the guests' palates.
    static func bridgeAxis(_ wine: Wine, _ recipe: Recipe, besides axis: PalateAxis) -> PalateAxis {
        PalateAxis.allCases.filter { $0 != axis }
            .max { min(recipe.profile[$0], wine.profile[$0]) < min(recipe.profile[$1], wine.profile[$1]) } ?? .fruit
    }

    /// Two or three ingredients that carry the dish: its main ones, then the one that marks it, then what dresses it;
    /// never what every kitchen has (oil, butter, flour, salt, eggs) nor the rice or potatoes beside it. The dish
    /// itself when there is none.
    static func ingredients(of recipe: Recipe, limit: Int = 3) -> [String] {
        let roles = recipe.ingredients
        let mains = roles.filter { $0.role == "base" && !isPantry($0.name) }.prefix(2)
        let twist = roles.filter { $0.role == "twist" }.prefix(1)
        let dressing = roles.filter { ["sauce", "garnish"].contains($0.role) && !isPantry($0.name) }
        var names: [String] = []
        for ingredient in Array(mains) + Array(twist) + dressing {
            let name = ingredient.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty, !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { continue }
            names.append(name)
            if names.count == limit { break }
        }
        return names.isEmpty ? [TableResourcesUIModel.inSentence(recipe.title)] : names
    }

    /// What every kitchen has, by the first or last word of its name, in English and Portuguese.
    static func isPantry(_ name: String) -> Bool {
        let words = name.lowercased().split(separator: " ").map(String.init)
        guard let first = words.first, let last = words.last else { return true }
        return pantry.contains(first) || pantry.contains(last)
    }

    private static let pantry: Set<String> = [
        "oil", "butter", "sugar", "flour", "salt", "pepper", "water", "stock", "egg", "eggs", "milk", "pastry",
        "bread", "buns", "breadcrumbs", "wine", "vinegar", "garlic", "onion", "onions", "shallot", "shallots", "yeast",
        "rice", "potato", "potatoes",
        "azeite", "óleo", "manteiga", "açúcar", "farinha", "sal", "pimenta-do-reino", "água", "caldo", "ovo", "ovos",
        "leite", "massa", "pão", "pães", "fermento", "vinho", "vinagre", "alho", "cebola", "cebolas", "chalota", "chalotas",
        "arroz", "batata", "batatas"
    ]

    /// A course's pairing, so a sentence the model wrote is only shown for the wine and dish it was written for.
    static func key(_ bottle: TableBottle) -> String { bottle.wine.id + "|" + bottle.recipe.id }

    /// The region on the wine's chips: its region, or where it comes from when it has none.
    static func region(_ wine: Wine) -> String {
        if let region = wine.region, !region.isEmpty { return region }
        return wine.origin
    }

    /// "acidity", "acidity and fruit", "acidity, fruit and spice".
    static func list(_ axes: [PalateAxis], resources: TableResourcesUIModel) -> String {
        let names = axes.map { $0.localizedLabel.lowercased() }
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        default: return resources.joined(names.dropLast().joined(separator: ", "), names[names.count - 1])
        }
    }
}
