import Core
import Foundation
import Testing
@testable import Friends

@MainActor
struct FriendsViewModelTests {
    let social = SocialFake()
    let repository = FriendsRepositoryFake()
    var contacts = ContactsFake()
    let marinaMap = PalateMap([.acidity: 8, .fruit: 7, .body: 6])

    func makeViewModel(contacts: ContactsFake? = nil, onFriendsChange: @escaping () -> Void = {},
                       onAddFriends: @escaping () -> Void = {},
                       onBackToHome: @escaping () -> Void = {}) -> FriendsViewModel {
        FriendsFactory(profiles: ProfilesStub(), maps: MapStub(), friends: repository, catalog: CatalogStub(),
                       social: social,
                       contacts: contacts ?? self.contacts,
                       homeCountry: PhoneCountries.country(region: "PT")!)
            .makeViewModel(onFriendsChange: onFriendsChange, onAddFriends: onAddFriends, onBackToHome: onBackToHome)
    }

    func friends(of me: String, _ name: String, map: PalateMap? = nil) {
        social.profile(name.lowercased(), name, map: map ?? marinaMap)
        social.request(me, name.lowercased())
        social.request(name.lowercased(), me)
    }

    // MARK: Splash · só o que o telefone guarda

    @Test func prefetchKept_showsTheKeptFriends_withoutTheNetwork_thenPrefetchBringsTheRest() async {
        repository.state.withLock { $0.friends = [Friend(id: "bia", name: "Bia", map: marinaMap, addedAt: .now)] }
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel()

        await viewModel.prefetchKept()
        #expect(viewModel.uiModel.friends.map(\.name) == ["Bia"])

        await viewModel.prefetch()
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
    }

    @Test func prefetchKept_afterARead_keepsWhatWasRead() async {
        repository.state.withLock { $0.friends = [Friend(id: "bia", name: "Bia", map: marinaMap, addedAt: .now)] }
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel()

        await viewModel.prefetch()
        await viewModel.prefetchKept()
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
    }

    // MARK: FRI-R04 · Lista

    @Test func FRI_R04_byName_withCount() async {
        for name in ["Marina", "Bia", "Rui"] { friends(of: "elisa", name) }
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.friends.map(\.name) == ["Bia", "Marina", "Rui"])
        #expect(viewModel.uiModel.countText == "3 friends")
        #expect(viewModel.uiModel.isEmpty == false)
    }

    @Test func search_keepsTheFriendsWhoseNameHoldsIt_ignoringCaseAndAccents() async {
        for name in ["Marina", "Mário", "Rui"] { friends(of: "elisa", name) }
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("mar")
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina", "Mário"])
        #expect(viewModel.uiModel.isSearching)
        viewModel.updateQuery("MARIO")
        #expect(viewModel.uiModel.friends.map(\.name) == ["Mário"])
        viewModel.updateQuery(" ")
        #expect(viewModel.uiModel.friends.count == 3)
        #expect(!viewModel.uiModel.isSearching)
    }

    @Test func search_aTypo_findsTheFriend_andSaysItIsTheClosest() async {
        for name in ["Marina", "Mário", "Rui"] { friends(of: "elisa", name) }
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("Marnia")
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
        #expect(viewModel.uiModel.closestText == "Closest to “Marnia”")
        viewModel.updateQuery("mar")
        #expect(viewModel.uiModel.closestText == nil)
    }

    @Test func search_endsWhenChoosingWhoComes() async {
        for name in ["Marina", "Bia"] { friends(of: "elisa", name) }
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("bia")
        viewModel.startSelecting()
        #expect(viewModel.uiModel.query.isEmpty)
        #expect(viewModel.uiModel.friends.count == 2)
    }

    // MARK: FRI-R18, R20 · Sair da escolha

    @Test func FRI_R18_cancel_endsTheChoice_andStaysInFriends() async {
        for name in ["Marina", "Bia"] { friends(of: "elisa", name) }
        var wentHome = 0
        let viewModel = makeViewModel(onBackToHome: { wentHome += 1 })
        await viewModel.load()
        viewModel.startSelecting()
        viewModel.toggle("bia")
        viewModel.cancelSelecting()
        #expect(!viewModel.uiModel.isSelecting)
        #expect(viewModel.uiModel.selectedIDs.isEmpty)
        #expect(wentHome == 0)
    }

    @Test func FRI_R20_choiceFromTheHome_cancel_goesBackToTheHome() async {
        for name in ["Marina", "Bia"] { friends(of: "elisa", name) }
        var wentHome = 0
        let viewModel = makeViewModel(onBackToHome: { wentHome += 1 })
        await viewModel.load()
        viewModel.startSelectingFromHome()
        #expect(viewModel.uiModel.isSelecting)
        viewModel.cancelSelecting()
        #expect(!viewModel.uiModel.isSelecting)
        #expect(wentHome == 1)
        // A later choice started in Friends stays in Friends.
        viewModel.startSelecting()
        viewModel.cancelSelecting()
        #expect(wentHome == 1)
    }

    @Test func FRI_R20_choiceFromTheHome_settingTheTable_doesNotGoBackToTheHome() async {
        for name in ["Marina", "Bia"] { friends(of: "elisa", name) }
        var wentHome = 0
        let viewModel = makeViewModel(onBackToHome: { wentHome += 1 })
        await viewModel.load()
        viewModel.startSelectingFromHome()
        viewModel.toggle("marina")
        viewModel.toggle("bia")
        viewModel.findBottle()
        viewModel.closeGroupTable()
        viewModel.startSelecting()
        viewModel.cancelSelecting()
        #expect(wentHome == 0)
    }

    @Test func FRI_R04_row_showsNameAndCompatibility() async {
        friends(of: "elisa", "Marina", map: PalateMap([.acidity: 7, .fruit: 6]))
        let viewModel = makeViewModel()
        await viewModel.load()
        let row = viewModel.uiModel.friends.first
        #expect(row?.name == "Marina")
        #expect(row?.compatibilityText == "100%")
    }

    /// The photo each one published: the friend's row and the request's row show it, and it is kept for the next
    /// opening without network.
    @Test func FRI_R04_rows_showThePublishedPhoto() async throws {
        let photo = Data([0xFF, 0xD8, 0x01])
        social.profile("marina", "Marina", map: marinaMap, photo: photo)
        social.request("elisa", "marina")
        social.request("marina", "elisa")
        social.profile("rui", "Rui", photo: photo)
        social.request("rui", "elisa")
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.friends.first?.photo == photo)
        #expect(viewModel.uiModel.requests.first?.photo == photo)
        #expect(try await repository.friends().first?.photo == photo)
    }

    @Test func FRI_R01_friendWithoutAMap_isLeftOut() async {
        friends(of: "elisa", "Marina")
        social.profile("rui", "Rui", map: nil)
        social.request("elisa", "rui")
        social.request("rui", "elisa")
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
    }

    @Test func friends_areKeptOnTheDevice() async throws {
        friends(of: "elisa", "Marina")
        await makeViewModel().load()
        #expect(try await repository.friends().map(\.id) == ["marina"])
    }

    // MARK: FRI-R06 · Vazio

    @Test func FRI_R06_noFriendsNoRequests_isEmpty_withInvite() async {
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.isEmpty)
        #expect(viewModel.uiModel.invite?.message.contains("https://uvva.app/invite/elisa") == true)
        viewModel.openInvite()
        #expect(viewModel.uiModel.isInviting)
        viewModel.closeInvite()
        #expect(viewModel.uiModel.isInviting == false)
    }

    // MARK: FRI-R08a · Pedidos recebidos

    @Test func FRI_R08a_request_showsWithSignature() async {
        social.profile("marina", "Marina", map: marinaMap)
        social.request("marina", "elisa")
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.requests.map(\.name) == ["Marina"])
        #expect(viewModel.uiModel.friends.isEmpty)
        #expect(viewModel.uiModel.isEmpty == false)
    }

    @Test func FRI_R08a_accept_makesAFriend_andSaysSo() async {
        social.profile("marina", "Marina Alves", map: marinaMap)
        social.request("marina", "elisa")
        var changes = 0
        let viewModel = makeViewModel(onFriendsChange: { changes += 1 })
        await viewModel.load()
        await viewModel.accept("marina")
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina Alves"])
        #expect(viewModel.uiModel.requests.isEmpty)
        #expect(viewModel.uiModel.toastText == "Marina Alves is now your friend.")
        #expect(social.requests.contains { $0.from == "elisa" && $0.to == "marina" })
        #expect(changes == 1)
    }

    @Test func FRI_R08a_accept_failing_putsTheRequestBack() async {
        social.profile("marina", "Marina", map: marinaMap)
        social.request("marina", "elisa")
        let viewModel = makeViewModel()
        await viewModel.load()
        social.failWrites()
        await viewModel.accept("marina")
        #expect(viewModel.uiModel.requests.map(\.id) == ["marina"])
        #expect(viewModel.uiModel.friends.isEmpty)
        #expect(viewModel.uiModel.toastText == nil)
    }

    @Test func FRI_R08a_decline_goes_withoutTellingTheSender() async throws {
        social.profile("marina", "Marina", map: marinaMap)
        social.request("marina", "elisa")
        let viewModel = makeViewModel()
        await viewModel.load()
        await viewModel.decline("marina")
        #expect(viewModel.uiModel.requests.isEmpty)
        #expect(social.requests.count == 1)
        #expect(try await repository.declinedRequests() == ["marina"])
        await viewModel.reload()
        #expect(viewModel.uiModel.requests.isEmpty)
    }

    // MARK: FRI-R04b · Adicionados e convidados

    @Test func FRI_R04b_added_isFadedAtTheEnd_byTheirContactName() async {
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        #expect(viewModel.uiModel.pending.isEmpty)
        await viewModel.add("sofia")
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
        #expect(viewModel.uiModel.pending.map(\.name) == ["Sofia Reis"])
        #expect(viewModel.uiModel.pending.first?.statusText == "ADDED")
        await viewModel.cancelRequest("sofia")
        #expect(viewModel.uiModel.pending.isEmpty)
    }

    @Test func FRI_R04b_added_withoutQuickAdd_goesByTheirFirstName() async {
        social.profile("rui", "Rui")
        social.request("elisa", "rui")
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.pending.map(\.name) == ["Rui"])
        #expect(viewModel.uiModel.friends.isEmpty)
    }

    @Test func FRI_R04b_invited_followTheAdded_untilTheyJoin() async {
        social.profile("rui", "Rui")
        social.request("elisa", "rui")
        try? await repository.saveInvite(InvitedContact(id: "c2", name: "Carla Souza", phones: ["913 000 000"], invitedAt: .now))
        try? await repository.saveInvite(InvitedContact(id: "c3", name: "Bruno", phones: ["914 000 000"], invitedAt: .now))
        social.profile("bruno", "Bruno", phone: "+351914000000")
        let viewModel = makeViewModel()
        await viewModel.load()
        #expect(viewModel.uiModel.pending.map(\.name) == ["Rui", "Carla Souza"])
        #expect(viewModel.uiModel.pending.map(\.statusText) == ["ADDED", "INVITED"])
        // Bruno joined: his invite is forgotten.
        let left = try? await repository.invitedContacts()
        #expect(left?.map(\.id) == ["c2"])
    }

    // MARK: FRI-R07, R08, R09 · Quick add

    private func sofiaContact() -> ContactsFake {
        social.profile("sofia", "Sofia", map: marinaMap, phone: "+351912345678")
        return ContactsFake(contacts: [DeviceContact(id: "c1", givenName: "Sofia", familyName: "Reis", phones: ["912 345 678"])])
    }

    @Test func FRI_R07_contactOnUVVA_isSuggested_byTheirContactName() async {
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        guard case let .suggestions(rows) = viewModel.uiModel.quickAdd else { Issue.record("no suggestions"); return }
        #expect(rows.map(\.name) == ["Sofia Reis"])
    }

    @Test func FRI_R01_contactWithoutAMap_isNotSuggested() async {
        social.profile("sofia", "Sofia", map: nil, phone: "+351912345678")
        let contacts = ContactsFake(contacts: [DeviceContact(id: "c1", givenName: "Sofia", familyName: "", phones: ["912345678"])])
        let viewModel = makeViewModel(contacts: contacts)
        await viewModel.load()
        #expect(viewModel.uiModel.quickAdd == .noSuggestions)
    }

    @Test func FRI_R07_friendsAndPeopleWhoAsked_areNotSuggested() async {
        let contacts = sofiaContact()
        social.request("sofia", "elisa")
        let viewModel = makeViewModel(contacts: contacts)
        await viewModel.load()
        #expect(viewModel.uiModel.quickAdd == .noSuggestions)
        #expect(viewModel.uiModel.requests.map(\.id) == ["sofia"])
    }

    /// Sofia and João, both on UVVA and in the address book.
    private func sofiaAndJoaoContacts() -> ContactsFake {
        social.profile("sofia", "Sofia", map: marinaMap, phone: "+351912345678")
        social.profile("joao", "João", map: marinaMap, phone: "+351913456789")
        return ContactsFake(contacts: [
            DeviceContact(id: "c1", givenName: "Sofia", familyName: "Reis", phones: ["912 345 678"]),
            DeviceContact(id: "c2", givenName: "João", familyName: "Lima", phones: ["913 456 789"])
        ])
    }

    private func quickAddNames(_ viewModel: FriendsViewModel) -> [String] {
        guard case let .suggestions(rows) = viewModel.uiModel.quickAdd else { return [] }
        return rows.map(\.name)
    }

    @Test func FRI_R08_add_leavesTheStrip_andWaitsAtTheEndOfTheList() async {
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel(contacts: sofiaAndJoaoContacts())
        await viewModel.load()
        #expect(quickAddNames(viewModel) == ["João Lima", "Sofia Reis"])
        await viewModel.add("sofia")
        #expect(quickAddNames(viewModel) == ["João Lima"])
        #expect(viewModel.uiModel.pending.map(\.name) == ["Sofia Reis"])
        #expect(viewModel.uiModel.pending.map(\.statusText) == ["ADDED"])
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
        #expect(social.requests.contains { $0.from == "elisa" && $0.to == "sofia" })
    }

    // MARK: FRI-R07c · Busca por handle

    /// Waits for the handle lookup, which starts once the typing stops.
    private func waitForHandleSearch(_ viewModel: FriendsViewModel) async {
        for _ in 0..<40 where viewModel.uiModel.handleSearchText?.hasPrefix("Looking") ?? false {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func FRI_R07c_handle_findsThePerson_andAddsThem() async {
        social.profile("sofia", "Sofia", map: marinaMap)
        _ = social.handles.claim("sofia", userID: "sofia")
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("@Sofia")
        #expect(viewModel.uiModel.handleSearchText == "Looking for @sofia…")
        await waitForHandleSearch(viewModel)
        let result = viewModel.uiModel.handleResult
        #expect(result?.name == "Sofia")
        #expect(result?.handleText == "@sofia")
        #expect(result?.isRequested == false)

        await viewModel.add("sofia")
        #expect(viewModel.uiModel.handleResult?.isRequested == true)
        #expect(social.requests.contains { $0.from == "elisa" && $0.to == "sofia" })
        viewModel.updateQuery("")
        #expect(viewModel.uiModel.pending.map(\.name) == ["Sofia"])
    }

    @Test func FRI_R07c_unknownHandle_saysNoOneGoesByIt() async {
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("@nobody")
        await waitForHandleSearch(viewModel)
        #expect(viewModel.uiModel.handleResult == nil)
        #expect(viewModel.uiModel.handleSearchText == "No one goes by @nobody on UVVA.")
    }

    @Test func FRI_R07c_withoutTheAt_onlyNamesAreSearched() async {
        social.profile("sofia", "Sofia", map: marinaMap)
        _ = social.handles.claim("sofia", userID: "sofia")
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("sofia")
        #expect(viewModel.uiModel.handleSearchText == nil)
        #expect(viewModel.uiModel.handleResult == nil)
    }

    @Test func FRI_R07c_friend_isFoundByTheirHandle_amongTheFriends() async {
        friends(of: "elisa", "Marina")
        social.state.withLock { $0.profiles["marina"]?.handle = "nina" }
        _ = social.handles.claim("nina", userID: "marina")
        let viewModel = makeViewModel()
        await viewModel.load()
        viewModel.updateQuery("@nina")
        await waitForHandleSearch(viewModel)
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
        #expect(viewModel.uiModel.handleResult == nil)
    }

    @Test func FRI_R08_requested_staysOutOfTheStripAfterARefresh() async {
        let contacts = sofiaAndJoaoContacts()
        social.request("elisa", "sofia")
        let viewModel = makeViewModel(contacts: contacts)
        await viewModel.load()
        #expect(quickAddNames(viewModel) == ["João Lima"])
        #expect(viewModel.uiModel.pending.map(\.name) == ["Sofia Reis"])
    }

    @Test func FRI_R08_add_failing_goesBackToTheStrip() async {
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        social.failWrites()
        await viewModel.add("sofia")
        #expect(quickAddNames(viewModel) == ["Sofia Reis"])
        #expect(viewModel.uiModel.pending.isEmpty)
    }

    @Test func D11_takingTheRequestBack_returnsToTheStrip() async {
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        await viewModel.add("sofia")
        await viewModel.cancelRequest("sofia")
        #expect(quickAddNames(viewModel) == ["Sofia Reis"])
        #expect(viewModel.uiModel.pending.isEmpty)
        #expect(social.requests.isEmpty)
    }

    @Test func FRI_R09_dismiss_removes_andIsNotSuggestedAgain() async {
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        await viewModel.dismissSuggestion("sofia")
        #expect(viewModel.uiModel.quickAdd == .noSuggestions)
        #expect(social.requests.isEmpty)
        await viewModel.reload()
        #expect(viewModel.uiModel.quickAdd == .noSuggestions)
    }

    // MARK: FRI-R07a · Acesso aos contatos

    @Test func FRI_R07a_neverAsked_offersToAsk_thenSuggests() async {
        social.profile("sofia", "Sofia", map: marinaMap, phone: "+351912345678")
        let contacts = ContactsFake(access: .notDetermined,
                                    contacts: [DeviceContact(id: "c1", givenName: "Sofia", familyName: "", phones: ["912345678"])])
        let viewModel = makeViewModel(contacts: contacts)
        await viewModel.load()
        #expect(viewModel.uiModel.quickAdd == .askAccess)
        await viewModel.askForContacts()
        guard case .suggestions = viewModel.uiModel.quickAdd else { Issue.record("no suggestions"); return }
    }

    // MARK: FRI-R06 · Add friends to compare maps

    @Test func FRI_R06_addFriends_withAccess_opensTheContacts() async {
        var opened = 0
        let viewModel = makeViewModel(contacts: ContactsFake(access: .granted), onAddFriends: { opened += 1 })
        await viewModel.load()
        await viewModel.addFriends()
        #expect(opened == 1)
    }

    @Test func FRI_R04a_addFromContacts_withFriends_opensTheContacts() async {
        friends(of: "elisa", "Marina")
        var opened = 0
        let viewModel = makeViewModel(contacts: ContactsFake(access: .granted), onAddFriends: { opened += 1 })
        await viewModel.load()
        await viewModel.addFriends()
        #expect(opened == 1)
    }

    @Test func FRI_R07b_withSuggestions_quickAddShows() async {
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        #expect(quickAddNames(viewModel) == ["Sofia Reis"])
        #expect(viewModel.uiModel.showsQuickAdd)
    }

    @Test func FRI_R07b_addingTheLastSuggestion_quickAddGoes() async {
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel(contacts: sofiaAndJoaoContacts())
        await viewModel.load()
        await viewModel.add("sofia")
        #expect(viewModel.uiModel.showsQuickAdd)
        await viewModel.add("joao")
        #expect(viewModel.uiModel.quickAdd == .noSuggestions)
        #expect(!viewModel.uiModel.showsQuickAdd)
        #expect(viewModel.uiModel.pending.map(\.name) == ["João Lima", "Sofia Reis"])
    }

    @Test func FRI_R07b_friends_butNobodyToAdd_noQuickAdd() async {
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel(contacts: ContactsFake(access: .granted))
        await viewModel.load()
        #expect(!viewModel.uiModel.showsQuickAdd)
    }

    @Test func FRI_R06_noFriends_quickAddOnlyWithSuggestions() async {
        let viewModel = makeViewModel(contacts: sofiaContact())
        await viewModel.load()
        #expect(viewModel.uiModel.showsQuickAdd)
        // Someone to add, but nobody in the list yet: the invite shows under Quick add.
        #expect(viewModel.uiModel.isEmpty)
        await viewModel.add("sofia")
        #expect(!viewModel.uiModel.showsQuickAdd)
        // Someone added, waiting at the end of the list: still not empty.
        #expect(!viewModel.uiModel.isEmpty)
    }

    @Test func FRI_R06_someoneAddedOrInvited_isNotEmpty() async {
        social.profile("rui", "Rui")
        social.request("elisa", "rui")
        let added = makeViewModel()
        await added.load()
        #expect(added.uiModel.friends.isEmpty)
        #expect(!added.uiModel.isEmpty)
    }

    @Test func FRI_R07a_noAccess_withFriends_quickAddAsks_withoutFriends_nothing() async {
        let empty = makeViewModel(contacts: ContactsFake(access: .notDetermined))
        await empty.load()
        #expect(!empty.uiModel.showsQuickAdd)
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel(contacts: ContactsFake(access: .notDetermined))
        await viewModel.load()
        #expect(viewModel.uiModel.quickAdd == .askAccess)
        #expect(viewModel.uiModel.showsQuickAdd)
    }

    @Test func FRI_R06_addFriends_neverAsked_asksFirst_thenOpens() async {
        var opened = 0
        let contacts = ContactsFake(access: .notDetermined)
        let viewModel = makeViewModel(contacts: contacts, onAddFriends: { opened += 1 })
        await viewModel.load()
        await viewModel.addFriends()
        #expect(contacts.access() == .granted)
        #expect(opened == 1)
    }

    // MARK: FRI-R07 · A busca nos contatos não segura a aba

    @Test func FRI_R07_contactsLookup_doesNotHoldTheTab() async {
        friends(of: "elisa", "Marina")
        social.profile("sofia", "Sofia", map: marinaMap, phone: "+351912345678")
        let gate = ContactsGate()
        let contacts = ContactsFake(contacts: [DeviceContact(id: "c1", givenName: "Sofia", familyName: "Reis",
                                                             phones: ["912 345 678"])], gate: gate)
        let viewModel = makeViewModel(contacts: contacts)
        let loading = Task { await viewModel.load() }
        #expect(await eventually { viewModel.uiModel.isReady })
        #expect(viewModel.uiModel.friends.map(\.name) == ["Marina"])
        // Nothing shows while the contacts are looked up: no placeholder to go away with nobody to suggest.
        #expect(!viewModel.uiModel.showsQuickAdd)
        gate.open()
        await loading.value
        #expect(quickAddNames(viewModel) == ["Sofia Reis"])
    }

    @Test func FRI_R07_noFriends_contactsLookup_showsTheInviteMeanwhile_andNothingElse() async {
        let gate = ContactsGate()
        let viewModel = makeViewModel(contacts: ContactsFake(gate: gate))
        let loading = Task { await viewModel.load() }
        #expect(await eventually { viewModel.uiModel.isReady })
        #expect(viewModel.uiModel.isEmpty)
        #expect(!viewModel.uiModel.showsQuickAdd)
        gate.open()
        await loading.value
        #expect(viewModel.uiModel.quickAdd == .noSuggestions)
        #expect(!viewModel.uiModel.showsQuickAdd)
    }

    @Test func FRI_R06_addFriends_opensTheContacts_withoutWaitingForQuickAdd() async {
        var opened = 0
        let gate = ContactsGate()
        let viewModel = makeViewModel(contacts: ContactsFake(access: .notDetermined, gate: gate),
                                      onAddFriends: { opened += 1 })
        await viewModel.load()
        await viewModel.addFriends()
        #expect(opened == 1)
        gate.open()
    }

    @Test func FRI_R07_accessGivenInTheSettings_looksUpAtTheNextVisit() async {
        friends(of: "elisa", "Marina")
        social.profile("sofia", "Sofia", map: marinaMap, phone: "+351912345678")
        let contacts = ContactsFake(access: .denied,
                                    contacts: [DeviceContact(id: "c1", givenName: "Sofia", familyName: "Reis",
                                                             phones: ["912 345 678"])])
        let viewModel = makeViewModel(contacts: contacts)
        await viewModel.load()
        #expect(viewModel.uiModel.quickAdd == .openSettings)
        contacts.state.withLock { $0.access = .granted }
        // Within the refresh interval: the friends are not read again, but the contacts are.
        await viewModel.load()
        #expect(await eventually { quickAddNames(viewModel) == ["Sofia Reis"] })
    }

    /// Lets the tasks under way run until the condition holds.
    private func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<1_000 {
            if condition() { return true }
            await Task.yield()
        }
        return condition()
    }

    @Test func FRI_R06_addFriends_refused_opensNothing() async {
        var opened = 0
        let viewModel = makeViewModel(contacts: ContactsFake(access: .notDetermined, grantOnRequest: false),
                                      onAddFriends: { opened += 1 })
        await viewModel.load()
        await viewModel.addFriends()
        #expect(opened == 0)
        #expect(viewModel.uiModel.quickAdd == .openSettings)
    }

    @Test func FRI_R07a_refused_offersTheSettings() async {
        let viewModel = makeViewModel(contacts: ContactsFake(access: .denied))
        await viewModel.load()
        #expect(viewModel.uiModel.quickAdd == .openSettings)
    }

    // MARK: D4 · Remoção pelo outro lado

    @Test func D4_friendWhoRemovedTheUser_goes_andTheUsersRequestIsDeleted() async {
        friends(of: "elisa", "Marina")
        let viewModel = makeViewModel()
        await viewModel.load()
        try? await social.deleteFriendRequest(from: "marina", to: "elisa")
        await viewModel.reload()
        #expect(viewModel.uiModel.friends.isEmpty)
        #expect(social.requests.isEmpty)
    }

    // MARK: Refresh

    @Test func load_readsThePublicDatabaseAtMostEveryInterval_reloadAlways() async {
        let viewModel = makeViewModel()
        await viewModel.load()
        friends(of: "elisa", "Marina")
        await viewModel.load()
        #expect(viewModel.uiModel.friends.isEmpty)
        await viewModel.reload()
        #expect(viewModel.uiModel.friends.map(\.id) == ["marina"])
    }
}
