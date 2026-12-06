import Core
import Foundation
import SwiftData
import Testing
@testable import Storage

struct FriendsStoreTests {
    let store: FriendsStore
    let marina = Friend(id: "marina", name: "Marina", map: PalateMap([.acidity: 7]), addedAt: Date(timeIntervalSince1970: 10))
    let bia = Friend(id: "bia", name: "Bia", map: PalateMap([.tannin: 6]), addedAt: Date(timeIntervalSince1970: 20))

    init() throws {
        store = FriendsStore(modelContainer: try AppStore.makeInMemoryContainer())
    }

    // MARK: Cache dos amigos

    @Test func noFriends_atFirst() async throws {
        #expect(try await store.friends().isEmpty)
    }

    @Test func FRI_R04_friends_byName_withTheirMaps() async throws {
        try await store.replaceFriends([marina, bia])
        #expect(try await store.friends() == [bia, marina])
    }

    @Test func replace_updatesAndRemoves() async throws {
        try await store.replaceFriends([marina, bia])
        var moved = marina
        moved.map = PalateMap([.acidity: 3, .fruit: 8])
        try await store.replaceFriends([moved])
        #expect(try await store.friends() == [moved])
    }

    @Test func FRI_R11_friend_keepsTheGrapesAndRegionsTheyLike() async throws {
        var liking = marina
        liking.liked = LikedOrigins(grapes: ["Touriga Nacional", "Riesling"], regions: ["Douro"])
        try await store.replaceFriends([liking])
        #expect(try await store.friends() == [liking])
    }

    @Test func friend_keepsTheirPhoto_andLosesItWhenRemoved() async throws {
        var withPhoto = marina
        withPhoto.photo = Data([0xFF, 0xD8, 0x01])
        try await store.replaceFriends([withPhoto])
        #expect(try await store.friends() == [withPhoto])
        try await store.replaceFriends([marina])
        #expect(try await store.friends().first?.photo == nil)
    }

    @Test func replace_withTheSameFriendTwice_keepsOne() async throws {
        try await store.replaceFriends([marina, marina])
        #expect(try await store.friends().count == 1)
    }

    // MARK: FRI-R08a · Recusar

    @Test func FRI_R08a_decline_isKept_once() async throws {
        try await store.decline("marina")
        try await store.decline("marina")
        #expect(try await store.declinedRequests() == ["marina"])
    }

    // MARK: FRI-R09 · ×

    @Test func FRI_R09_dismissedSuggestion_isKept() async throws {
        try await store.dismissSuggestion("sofia")
        #expect(try await store.dismissedSuggestions() == ["sofia"])
    }

    // MARK: FRI-R17 · Última mesa

    @Test func FRI_R17_lastTable_isTheLastSaved() async throws {
        #expect(try await store.lastTable() == nil)
        try await store.saveLastTable(["marina"])
        try await store.saveLastTable(["bia", "rui"])
        #expect(try await store.lastTable() == ["bia", "rui"])
    }

    // MARK: FRI-R10a · Fixar no Início

    @Test func FRI_R10a_onePinnedFriend_theLastOne() async throws {
        #expect(try await store.pinnedFriend() == nil)
        try await store.pinFriend("marina")
        try await store.pinFriend("pedro")
        #expect(try await store.pinnedFriend() == "pedro")
        try await store.pinFriend(nil)
        #expect(try await store.pinnedFriend() == nil)
    }

    // MARK: FRI-R15b · Save for later

    @Test func FRI_R15b_savedTables_newestFirst_asTheyWereShown() async throws {
        #expect(try await store.savedTables().isEmpty)
        let course = SavedTable.Course(wineID: "white", courseText: "Entrada", wineName: "Alvarinho",
                                       producer: "Soalheiro", why: "A acidez equilibra o sal das sardinhas.",
                                       grapes: ["Alvarinho"], region: "Vinho Verde", dish: "Sardinhas grelhadas",
                                       dishWhy: "", servesText: "Serve 4", ingredients: ["8 sardinhas"],
                                       steps: ["Grelhe."])
        let older = SavedTable(id: "a", friendIDs: ["marina"], savedAt: Date(timeIntervalSince1970: 10),
                               guests: "Você e Marina", friendNames: ["Marina"], footer: "", courses: [course])
        let newer = SavedTable(id: "b", friendIDs: ["bia", "rui"], savedAt: Date(timeIntervalSince1970: 20),
                               guests: "Vocês 3", friendNames: ["Bia", "Rui"], footer: "", courses: [])
        try await store.saveTable(older)
        try await store.saveTable(newer)
        #expect(try await store.savedTables() == [newer, older])
    }

    @Test func FRI_R15b_savingTheSameTableAgain_replacesIt() async throws {
        var table = SavedTable(id: "a", friendIDs: ["marina"], guests: "Você e Marina", friendNames: ["Marina"],
                               footer: "", courses: [])
        try await store.saveTable(table)
        table.footer = "Lido dos dois mapas"
        try await store.saveTable(table)
        #expect(try await store.savedTables() == [table])
    }

    @Test func FRI_R15b_deletingATable_takesAwayItsCopies_andLeavesTheOthers() async throws {
        let table = SavedTable(id: "a", friendIDs: ["marina"], guests: "Você e Marina", friendNames: ["Marina"],
                               footer: "", courses: [])
        let other = SavedTable(id: "b", friendIDs: ["rui"], guests: "Você e Rui", friendNames: ["Rui"],
                               footer: "", courses: [])
        try await store.saveTable(table)
        try await store.saveTable(other)
        try await store.deleteTable("a")
        #expect(try await store.savedTables() == [other])
    }
}
