import Core
import Foundation
import Match
import Testing
@testable import Home

@MainActor
struct HomeCardsBuilderTests {
    let now = Date(timeIntervalSince1970: 1_793_000_000)
    var builder: HomeCardsBuilder {
        var b = HomeCardsBuilder()
        b.calendar = Calendar(identifier: .gregorian)
        return b
    }

    // MARK: HOME-R01 · Ordem fixa

    @Test func HOME_R01_withoutLessonCatalog_omitsSuggestions() {
        let kinds = builder.build(from: .full, now: now).map(\.kind)
        #expect(kinds == ["header", "glassMap", "friends", "continueLesson", "changedMapCard",
                          "winesForPalate", "chooseYourWine"])
    }

    @Test func HOME_R01_noLessonNoRating_hidesThoseCardsAndKeepsOrder() {
        var model = HomeContentModel.full
        model.courses = []
        model.lastRating = nil
        let kinds = builder.build(from: model, now: now).map(\.kind)
        #expect(kinds == ["header", "glassMap", "friends",
                          "winesForPalate", "chooseYourWine"])
    }

    // MARK: HOME-R04 · Sino

    @Test func HOME_R04_unreadNotification_showsDot() {
        var model = HomeContentModel.full
        model.notifications = [.read("1"), .unread("2")]
        #expect(builder.header(model) == .header(greeting: "Welcome back, Elisa", hasUnread: true))
    }

    @Test func HOME_R04_allRead_hidesDot() {
        var model = HomeContentModel.full
        model.notifications = [.read("1")]
        #expect(builder.header(model) == .header(greeting: "Welcome back, Elisa", hasUnread: false))
    }

    // MARK: HOME-R06 · Por onde sua taça passou

    private func glassMap(_ model: HomeContentModel) -> GlassMapCardModel? {
        guard case let .glassMap(card) = builder.build(from: model, now: now).first(where: { $0.kind == "glassMap" }) else { return nil }
        return card
    }

    @Test func HOME_R06_theMapComesFirst_withItsRegionsAndCountries() throws {
        let card = try #require(glassMap(.full))
        #expect(card.wines == 3)
        // Two Douro wines and one from Mendoza: two regions, two countries.
        #expect(card.regions == 2)
        #expect(card.countries == 2)
        #expect(card.map.pins.map(\.count).sorted() == [1, 2])
        #expect(!card.isEmpty)
        #expect(HomeResourcesUIModel().glassMapCardSummary(card) == "2 regions · 2 countries")
    }

    @Test func HOME_R06_oneRegionAndOneCountry_areSingular() {
        let one = GlassMapCardModel(map: GlassMapUIModel(), wines: 1, regions: 1, countries: 1)
        #expect(HomeResourcesUIModel().glassMapCardSummary(one) == "1 region · 1 country")
    }

    @Test func HOME_R06_aWineWithoutARegion_countsOnlyItsCountry_andNamesAreCountedOnce() throws {
        var model = HomeContentModel.full
        model.tasted.append(CellarEntry(id: "chile", name: "Chile red", region: nil, country: "Chile", status: .tasted,
                                        verdict: .yes, createdAt: .now))
        model.tasted.append(CellarEntry(id: "douro", name: "Another Douro", region: "douro", country: "portugal",
                                        status: .tasted, verdict: .no, createdAt: .now))
        let card = try #require(glassMap(model))
        #expect(card.regions == 2)
        #expect(card.countries == 3)
    }

    @Test func HOME_R06_nothingTasted_invitesTheFirstScan_andStillComesFirst() throws {
        var model = HomeContentModel.full
        model.tasted = []
        let card = try #require(glassMap(model))
        #expect(card.isEmpty)
        #expect(builder.build(from: model, now: now).map(\.kind).prefix(2) == ["header", "glassMap"])
    }

    // MARK: HOME-R11 · Amigos

    @Test func HOME_R11_noFriends_showsInvite() {
        #expect(builder.friendsCardStates([], map: PalateMap([:])) == [.noFriends])
    }

    @Test func HOME_R11_oneFriend_showsMatch() {
        let map = PalateMap([.acidity: 7, .fruit: 6])
        let marina = Friend(id: "m", name: "Marina", map: map, addedAt: .now)
        #expect(builder.friendsCardStates([marina], map: map) == [.hasMatch(friendID: "m", name: "Marina", compatibility: 100)])
    }

    @Test func HOME_R11_twoFriends_showsBestMatchAndSetTable() {
        let map = PalateMap([.acidity: 7, .fruit: 6])
        let far = Friend(id: "a", name: "A", map: PalateMap([.acidity: 1, .fruit: 1]), addedAt: .now)
        let close = Friend(id: "b", name: "B", map: map, addedAt: .now)
        #expect(builder.friendsCardStates([far, close], map: map) == [.hasMatch(friendID: "b", name: "B", compatibility: 100),
                                                                       .hasFriends(count: 2)])
    }

    @Test func FRI_R10a_pinnedFriend_takesTheMatchCard_overTheClosest() {
        let map = PalateMap([.acidity: 7, .fruit: 6])
        let far = Friend(id: "a", name: "A", map: PalateMap([.acidity: 1, .fruit: 1]), addedAt: .now)
        let close = Friend(id: "b", name: "B", map: map, addedAt: .now)
        let farMatch = TableMatch.compatibility(map, far.map)
        #expect(builder.friendsCardStates([far, close], map: map, pinned: "a")
            == [.hasMatch(friendID: "a", name: "A", compatibility: farMatch), .hasFriends(count: 2)])
        // A pin left by someone no longer a friend: the closest friend again.
        #expect(builder.friendsCardStates([far, close], map: map, pinned: "gone").first
            == .hasMatch(friendID: "b", name: "B", compatibility: 100))
    }

    @Test func HOME_R11_matchAndTable_shareARow() {
        #expect(HomeCardModel.friends(.hasMatch(friendID: "b", name: "B", compatibility: 90)).isHalfWidth)
        #expect(HomeCardModel.friends(.hasFriends(count: 2)).isHalfWidth)
        #expect(!HomeCardModel.friends(.noFriends).isHalfWidth)
    }

    // MARK: HOME-R12, R13 · Continuar lição

    @Test func HOME_R12_halfDoneModule_showsContinue() {
        let course = CourseProgress.sample(id: "m1", completed: 2, total: 5, openedDaysAgo: 0)
        #expect(builder.continueLesson([course])?.id == "m1")
    }

    @Test func HOME_R12_startedWithNoLessonDone_showsContinue() {
        var course = CourseProgress.sample(id: "m1", completed: 0, total: 5, openedDaysAgo: 0)
        course.current = LessonRef(number: 1, title: "What is wine?", step: 2)
        #expect(builder.continueLesson([course])?.current?.step == 2)
    }

    @Test func HOME_R12_finishedOrNotStarted_hidesContinue() {
        let done = CourseProgress.sample(id: "done", completed: 5, total: 5, openedDaysAgo: 0)
        var fresh = CourseProgress.sample(id: "fresh", completed: 0, total: 5, openedDaysAgo: 0)
        fresh.hasStarted = false
        #expect(builder.continueLesson([done, fresh]) == nil)
    }

    @Test func HOME_R13_twoInProgress_showsLastOpened() {
        let yesterday = CourseProgress.sample(id: "a", completed: 1, total: 5, openedDaysAgo: 1)
        let today = CourseProgress.sample(id: "b", completed: 1, total: 5, openedDaysAgo: 0)
        #expect(builder.continueLesson([yesterday, today])?.id == "b")
    }

    // MARK: HOME-R15, R16 · O eixo que mudou

    @Test func HOME_R15_noRating_hidesCard() {
        #expect(builder.axisChanged(nil) == nil)
    }

    @Test func HOME_R16_showsAxisThatMovedMost() {
        let rating = Rating(wineKey: "w", verdict: .yes, date: now, deltas: [.tannin: 0.3, .acidity: 0.1])
        #expect(builder.axisChanged(rating)?.axis == .tannin)
    }

    @Test func HOME_R16_tie_followsCanonicalOrder() {
        let rating = Rating(wineKey: "w", verdict: .yes, date: now, deltas: [.fruit: 0.2, .body: -0.2])
        #expect(builder.axisChanged(rating)?.axis == .body)
    }

    // MARK: HOME-R22, R23, R25 · Vinhos para o seu paladar

    @Test func HOME_R22_matchesEachExtremeAxis_includingBoundaryScores() {
        var model = HomeContentModel.full
        let scores = Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, 5.0) })
        model.palateMap = PalateMap(scores.merging([.floral: 7, .tannin: 4, .oak: 3]) { _, score in score })
        model.catalog = [
            Wine(id: "boundary", name: "Boundary", origin: "", profile: PalateMap([.floral: 7, .tannin: 4, .oak: 4])),
            Wine(id: "near", name: "Near", origin: "", profile: PalateMap([.floral: 8, .tannin: 3, .oak: 5])),
            Wine(id: "neutral", name: "Neutral", origin: "", profile: PalateMap([.floral: 6.9, .tannin: 4.1, .oak: 4.1]))
        ]

        let suggestions = builder.winesForPalate(model)
        #expect(suggestions.map(\.axis) == [.floral, .tannin])
        #expect(suggestions.map(\.level) == [.high, .low])
        #expect(suggestions.map(\.wine.id) == ["boundary", "boundary"])
    }

    @Test func HOME_R22_eachWine_showsItsMatchWithTheMap_asOnItsSheet() {
        let suggestions = builder.winesForPalate(.full)
        #expect(!suggestions.isEmpty)
        for suggestion in suggestions {
            #expect(suggestion.match == Similarity.percent(suggestion.wine.profile, HomeContentModel.full.palateMap))
            #expect(suggestion.match == WineDetailUIModel(wine: suggestion.wine, source: .palate(suggestion),
                                                           palateMap: HomeContentModel.full.palateMap).matchPercent)
        }
    }

    @Test func HOME_R23_wineInTheCellar_leavesAndNextEnters() throws {
        var model = HomeContentModel.full
        let before = try #require(builder.winesForPalate(model).first { $0.axis == .acidity })
        model.cellarWineKeys.insert(before.wine.id)
        let after = builder.winesForPalate(model)
        #expect(after.allSatisfy { $0.wine.id != before.wine.id })
        #expect(after.contains { $0.axis == .acidity })
    }

    @Test func HOME_R23_ratedWine_notInTheCellar_stays() throws {
        var model = HomeContentModel.full
        let before = builder.winesForPalate(model)
        model.ratedVerdicts[try #require(before.first).wine.id] = .no
        #expect(builder.winesForPalate(model) == before)
    }

    @Test func HOME_R25_noExtremeAxes_hidesCard() {
        var model = HomeContentModel.full
        model.palateMap = PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, 5) }))
        #expect(!builder.build(from: model, now: now).map(\.kind).contains("winesForPalate"))
    }

    @Test func HOME_R25_everyWineInTheCellar_hidesCard() {
        var model = HomeContentModel.full
        model.cellarWineKeys = Set(model.catalog.map(\.id))
        #expect(!builder.build(from: model, now: now).map(\.kind).contains("winesForPalate"))
    }
}

private extension CourseProgress {
    static func sample(id: String, completed: Int, total: Int, openedDaysAgo: Double) -> CourseProgress {
        CourseProgress(id: id, title: id, totalLessons: total, completedLessons: completed, hasStarted: true,
                       lastOpenedAt: Date(timeIntervalSince1970: 1_793_000_000 - openedDaysAgo * 86_400),
                       current: LessonRef(number: completed + 1, title: "Lesson", step: 1))
    }
}
