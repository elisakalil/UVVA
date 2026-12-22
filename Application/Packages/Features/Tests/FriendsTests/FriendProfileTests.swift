import Core
import Foundation
import Match
import Testing
@testable import Friends

@MainActor
struct FriendProfileTests {
    let social = SocialFake()
    let repository = FriendsRepositoryFake()
    let userMap = PalateMap.positions([.acidity: 7, .fruit: 6])

    func makeList(explainer: (any PairingExplaining)? = nil, onBackToHome: @escaping () -> Void = {}) -> FriendsViewModel {
        FriendsFactory(profiles: ProfilesStub(), maps: MapStub(map: userMap), friends: repository, catalog: CatalogStub(),
                       social: social, contacts: ContactsFake(access: .denied), explainer: explainer)
            .makeViewModel(onBackToHome: onBackToHome)
    }

    func befriend(_ id: String, _ name: String, map: PalateMap) {
        social.profile(id, name, map: map)
        social.request("elisa", id)
        social.request(id, "elisa")
    }

    func builder(friend: PalateMap) -> FriendProfilePresentationBuilder {
        FriendProfilePresentationBuilder(friend: Friend(id: "m", name: "Marina", map: friend, addedAt: .now),
                                         userMap: userMap, bottles: nil, resources: FriendProfileResourcesUIModel())
    }

    @Test func savingATogetherWine_replacesItsRow_andMatchesTheNewWineSheet() async throws {
        let friendMap = PalateMap.positions([.acidity: 6, .fruit: 7])
        befriend("marina", "Marina", map: friendMap)
        let alternative = Wine(id: "other-white", name: "Other White", producer: "Producer", type: "White",
                               origin: "", profile: PalateMap([.acidity: 2, .fruit: 3]))
        let list = FriendsFactory(profiles: ProfilesStub(), maps: MapStub(map: userMap), friends: repository,
                                  catalog: CatalogStub(extraWines: [alternative]), social: social,
                                  contacts: ContactsFake(access: .denied)).makeViewModel()
        await list.load()
        list.openFriend("marina")
        let profile = try #require(list.profile)
        await profile.load()
        let original = try #require(profile.uiModel.togetherWines)
        #expect(original.first?.id == "white")
        profile.openTableWine("white")
        profile.addWineToCellar()
        #expect(profile.uiModel.friendWine == nil)

        await list.cellarWineSaved("white")
        let updated = try #require(profile.uiModel.togetherWines)
        #expect(updated.map(\.id) == [alternative.id] + original.dropFirst().map(\.id))
        profile.openTableWine(alternative.id)
        let percent = Similarity.percent(alternative.profile, TableMatch.crossed([userMap, friendMap]))
        #expect(updated.first?.match?.percent == percent)
        #expect(profile.uiModel.friendWine?.content.percentage == "\(percent)%")
    }

    // MARK: FRI-R10 · Três tabs

    @Test func FRI_R10_tappingAFriend_opensTheirPalate() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        #expect(FriendProfileTab.allCases == [.compatibility, .map])
        #expect(list.profile?.uiModel.tab == .compatibility)
        #expect(list.profile?.uiModel.name == "Marina")
        list.profile?.selectTab(.map)
        #expect(list.profile?.uiModel.tab == .map)
        list.profile?.close()
        #expect(list.profile == nil)
    }

    // MARK: FRI-R11 · Palate

    @Test func FRI_R11_readings_everyAxis_leadersStronger() {
        let readings = builder(friend: PalateMap.positions([.acidity: 8, .fruit: 7, .body: 6])).readings
        #expect(readings.count == PalateAxis.allCases.count)
        #expect(readings.filter(\.isStrong).map(\.name).sorted() == ["Acidity", "Body", "Fruit"])
        #expect(readings.first { $0.name == "Acidity" }?.level == 8)
    }

    @Test func FRI_R11_giftWines_leanOnTheirLeadingReadings() async {
        let map = PalateMap.positions([.acidity: 8, .fruit: 7, .body: 6])
        befriend("marina", "Marina", map: map)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        #expect(list.profile?.uiModel.giftWines == nil)
        await list.profile?.load()
        let model = list.profile?.uiModel
        let wines = model?.giftWines ?? []
        #expect(model?.giftTitle == "Picks for Marina")
        #expect(!wines.isEmpty)
        #expect(wines.allSatisfy { ["Acidity", "Fruit", "Body"].contains($0.axisName) })
        // Under the wine, only the reading and how strong, as the Home: "High acidity", "Full body".
        #expect(wines.allSatisfy { row in
            row.axisName == "Body" ? row.axisText.hasSuffix("body") : row.axisText.hasSuffix(row.axisName.lowercased())
        })
    }

    @Test func FRI_R11_cardTitles_useTheFirstName() {
        var model = FriendProfileUIModel()
        FriendProfilePresentationBuilder(friend: Friend(id: "b", name: "Beatriz Damas", map: userMap, addedAt: .now),
                                         userMap: userMap, resources: FriendProfileResourcesUIModel())
            .build(into: &model)
        #expect(model.likedGrapesTitle == "Grapes Beatriz likes")
        #expect(model.likedRegionsTitle == "Beatriz likes wines from this region")
        #expect(model.giftTitle == "Picks for Beatriz")
    }

    @Test func FRI_R11d_map_showsTheGrapesAndRegionsTheFriendLikes() async {
        social.profile("marina", "Marina", map: userMap,
                       liked: LikedOrigins(grapes: ["Touriga Nacional", "Riesling"], regions: ["Douro"]))
        social.request("elisa", "marina")
        social.request("marina", "elisa")
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        let model = list.profile?.uiModel
        #expect(model?.likedGrapesTitle == "Grapes Marina likes")
        #expect(model?.likedGrapes == ["Touriga Nacional", "Riesling"])
        #expect(model?.likedRegionsTitle == "Marina likes wines from this region")
        #expect(model?.likedRegions == ["Douro"])
    }

    @Test func FRI_R11d_map_withoutAnyYesOrMaybe_hasNoGrapesNorRegions() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        #expect(list.profile?.uiModel.likedGrapes.isEmpty == true)
        #expect(list.profile?.uiModel.likedRegions.isEmpty == true)
    }

    @Test func FRI_R11_friendWine_readsTheMatchOnTheFriendsMap() {
        let wine = CatalogStub.wines[0]
        let friendMap = PalateMap.positions([.acidity: 8, .fruit: 6])
        let model = FriendWinePresentationBuilder(wine: wine, reader: .friend(name: "Marina", map: friendMap),
                                                  sending: .sent).build()
        #expect(model.content.percentage == "\(Similarity.percent(wine.profile, friendMap))%")
        #expect(model.content.palate == friendMap)
        #expect(model.content.percentageCaption == "match with Marina's map")
        #expect(model.content.sharedLine?.hasSuffix("Marina's map.") == true)
        #expect(model.strings.comparison == "This wine and Marina")
        #expect(model.strings.palateLegend == "Marina's map")
        #expect(model.footer == .hidden)
        #expect(model.content.findURL != nil)
    }

    @Test func FRI_R12a_scannedWine_readsTheMatchOnBothMaps_andEachOne() {
        let wine = CatalogStub.wines[1]
        let friendMap = PalateMap.positions([.tannin: 8, .oak: 7])
        let both = TableMatch.crossed([userMap, friendMap])
        let model = FriendWinePresentationBuilder(
            wine: wine, reader: .both(friendName: "Marina", userMap: userMap, friendMap: friendMap)).build()
        #expect(model.content.percentage == "\(Similarity.percent(wine.profile, both))%")
        #expect(model.content.palate == both)
        #expect(model.content.percentageCaption == "match with your two maps")
        #expect(model.strings.comparison == "This wine and you two")
        #expect(model.people.map(\.name) == ["You", "Marina"])
        #expect(model.people.map(\.percentage) == ["\(Similarity.percent(wine.profile, userMap))%",
                                                    "\(Similarity.percent(wine.profile, friendMap))%"])
    }

    @Test func aWineForTheTwo_canGoToTheCellar_besideTheMagnifyingGlass() {
        let wine = CatalogStub.wines[1]
        let friendMap = PalateMap.positions([.tannin: 8, .oak: 7])
        let both = FriendWinePresentationBuilder.Reader.both(friendName: "Marina", userMap: userMap, friendMap: friendMap)
        #expect(FriendWinePresentationBuilder(wine: wine, reader: both).build().cellar == .add)
        #expect(FriendWinePresentationBuilder(wine: wine, reader: both, isInCellar: true).build().cellar == .inCellar)
        // A wine of the friend's Map keeps "Find the wine" alone; a wine received is kept from its footer.
        #expect(FriendWinePresentationBuilder(wine: wine, reader: .friend(name: "Marina", map: friendMap)).build().cellar == nil)
        #expect(FriendWinePresentationBuilder(wine: wine, reader: .you(senderName: "Marina", map: userMap)).build().cellar == nil)
    }

    @Test func FRI_R12a_withoutAScanner_thereIsNoScan() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        let profile = try #require(list.profile)
        #expect(profile.uiModel.canScan == false)
        profile.scanWine()
        #expect(profile.uiModel.scanner == nil)
    }

    // MARK: FRI-R12 · Compatibility

    @Test func FRI_R12_title_withTheCompatibility() {
        var model = FriendProfileUIModel()
        builder(friend: userMap).build(into: &model)
        #expect(model.matchTitle == "100% match with Marina")
    }

    @Test func FRI_R12_readingByReading_bothReadings_andHowFarApart() {
        var model = FriendProfileUIModel()
        builder(friend: userMap).build(into: &model)
        #expect(model.compareRows.count == PalateAxis.allCases.count)
        #expect(model.compareRows.allSatisfy { $0.verdict == "Same" && $0.isSame && $0.mineLevel == $0.theirsLevel })
        #expect(model.compatibilityText == "100%")
        #expect(model.matchCaption == "match with Marina")
        #expect(model.guestsText == "You & Marina")
    }

    @Test func FRI_R12_readingByReading_farApart_isOpposed() {
        let row = builder(friend: PalateMap.positions([.tannin: 9])).compareRows.first { $0.name == "Tannin" }
        #expect(row?.verdict == "Opposed")
        #expect(row?.isSame == false)
    }

    func builder(user: [PalateAxis: Double], friend: [PalateAxis: Double]) -> FriendProfilePresentationBuilder {
        FriendProfilePresentationBuilder(friend: Friend(id: "m", name: "Marina", map: .positions(friend), addedAt: .now),
                                         userMap: .positions(user), bottles: nil, resources: FriendProfileResourcesUIModel())
    }

    /// Every axis apart from a map at 0 by more than 1.5, but those named. Sweetness reads 0 to 3 as one dry
    /// position (1.5), so it goes higher.
    private let apart: [PalateAxis: Double] = [.floral: 3, .body: 3, .tannin: 3, .spice: 3, .oak: 4, .sweetness: 3.4,
                                               .acidity: 3, .fruit: 3]

    @Test func FRI_R12_markedFirst_thenInMeasure_andTheBiggestDifference() {
        let friend = apart.merging([.fruit: 7.5, .tannin: 5]) { $1 }
        #expect(builder(user: [.fruit: 8, .tannin: 5], friend: friend).overlapPhrase
                == "You both like fruit that stands out in the glass and tannin in measure. The biggest difference is in oak.")
    }

    @Test func FRI_R12_oneAxisInCommon() {
        #expect(builder(user: [.fruit: 8], friend: apart.merging([.fruit: 8]) { $1 }).overlapPhrase
                == "You both like fruit that stands out in the glass. The biggest difference is in oak.")
    }

    @Test func FRI_R12_atMostTwo_closestFirst_noDifferenceWhenAllAreClose() {
        #expect(builder(user: [.acidity: 7, .fruit: 6], friend: [.acidity: 7.5, .fruit: 6.5]).overlapPhrase
                == "You both like lively acidity that makes your mouth water and little floral aroma.")
    }

    @Test func FRI_R12_littleInCommon_counts() {
        #expect(builder(user: [.acidity: 7, .fruit: 6], friend: [.tannin: 8, .oak: 8]).overlapPhrase
                == "You both like little floral aroma and light wines. The biggest difference is in tannin.")
    }

    @Test func FRI_R12_nothingInCommon_saysHowTheySplit() {
        let friend = PalateAxis.allCases.reduce(into: [PalateAxis: Double]()) { $0[$1] = 2 }
            .merging([.oak: 8, .sweetness: 3.4]) { $1 }
        #expect(builder(user: [:], friend: friend).overlapPhrase
                == "You split on oak: Marina likes pronounced oak, with vanilla and toast, and you like little oak.")
    }

    @Test func FRI_R12_nothingInCommon_sameBand_namesTheDifference() {
        let friend = PalateAxis.allCases.reduce(into: [PalateAxis: Double]()) { $0[$1] = 2 }.merging([.sweetness: 3.4]) { $1 }
        #expect(builder(user: [:], friend: friend).overlapPhrase
                == "No axis lines up between you. The biggest difference is in floral.")
    }

    @Test func FRI_R12_openThisTogether_threeBottles_withAxisAndWhy() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        await list.profile?.load()
        let bottles = list.profile?.uiModel.bottles ?? []
        #expect(bottles.count == 3)
        #expect(bottles.allSatisfy { !$0.why.isEmpty && !$0.axisText.isEmpty })
    }

    // MARK: FRI-R15a · Selected wines

    /// The watermelon salad of the catalog: its main ingredients, the one that marks it, and what every kitchen has.
    private static let salad: [RecipeIngredient] = [
        RecipeIngredient(name: "watermelon", quantity: 600, unit: "g", note: nil, role: "base"),
        RecipeIngredient(name: "feta", quantity: 200, unit: "g", note: nil, role: "base"),
        RecipeIngredient(name: "olive oil", quantity: 2, unit: "tbsp", note: nil, role: "sauce"),
        RecipeIngredient(name: "Aleppo pepper", quantity: 1, unit: "tsp", note: nil, role: "twist"),
        RecipeIngredient(name: "mint", quantity: nil, unit: nil, note: nil, role: "garnish"),
        RecipeIngredient(name: "flaky salt", quantity: nil, unit: nil, note: nil, role: "seasoning")
    ]

    /// Wines of fresh acidity (position 8) and ripe fruit (position 8), each with its own course, for a dish with
    /// `ingredients` that is all fruit.
    private func bottleRows(maps: [PalateMap], count: Int = 1, ingredients: [RecipeIngredient] = salad,
                            wine edit: (inout Wine) -> Void = { _ in }) -> [TableBottleUIModel] {
        TableBottlesBuilder(resources: TableResourcesUIModel()).rows(bottles(count: count, ingredients: ingredients, wine: edit),
                                                                     maps: maps)
    }

    private func bottles(count: Int = 1, ingredients: [RecipeIngredient] = salad,
                         wine edit: (inout Wine) -> Void = { _ in }) -> [TableBottle] {
        let recipe = Recipe(id: "r", title: "Watermelon salad", why: "", course: TableCourse.starter.rawValue,
                            wineTypes: ["White"], profile: PalateMap.positions([.fruit: 8]), ingredients: ingredients)
        let courses: [TableCourse] = [.starter, .main, .dessert]
        return (0..<count).map { index in
            var wine = Wine(id: "w\(index)", name: "Alvarinho", origin: "",
                            profile: PalateMap.positions([.acidity: 8, .fruit: 8]))
            edit(&wine)
            return TableBottle(course: courses[index % 3], wine: wine, recipe: recipe, axis: .acidity)
        }
    }

    private var freshPalates: [PalateMap] { [PalateMap.positions([.acidity: 8]), PalateMap.positions([.acidity: 8])] }

    @Test func FRI_R15a_selectedWine_oneSentence_thePalateAndTheDishsIngredients() {
        let row = bottleRows(maps: freshPalates).first
        // Fresh: the acidity both palates ask for, and the wine has. Olive oil and salt are left out.
        #expect(row?.why == "Fresh, just as your palates ask, Alvarinho goes beautifully with watermelon, feta, and Aleppo pepper.")
        #expect(row?.courseText == "Starter")
        #expect(row?.dishTitle == "Watermelon salad")
    }

    @Test func FRI_R15a_selectedWine_whatInTheWineMeetsTheDish_isWhereBothAreStrongest() {
        let briefs = TableBottlesBuilder(resources: TableResourcesUIModel()).briefs(bottles(), maps: freshPalates)
        #expect(briefs.first?.palate == "fresh")
        // The salad is all fruit, and so is the wine: not the acidity, already said of the palates.
        #expect(briefs.first?.note == "ripe fruit")
        #expect(briefs.first?.ingredients == ["watermelon", "feta", "Aleppo pepper"])
    }

    @Test func FRI_R15a_selectedWine_eachCourseOpensItsOwnWay() {
        let rows = bottleRows(maps: freshPalates, count: 3)
        #expect(rows.map(\.why) == [
            "Fresh, just as your palates ask, Alvarinho goes beautifully with watermelon, feta, and Aleppo pepper.",
            // Both palates ask for little body and soft tannin too, and the wine has them: each said once.
            "Alvarinho is light, just the way you like it, with ripe fruit to go with watermelon, feta, and Aleppo pepper.",
            "Watermelon, feta, and Aleppo pepper call for a wine with ripe fruit, and Alvarinho, smooth just as you like it, has plenty."
        ])
    }

    @Test func FRI_R15a_selectedWine_aDishOfPantryOnly_isNamedItself() {
        let pantry = [RecipeIngredient(name: "puff pastry", quantity: 1, unit: nil, note: nil, role: "base"),
                      RecipeIngredient(name: "caster sugar", quantity: 50, unit: "g", note: nil, role: "sauce")]
        #expect(bottleRows(maps: freshPalates, ingredients: pantry).first?.why
                == "Fresh, just as your palates ask, Alvarinho goes beautifully with watermelon salad.")
    }

    @Test func FRI_R15a_pantry_byTheFirstOrLastWord() {
        for name in ["olive oil", "sunflower oil", "caster sugar", "puff pastry", "azeite de oliva", "açúcar refinado",
                     "farinha de trigo", "sal em flocos", "pimenta-do-reino", "ovos", "arroz jasmim", "batatas"] {
            #expect(TableBottlesBuilder.isPantry(name), "\(name)")
        }
        for name in ["watermelon", "feta", "bife tomahawk", "creme de leite fresco", "pimenta de Alepo"] {
            #expect(!TableBottlesBuilder.isPantry(name), "\(name)")
        }
    }

    @Test func FRI_R15a_selectedWine_grapesThenRegion() {
        let row = bottleRows(maps: freshPalates) { wine in
            wine.grapes = ["Touriga Nacional", "Tinta Roriz"]
            wine.region = "Douro"
        }.first
        #expect(row?.grapes == ["Touriga Nacional", "Tinta Roriz"])
        #expect(row?.region == "Douro")
    }

    @Test func FRI_R15a_selectedWine_withoutRegion_showsWhereItComesFrom() {
        #expect(bottleRows(maps: freshPalates) { $0.origin = "Portugal" }.first?.region == "Portugal")
    }

    @Test func FRI_R15a_dishInASentence_lowercasedUnlessAName() {
        #expect(TableResourcesUIModel.inSentence("Grilled sardines") == "grilled sardines")
        #expect(TableResourcesUIModel.inSentence("Thai green curry") == "Thai green curry")
        #expect(TableResourcesUIModel.inSentence("BBQ ribs") == "BBQ ribs")
    }

    // MARK: FRI-R15 · Menu

    @Test func FRI_R15_menu_starterMainDessert_eachWithItsDish() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        await list.profile?.load()
        let model = list.profile?.uiModel
        #expect(model?.dinnerTitle == "The perfect dinner for You & Marina")
        #expect(model?.bottles?.map(\.courseText) == ["Starter", "Main", "Dessert"])
        #expect(model?.bottles?.map(\.dishTitle) == ["Grilled sardines", "Mushroom risotto", "Pastel de nata"])
    }

    // MARK: FRI-R17 · Última mesa

    @Test func FRI_R17_settingTheTable_keepsItAsTheLast() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        #expect(try await repository.lastTable() == nil)
        await list.profile?.setTable()
        #expect(list.profile?.uiModel.isTableOpen == true)
        #expect(try await repository.lastTable() == ["marina"])
    }

    @Test func HOME_R11_matchCard_opensTheLastTable() async throws {
        befriend("marina", "Marina", map: userMap)
        befriend("rui", "Rui", map: PalateMap.positions([.spice: 8]))
        try await repository.saveLastTable(["rui"])
        let list = makeList()
        await list.openLastTable()
        #expect(list.profile?.id == "rui")
        #expect(list.profile?.uiModel.tab == .compatibility)
        #expect(list.profile?.uiModel.isTableOpen == true)
    }

    @Test func HOME_R11_noLastTable_opensTheOnlyFriend() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.openLastTable()
        #expect(list.profile?.id == "marina")
        #expect(list.profile?.uiModel.tab == .compatibility)
        #expect(list.profile?.uiModel.isTableOpen == true)
    }

    @Test func HOME_R11_matchCard_opensTheProfileOverTheHome_withoutATable() async throws {
        befriend("marina", "Marina", map: userMap)
        var wentHome = 0
        let list = makeList(onBackToHome: { wentHome += 1 })
        await list.openFriendFromHome("marina")
        #expect(list.homeFriend?.id == "marina")
        #expect(list.homeFriend?.profile?.id == "marina")
        #expect(list.isFriendOverHome)
        // Over the Home, not in the Friends tab.
        #expect(list.profile == nil)
        await list.homeFriend?.profile?.load()
        #expect(list.homeFriend?.profile?.uiModel.isTableOpen == false)
        #expect(try await repository.lastTable() == nil)
        list.homeFriend?.profile?.close()
        #expect(list.homeFriend == nil)
        #expect(wentHome == 0)
    }

    @Test func HOME_R11_matchCard_showsTheLoading_untilTheFriendsAreRead() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        let opening = Task { await list.openFriendFromHome("marina") }
        await Task.yield()
        if list.homeFriend?.profile == nil { #expect(list.homeFriend?.id == "marina") }
        await opening.value
        #expect(list.homeFriend?.profile?.id == "marina")
    }

    @Test func HOME_R11_matchCard_unknownFriend_closesTheSheet() async {
        let list = makeList()
        await list.openFriendFromHome("nobody")
        #expect(list.homeFriend == nil)
    }

    @Test func HOME_R04b_newFriendNotification_opensOnlyTheProfile_withoutATable() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.openFriendProfile("marina")
        #expect(list.profile?.id == "marina")
        #expect(list.profile?.uiModel.tab == .compatibility)
        #expect(list.profile?.uiModel.isTableOpen == false)
        await list.profile?.load()
        #expect(list.profile?.uiModel.isTableOpen == false)
        #expect(try await repository.lastTable() == nil)
        #expect(list.groupTable == nil)
    }

    // MARK: FRI-R10a · Fixar no Início

    @Test func FRI_R10a_pin_keepsOneFriendOnTheHome_andTheToastSaysWhoLeft() async throws {
        befriend("marina", "Marina", map: userMap)
        befriend("pedro", "Pedro", map: userMap)
        var changes = 0
        let list = FriendsFactory(profiles: ProfilesStub(), maps: MapStub(map: userMap), friends: repository,
                                  catalog: CatalogStub(), social: social, contacts: ContactsFake(access: .denied))
            .makeViewModel(onFriendsChange: { changes += 1 })
        await list.load()
        changes = 0

        list.openFriend("pedro")
        await list.profile?.load()
        #expect(list.profile?.uiModel.canPin == true)
        #expect(list.profile?.uiModel.isPinned == false)
        await list.profile?.togglePin()
        #expect(list.profile?.uiModel.isPinned == true)
        #expect(list.profile?.uiModel.notice == "Pedro now stays pinned to the Home")
        #expect(try await repository.pinnedFriend() == "pedro")
        #expect(changes == 1)
        list.profile?.close()

        // Pinning Marina unpins Pedro, and the toast says so.
        list.openFriend("marina")
        await list.profile?.load()
        #expect(list.profile?.uiModel.isPinned == false)
        await list.profile?.togglePin()
        #expect(list.profile?.uiModel.notice == "Marina now stays pinned to the Home, in place of Pedro")
        #expect(try await repository.pinnedFriend() == "marina")
        #expect(changes == 2)
        list.profile?.close()

        list.openFriend("pedro")
        await list.profile?.load()
        #expect(list.profile?.uiModel.isPinned == false)
    }

    @Test func FRI_R10a_unpin_leavesTheHomeToTheBestMatch() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        await list.profile?.load()
        await list.profile?.togglePin()
        await list.profile?.togglePin()
        #expect(list.profile?.uiModel.isPinned == false)
        #expect(list.profile?.uiModel.notice == "Unpinned. Your Home shows your best match again.")
        #expect(try await repository.pinnedFriend() == nil)
    }

    @Test func FRI_R10a_removingThePinnedFriend_unpinsThem() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        await list.profile?.load()
        await list.profile?.togglePin()
        list.profile?.askToRemove()
        await list.profile?.confirmRemoval()
        #expect(try await repository.pinnedFriend() == nil)
    }

    // MARK: D4 · Remover

    @Test func D4_remove_takesTheRequestBack_withoutTellingThem() async throws {
        befriend("marina", "Marina", map: userMap)
        var changes = 0
        let list = FriendsFactory(profiles: ProfilesStub(), maps: MapStub(map: userMap), friends: repository,
                                  catalog: CatalogStub(), social: social, contacts: ContactsFake(access: .denied))
            .makeViewModel(onFriendsChange: { changes += 1 })
        await list.load()
        changes = 0
        list.openFriend("marina")
        list.profile?.askToRemove()
        #expect(list.profile?.uiModel.isConfirmingRemoval == true)
        await list.profile?.confirmRemoval()
        #expect(list.profile == nil)
        #expect(list.uiModel.friends.isEmpty)
        #expect(changes == 1)
        #expect(social.requests.map { "\($0.from)-\($0.to)" } == ["marina-elisa"])
        // Her request is still there until her next refresh, but it never shows as a request.
        await list.reload()
        #expect(list.uiModel.requests.isEmpty)
        #expect(list.uiModel.friends.isEmpty)
    }

    @Test func D4_cancelRemoval_keepsTheFriend() async {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        list.profile?.askToRemove()
        list.profile?.cancelRemoval()
        #expect(list.profile?.uiModel.isConfirmingRemoval == false)
        #expect(social.requests.count == 2)
    }

    // MARK: FRI-R15a · The model on the phone

    @Test func FRI_R15a_theModelOnThePhone_saysWhyEachWineGoesWithItsDish() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList(explainer: ExplainerFake { "Written for \($0.dish), from: \($0.fallback)" })
        await list.load()
        list.openFriend("marina")
        await list.profile?.setTable()
        let bottles = try #require(list.profile?.uiModel.bottles)
        #expect(!bottles.isEmpty)
        for bottle in bottles {
            // The model is told what the app would say, and its sentence takes the place of the app's.
            #expect(bottle.why.hasPrefix("Written for \(bottle.dishTitle), from: "))
            #expect(bottle.why.contains(bottle.wineName))
        }
    }

    @Test func FRI_R15a_noModelOnThePhone_theRulesSentenceStays() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList(explainer: ExplainerFake { _ in nil })
        await list.load()
        list.openFriend("marina")
        await list.profile?.setTable()
        let bottles = try #require(list.profile?.uiModel.bottles)
        #expect(!bottles.isEmpty)
        #expect(bottles.allSatisfy { $0.why.contains($0.wineName) && !$0.why.hasPrefix("Written") })
    }

    // MARK: FRI-R15b · Save for later

    @Test func FRI_R15b_saveForLater_keepsTheTableAsShown_andListsItOnCompatibility() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        let profile = try #require(list.profile)
        await profile.setTable()
        #expect(!profile.uiModel.isTableSaved)
        #expect(profile.uiModel.savedTables.isEmpty)

        await profile.saveTable()
        #expect(profile.uiModel.isTableSaved)
        let saved = try await repository.savedTables()
        #expect(saved.count == 1)
        #expect(saved.first?.friendIDs == ["marina"])
        #expect(saved.first?.guests == profile.uiModel.guestsText)
        #expect(saved.first?.courses.map(\.dish) == profile.uiModel.bottles?.map(\.dishTitle))
        #expect(saved.first?.courses.map(\.why) == profile.uiModel.bottles?.map(\.why))
        #expect(saved.first?.courses.first?.steps == profile.uiModel.recipes?.first?.steps)
        #expect(profile.uiModel.savedTables.map(\.id) == saved.map(\.id))

        // It opens again, read only, as it was.
        profile.openSavedTable(saved[0].id)
        #expect(profile.uiModel.openedSavedTable?.bottles.map(\.why) == profile.uiModel.bottles?.map(\.why))
        #expect(profile.uiModel.openedSavedTable?.recipes.map(\.title) == profile.uiModel.recipes?.map(\.title))
        profile.closeSavedTable()
        #expect(profile.uiModel.openedSavedTable == nil)
    }

    @Test func FRI_R15b_deletingAKeptTable_takesItAway_andClosesItsSheet() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        let profile = try #require(list.profile)
        await profile.setTable()
        await profile.saveTable()
        let saved = try await repository.savedTables()
        profile.openSavedTable(saved[0].id)

        await profile.deleteSavedTable()
        #expect(try await repository.savedTables().isEmpty)
        #expect(profile.uiModel.savedTables.isEmpty)
        #expect(profile.uiModel.openedSavedTable == nil)
        // It was the table shown: "Save for later" comes back.
        #expect(!profile.uiModel.isTableSaved)
    }

    @Test func FRI_R15b_aTableSetAgain_isNotSavedYet() async throws {
        befriend("marina", "Marina", map: userMap)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        let profile = try #require(list.profile)
        await profile.setTable()
        await profile.saveTable()
        profile.toggleInSeason()
        await profile.setTable()
        #expect(!profile.uiModel.isTableSaved)
        #expect(profile.uiModel.savedTables.count == 1)
    }

    @Test func FRI_R15b_aTableSavedWithAnotherFriend_isNotOnThisOne() async throws {
        befriend("marina", "Marina", map: userMap)
        let other = SavedTable(friendIDs: ["rui"], guests: "You & Rui", friendNames: ["Rui"], footer: "", courses: [])
        try await repository.saveTable(other)
        let list = makeList()
        await list.load()
        list.openFriend("marina")
        await list.profile?.load()
        #expect(list.profile?.uiModel.savedTables.isEmpty == true)
    }

    @Test func FRI_R15b_aTableOpenedFromYou_opensReadOnlyOverFriends() async throws {
        let saved = SavedTable(id: "t1", friendIDs: ["rui"], guests: "You & Rui", friendNames: ["Rui"], footer: "",
                               courses: [])
        try await repository.saveTable(saved)
        let list = makeList()
        await list.openSavedTable("t1")
        #expect(list.uiModel.openedSavedTable?.guests == "You & Rui")
        list.closeSavedTable()
        #expect(list.uiModel.openedSavedTable == nil)
    }
}
