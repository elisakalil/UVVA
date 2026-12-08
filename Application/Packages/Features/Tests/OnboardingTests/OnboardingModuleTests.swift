import Combine
import Core
import Foundation
import Testing
@testable import Onboarding

@MainActor
struct OnboardingModuleTests {
    let apple = AuthIdentity(provider: .apple, userID: "apple-1", givenName: "Elisa")
    let portugal = PhoneCountries.country(region: "PT")!

    private func makeModule(auth: AuthStub? = nil, profiles: ProfileRepositorySpy = ProfileRepositorySpy(),
                               map: PalateMap? = nil, social: SocialSpy = SocialSpy(), cloud: CloudStub = CloudStub(),
                               contacts: ContactsStub = ContactsStub(),
                               accountLookup: AccountLookupStub = AccountLookupStub(),
                               onFinish: @escaping (OnboardingResult) -> Void = { _ in }) async -> OnboardingModule {
        let module = OnboardingFactory(auth: auth ?? AuthStub(identity: apple), profiles: profiles,
                                            maps: MapRepositoryStub(map: map), social: social, cloud: cloud,
                                            accountLookup: accountLookup, contacts: contacts, homeCountry: portugal,
                                            restoreTimeout: .zero)
            .makeModule(onFinish: onFinish)
        await module.welcome.checkICloud()
        return module
    }

    private func type(_ digits: String, into module: OnboardingModule) {
        digits.forEach(module.phone.press)
    }

    /// The phone is required (ONB-R35): types a valid number and continues.
    private func enterPhone(into module: OnboardingModule) async {
        type("912345678", into: module)
        await module.phone.continueWithPhone()
    }

    // MARK: ONB-R29, R14a · Login

    @Test func ONB_R14a_newAccount_opensTheName_filledWithTheProviderName() async {
        let module = await makeModule()
        await module.welcome.signIn(with: .apple)
        #expect(module.coordinator.step == .name)
        #expect(module.name.uiModel.name == "Elisa")
        #expect(module.name.uiModel.isValid)
    }

    @Test func ONB_R29_google_signsInWithGoogle() async {
        let module = await makeModule()
        await module.welcome.signIn(with: .google)
        #expect(module.coordinator.step == .name)
        #expect(module.draft.identity?.provider == .google)
        #expect(module.name.uiModel.name == "Elisa")
    }

    @Test func D21_googleUnreachable_namesGoogle() async {
        let module = await makeModule(auth: AuthStub(identity: nil, fails: true))
        await module.welcome.signIn(with: .google)
        #expect(module.welcome.uiModel.notice == module.welcome.uiModel.googleUnreachableText)
    }

    @Test func ONB_R14a_providerWithoutName_opensTheNameEmpty() async {
        let module = await makeModule(auth: AuthStub(identity: AuthIdentity(provider: .apple, userID: "x", givenName: nil)))
        await module.welcome.signIn(with: .apple)
        #expect(module.name.uiModel.name.isEmpty)
        #expect(!module.name.uiModel.isValid)
    }

    @Test func ONB_R38_cancelledSheet_staysOnTheWelcomeWithoutMessage() async {
        let module = await makeModule(auth: AuthStub(identity: nil))
        await module.welcome.signIn(with: .apple)
        #expect(module.coordinator.step == .welcome)
        #expect(module.welcome.uiModel.notice == nil)
    }

    @Test func ONB_R38_networkFailure_showsANotice() async {
        let module = await makeModule(auth: AuthStub(identity: nil, fails: true))
        await module.welcome.signIn(with: .apple)
        #expect(module.coordinator.step == .welcome)
        #expect(module.welcome.uiModel.notice != nil)
    }

    @Test func iCloudRequired_withoutICloud_signInDoesNothing() async {
        let module = await makeModule(cloud: CloudStub(available: false))
        await module.welcome.signIn(with: .apple)
        #expect(module.welcome.uiModel.iCloudAvailable == false)
        #expect(module.coordinator.step == .welcome)
    }

    // MARK: ONB-R27 · Conta existente

    @Test func ONB_R27_existingAccountWithMap_endsWithItsMap() async {
        let existing = Profile(id: "u1", authProvider: .apple, authUserID: "apple-1", firstName: "Elisa", phone: nil)
        var result: OnboardingResult?
        let module = await makeModule(profiles: ProfileRepositorySpy(existing: [existing]),
                                            map: PalateMap([.acidity: 5])) { result = $0 }
        await module.welcome.signIn(with: .apple)
        #expect(result == .existingAccount(existing, hasMap: true))
    }

    // MARK: ONB-R27b · A conta é procurada direto no iCloud

    @Test func ONB_R27b_iCloudUnreachable_backToTheWelcome_withANotice() async {
        var result: OnboardingResult?
        let module = await makeModule(accountLookup: AccountLookupStub(fails: true)) { result = $0 }
        await module.welcome.signIn(with: .apple)
        #expect(module.coordinator.step == .welcome)
        #expect(module.welcome.uiModel.notice == module.welcome.uiModel.iCloudUnreachableText)
        #expect(module.draft.identity == nil)
        #expect(result == nil)
    }

    @Test func ONB_R27b_inICloudButNotOnThePhoneInTime_backToTheWelcome_neverTheSignUp() async {
        let profiles = ProfileRepositorySpy()
        let module = await makeModule(profiles: profiles,
                                      accountLookup: AccountLookupStub(account: CloudAccount(hasMap: true)))
        await module.welcome.signIn(with: .apple)
        #expect(module.coordinator.step == .welcome)
        #expect(module.welcome.uiModel.notice == module.welcome.uiModel.stillArrivingText)
        #expect(!module.welcome.uiModel.isRestoring)
        #expect(profiles.saved.isEmpty)
    }

    // MARK: ONB-R20 · Voltar ao Welcome pede o login de novo

    @Test func ONB_R20_backFromTheName_forgetsTheSignIn() async {
        let module = await makeModule()
        await module.welcome.signIn(with: .apple)
        module.coordinator.back()
        #expect(module.coordinator.step == .welcome)
        #expect(module.draft.identity == nil)
    }

    // MARK: ONB-R16 · Nome guardado sem espaços

    @Test func ONB_R16_continue_trimsTheName() async {
        let module = await makeModule()
        await module.welcome.signIn(with: .apple)
        module.name.updateName("  Elisa ")
        module.name.continueFromName()
        #expect(module.name.uiModel.name == "Elisa")
        #expect(module.coordinator.step == .phone)
    }

    // MARK: ONB-R35, R05 · Telefone

    @Test func ONB_R35_emptyPhone_cannotContinue_untilTheNumberIsComplete() async {
        let module = await makeModule()
        #expect(module.phone.uiModel.isEmpty)
        #expect(!module.phone.uiModel.canContinue)
        type("9", into: module)
        #expect(!module.phone.uiModel.isEmpty)
        #expect(!module.phone.uiModel.canContinue)
    }

    @Test func ONB_R04_phone_stopsAtTheLongestNumber() async {
        let module = await makeModule()
        type("9123456789", into: module)
        #expect(module.phone.uiModel.number == "912 345 678")
        #expect(module.phone.uiModel.canContinue)
    }

    // MARK: ONB-R07, R02a · A sessão começa no Telefone

    @Test func ONB_R07_continue_savesTheE164Phone_andPublishesTheKey() async throws {
        let profiles = ProfileRepositorySpy()
        let social = SocialSpy()
        let module = await makeModule(profiles: profiles, social: social)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        type("912345678", into: module)
        await module.phone.continueWithPhone()
        #expect(module.coordinator.step == .findFriends)
        let saved = try #require(profiles.saved.first)
        #expect(saved.phone == "+351912345678")
        #expect(saved.firstName == "Elisa")
        #expect(UUID(uuidString: saved.id) != nil)
        try await Task.sleep(for: .milliseconds(50))
        #expect(social.publishedPhones == ["+351912345678"])
    }

    @Test func ONB_R35_phoneIsRequired_continueWithoutAValidNumberDoesNothing() async {
        let profiles = ProfileRepositorySpy()
        let module = await makeModule(profiles: profiles)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        #expect(!module.phone.uiModel.canContinue)
        await module.phone.continueWithPhone()
        type("9123", into: module)
        await module.phone.continueWithPhone()
        #expect(module.coordinator.step == .phone)
        #expect(profiles.saved.isEmpty)
    }

    // MARK: ONB-R36a, R37 · Amigos

    @Test func ONB_R36a_contactsDenied_endsWithTheNewAccount() async {
        var result: OnboardingResult?
        let module = await makeModule(contacts: ContactsStub(granted: false)) { result = $0 }
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }
        guard case let .newAccount(profile) = result else { Issue.record("not finished"); return }
        #expect(profile.firstName == "Elisa")
    }

    @Test func ONB_R37_contacts_splitIntoOnUVVAAndToInvite_skippingAccountsWithoutMap() async {
        let contacts = [
            DeviceContact(id: "1", givenName: "Marina", familyName: "Alves", phones: ["912 000 001"]),
            DeviceContact(id: "2", givenName: "Rui", familyName: "Neves", phones: ["+351 912 000 002"]),
            DeviceContact(id: "3", givenName: "Ana", familyName: "Sequeira", phones: ["912 000 003"])
        ]
        let social = SocialSpy(accounts: [
            "+351912000001": PublicProfile(id: "m", firstName: "Marina", map: PalateMap([.acidity: 9]), hasMap: true),
            "+351912000002": PublicProfile(id: "r", firstName: "Rui", map: nil, hasMap: false)
        ])
        let module = await makeModule(social: social, contacts: ContactsStub(contacts: contacts))
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        // Starts loading, so the title, back, "Next" and the A–Z bar stay hidden until the lists arrive.
        #expect(module.contacts.uiModel.isLoading)
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }
        let model = module.contacts.uiModel
        #expect(!model.isLoading)
        #expect(model.onUVVA.map(\.name) == ["Marina Alves"])
        #expect(model.onUVVATitle == "1 of your contacts is on UVVA")
        #expect(model.title == "Contacts")
        #expect(model.toInvite.map(\.name) == ["Ana Sequeira"])
        #expect(model.onUVVA.first?.note?.hasPrefix("ACIDITY") == true)
    }

    @Test func ONB_R37_noContactOnUVVA_noTitle() async {
        let contacts = ContactsStub(contacts: [DeviceContact(id: "1", givenName: "Ana", familyName: "", phones: ["912000003"])])
        let module = await makeModule(contacts: contacts)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }
        let model = module.contacts.uiModel
        #expect(model.onUVVA.isEmpty)
        #expect(model.title == nil)
        #expect(model.toInvite.map(\.name) == ["Ana"])
    }

    @Test func ONB_R37_search_narrowsBothLists_ignoringCaseAndAccents() async {
        let contacts = [
            DeviceContact(id: "1", givenName: "Marina", familyName: "Alves", phones: ["912 000 001"]),
            DeviceContact(id: "2", givenName: "José", familyName: "Neves", phones: ["912 000 002"]),
            DeviceContact(id: "3", givenName: "Ana", familyName: "Sequeira", phones: ["912 000 003"])
        ]
        let social = SocialSpy(accounts: [
            "+351912000001": PublicProfile(id: "m", firstName: "Marina", map: PalateMap([.acidity: 9]), hasMap: true)
        ])
        let module = await makeModule(social: social, contacts: ContactsStub(contacts: contacts))
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }

        module.contacts.updateQuery("jose")
        #expect(module.contacts.uiModel.onUVVA.isEmpty)
        #expect(module.contacts.uiModel.toInvite.map(\.name) == ["José Neves"])
        #expect(module.contacts.uiModel.title == "Contacts")

        module.contacts.updateQuery("jsoe")
        #expect(module.contacts.uiModel.toInvite.map(\.name) == ["José Neves"])
        #expect(module.contacts.uiModel.isApproximate)

        module.contacts.updateQuery("zz")
        #expect(!module.contacts.uiModel.noResults)
        #expect(module.contacts.uiModel.isApproximate)
        #expect(module.contacts.uiModel.onUVVA.count + module.contacts.uiModel.toInvite.count == 3)

        module.contacts.updateQuery("")
        #expect(module.contacts.uiModel.onUVVA.count == 1)
        #expect(module.contacts.uiModel.toInvite.count == 2)
        #expect(!module.contacts.uiModel.noResults)
    }

    @Test func ONB_R37_add_sendsAFriendRequest_andSaysRequested() async {
        let social = SocialSpy(accounts: [
            "+351912000001": PublicProfile(id: "m", firstName: "Marina", map: PalateMap([:]), hasMap: true)
        ])
        let contacts = ContactsStub(contacts: [DeviceContact(id: "1", givenName: "Marina", familyName: "", phones: ["912000001"])])
        let module = await makeModule(social: social, contacts: contacts)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }
        await module.contacts.add("1")
        #expect(module.contacts.uiModel.onUVVA.first?.state == .requested)
        #expect(social.requests.count == 1)
        #expect(social.requests.first?.hasSuffix("->m") == true)
    }

    @Test func ONB_R37_invite_saysInvited() async {
        let contacts = ContactsStub(contacts: [DeviceContact(id: "3", givenName: "Ana", familyName: "", phones: ["912000003"])])
        let module = await makeModule(contacts: contacts)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }
        module.contacts.markInvited("3")
        #expect(module.contacts.uiModel.toInvite.first?.state == .invited)
        #expect(module.contacts.uiModel.inviteLink?.absoluteString.hasPrefix("https://uvva.app/invite/") == true)
    }

    @Test func ONB_R37a_invite_goesByTextToTheContactsNumber_withTheLink() async {
        let contacts = ContactsStub(contacts: [DeviceContact(id: "3", givenName: "Ana", familyName: "",
                                                             phones: ["912 000 003", "213 000 003"])])
        let module = await makeModule(contacts: contacts)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        if module.coordinator.step == .contacts { await module.contacts.loadContacts() }
        let model = module.contacts.uiModel
        #expect(model.toInvite.first?.phone == "912 000 003")
        // No map yet in the Onboarding: the welcome message, then the link.
        #expect(model.inviteMap == nil)
        #expect(model.inviteText.hasPrefix("Map your taste in wine with me on UVVA. https://uvva.app/invite/"))
    }

    @Test func accountSaveFailure_keepsPhoneAndDraftWithoutPublishing() async {
        let profiles = ProfileRepositorySpy(failsToSave: true)
        let social = SocialSpy()
        let module = await makeModule(profiles: profiles, social: social)
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)

        #expect(module.coordinator.step == .phone)
        #expect(module.phone.uiModel.notice != nil)
        #expect(!module.phone.uiModel.isSaving)
        #expect(module.draft.profile == nil)
        #expect(module.draft.name == "Elisa")
        #expect(profiles.saved.isEmpty)
        #expect(social.publishedPhones.isEmpty)
    }

    @Test func backFromPhone_preservesNameAndNumber() async {
        let module = await makeModule()
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        type("912345678", into: module)
        module.phone.back()
        #expect(module.coordinator.step == .name)
        #expect(module.name.uiModel.name == "Elisa")
        module.name.continueFromName()
        #expect(module.phone.phoneE164 == "+351912345678")
    }

    @Test func finishingContacts_deliversTheResultOnce() async {
        var results: [OnboardingResult] = []
        let module = await makeModule { results.append($0) }
        await module.welcome.signIn(with: .apple)
        module.name.continueFromName()
        await enterPhone(into: module)
        await module.findFriends.findFriends()
        module.contacts.finishContacts()
        module.contacts.finishContacts()
        #expect(module.coordinator.step == .done)
        #expect(results.count == 1)
    }


    @Test func nameUIModel_publishesProviderNameAndUserEdits() async {
        let module = await makeModule()
        var names: [String] = []
        let subscription = module.name.$uiModel.sink { names.append($0.name) }
        defer { subscription.cancel() }
        await module.welcome.signIn(with: .apple)
        #expect(names.last == "Elisa")
        module.name.updateName(" Lisa ")
        #expect(module.draft.name == " Lisa ")
        #expect(names.last == " Lisa ")
        module.name.continueFromName()
        #expect(names.last == "Lisa")
        #expect(module.draft.name == "Lisa")
    }

}
