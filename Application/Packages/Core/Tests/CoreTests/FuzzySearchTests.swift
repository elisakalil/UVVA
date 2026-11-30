import Testing
@testable import Core

/// The search behind every search bar: as typed first, then a typo forgiven, then the closest, never nothing.
struct FuzzySearchTests {
    private struct Wine: Equatable {
        var name: String
        var region = ""
    }

    private let wines = [Wine(name: "Malbec Reserva", region: "Mendoza"), Wine(name: "Syrah", region: "Douro"),
                         Wine(name: "Touriga Nacional", region: "Dão"), Wine(name: "Alvarinho", region: "Monção")]

    private func names(_ query: String, limit: Int = FuzzySearch.suggestionLimit) -> (names: [String], approximate: Bool) {
        let found = FuzzySearch.search(wines, query: query, limit: limit) { [$0.name, $0.region] }
        return (found.items.map(\.name), found.isApproximate)
    }

    // MARK: As typed

    @Test func blankQuery_keepsEverything() {
        #expect(names("   ") == (wines.map(\.name), false))
    }

    @Test func asTyped_ignoresCaseAndAccents_andKeepsTheOrder() {
        #expect(names("DAO") == (["Touriga Nacional"], false))
        #expect(names("o") == (["Malbec Reserva", "Syrah", "Touriga Nacional", "Alvarinho"], false))
    }

    @Test func asTyped_everyWordMustBeSomewhere() {
        #expect(names("syrah douro") == (["Syrah"], false))
    }

    /// A match as typed hides the near ones: "mario" finds Mário, not Marina too.
    @Test func asTyped_hidesTheNearOnes() {
        let people = ["Marina", "Mário"].map { Wine(name: $0) }
        let found = FuzzySearch.search(people, query: "MARIO") { [$0.name] }
        #expect(found.items.map(\.name) == ["Mário"])
        #expect(!found.isApproximate)
    }

    // MARK: A typo

    @Test(arguments: [("malbek", "Malbec Reserva"), ("syrha", "Syrah"), ("touriga nacinal", "Touriga Nacional"),
                      ("alvarino", "Alvarinho"), ("mendosa", "Malbec Reserva")])
    func aTypo_findsTheWine(query: String, wine: String) {
        #expect(names(query) == ([wine], true))
    }

    @Test func aWordStillBeingTyped_withATypo_findsIt() {
        #expect(names("alvari") == (["Alvarinho"], false))
        #expect(names("alvsri") == (["Alvarinho"], true))
    }

    @Test func twoPeople_withTheSameTypo_comeNearestFirst() {
        let people = ["João Silva", "Joana Sousa", "Joel Santos"].map { Wine(name: $0) }
        let found = FuzzySearch.search(people, query: "Joao Sliva") { [$0.name] }
        #expect(found.items.map(\.name) == ["João Silva"])
        #expect(found.isApproximate)
    }

    @Test func atTheSameDistance_theNameComesFirst() {
        let pair = [Wine(name: "Quinta", region: "Douro"), Wine(name: "Douro")]
        let found = FuzzySearch.search(pair, query: "dourro") { [$0.name, $0.region] }
        #expect(found.items.map(\.name) == ["Douro", "Quinta"])
    }

    // MARK: Never nothing

    @Test func nothingClose_offersTheNearest_upToTheLimit() {
        let found = names("zzzzzz", limit: 2)
        #expect(found.names.count == 2)
        #expect(found.approximate)
    }

    @Test func aShortWord_offersTheNearestInsteadOfNothing() {
        let found = names("xq")
        #expect(found.names.count == wines.count)
        #expect(found.approximate)
    }

    @Test func noItems_isEmpty() {
        let found = FuzzySearch.search([Wine](), query: "malbec") { [$0.name] }
        #expect(found.items.isEmpty)
        #expect(!found.isApproximate)
    }

    // MARK: Distance

    @Test func distance_countsASwapOnce() {
        #expect(FuzzySearch.distance("syrha", "syrah") == 1)
        #expect(FuzzySearch.distance("malbek", "malbec") == 1)
        #expect(FuzzySearch.distance("", "abc") == 3)
        #expect(FuzzySearch.distance("douro", "douro") == 0)
    }
}
