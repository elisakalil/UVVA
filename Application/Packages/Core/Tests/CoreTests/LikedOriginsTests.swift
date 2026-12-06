import Foundation
import Testing
@testable import Core

/// FRI-R11d: a friend's Map shows the grapes and regions of the wines they rated Yes or Maybe.
struct LikedOriginsTests {
    private func tasted(_ id: String, grapes: [String], region: String?, verdict: Verdict?,
                        status: CellarEntryStatus = .tasted) -> CellarEntry {
        CellarEntry(id: id, name: id, region: region, grapes: grapes, status: status, verdict: verdict, createdAt: .now)
    }

    @Test func FRI_R11d_yesAndMaybe_count() {
        let liked = LikedOrigins(entries: [
            tasted("a", grapes: ["Riesling"], region: "Mosel", verdict: .yes),
            tasted("b", grapes: ["Merlot"], region: "Bordeaux", verdict: .no),
            tasted("c", grapes: ["Syrah"], region: "Barossa", verdict: .maybe),
            tasted("d", grapes: ["Malbec"], region: "Mendoza", verdict: nil, status: .wantToTry)
        ])
        #expect(liked.grapes == ["Riesling", "Syrah"])
        #expect(liked.regions == ["Mosel", "Barossa"])
    }

    @Test func FRI_R11_mostYesFirst_thenTheNewest() {
        // Newest first, as the Cellar gives them.
        let liked = LikedOrigins(entries: [
            tasted("a", grapes: ["Syrah"], region: "Douro", verdict: .yes),
            tasted("b", grapes: ["Touriga Nacional", "Tinta Roriz"], region: "Douro", verdict: .yes),
            tasted("c", grapes: ["Touriga-Nacional"], region: "Mosel", verdict: .yes)
        ])
        #expect(liked.grapes == ["Touriga Nacional", "Syrah", "Tinta Roriz"])
        #expect(liked.regions == ["Douro", "Mosel"])
    }

    @Test func FRI_R11d_onlyNo_isEmpty() {
        let liked = LikedOrigins(entries: [tasted("a", grapes: ["Merlot"], region: nil, verdict: .no)])
        #expect(liked.isEmpty)
    }

    @Test func FRI_R11_atMostSixOfEach() {
        let entries = (0..<9).map { tasted("\($0)", grapes: ["Grape \($0)"], region: "Region \($0)", verdict: .yes) }
        let liked = LikedOrigins(entries: entries)
        #expect(liked.grapes.count == LikedOrigins.limit)
        #expect(liked.regions.first == "Region 0")
    }
}
