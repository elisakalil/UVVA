import Foundation
import Synchronization
import Testing
@testable import Core

// MARK: YOU-R14b · Regras

struct HandleTests {
    @Test func normalized_dropsTheAt_theCase_andTheAccents() {
        #expect(Handle.normalized("  @Élisa.Kalil ") == "elisa.kalil")
        #expect(Handle.normalized("@@joão_") == "joao_")
    }

    @Test func problem_followsTheRules() {
        #expect(Handle.problem(with: "elisa") == nil)
        #expect(Handle.problem(with: "el") == .tooShort)
        #expect(Handle.problem(with: String(repeating: "a", count: 21)) == .tooLong)
        #expect(Handle.problem(with: "elisa kalil") == .invalidCharacters)
        #expect(Handle.problem(with: ".elisa") == .invalidCharacters)
        #expect(Handle.problem(with: "elisa.") == .invalidCharacters)
        #expect(Handle.problem(with: "eli..sa") == .invalidCharacters)
        #expect(Handle.problem(with: "Elisa") == .invalidCharacters)
        #expect(Handle.problem(with: "uvva") == .reserved)
        #expect(Handle.problem(with: "elisa_k.2") == nil)
    }

    @Test func suggestions_firstName_thenFullName_thenNumbers() {
        #expect(Handle.suggestions(for: "Élisa Kalil", numbers: [27, 4410])
                == ["elisa", "elisa.kalil", "elisakalil", "elisa27", "elisa4410"])
    }

    @Test func suggestions_forAShortName_onlyNumbered() {
        #expect(Handle.suggestions(for: "Bo", numbers: [12]) == ["bo12"])
    }

    @Test func suggestions_forANameWithoutLetters_fallBackToUVVA() {
        #expect(Handle.suggestions(for: "🍷", numbers: [12]) == ["uvva12"])
    }

    @Test func suggestions_leaveRoomForTheNumbers() {
        let long = Handle.suggestions(for: "Maximiliano Alessandro", numbers: [1234])
        #expect(long.allSatisfy { $0.count <= Handle.maxLength })
        #expect(long.last == "maximiliano1234")
    }
}

// MARK: YOU-R14b · Reservar, trocar, libertar

struct HandleRegistryTests {
    let elisa = Profile(id: "elisa-id", authProvider: .apple, authUserID: "a", firstName: "Elisa Kalil", phone: nil)

    @Test func ensure_takesTheFirstFreeSuggestion_andKeepsIt() async throws {
        let social = HandleSocial()
        _ = await social.claimHandle("elisa", userID: "someone-else")
        let profiles = ProfileBox(elisa)
        let registry = HandleRegistry(social: social, profiles: profiles)
        #expect(try await registry.ensureHandle(numbers: [27]) == "elisa.kalil")
        #expect(profiles.profile?.handle == "elisa.kalil")
        #expect(await social.holder(of: "elisa.kalil") == "elisa-id")
    }

    @Test func ensure_withAHandle_triesNothing() async throws {
        var withHandle = elisa
        withHandle.handle = "elisa"
        let social = HandleSocial()
        #expect(try await HandleRegistry(social: social, profiles: ProfileBox(withHandle)).ensureHandle() == "elisa")
        #expect(await social.claims == 0)
    }

    @Test func change_reservesTheNew_thenLetsTheOldGo() async throws {
        var withHandle = elisa
        withHandle.handle = "elisa"
        let social = HandleSocial()
        _ = await social.claimHandle("elisa", userID: "elisa-id")
        let profiles = ProfileBox(withHandle)
        #expect(try await HandleRegistry(social: social, profiles: profiles).change(to: "@Elisa.Wine") == "elisa.wine")
        #expect(profiles.profile?.handle == "elisa.wine")
        #expect(await social.holder(of: "elisa.wine") == "elisa-id")
        // Let go: nobody finds her by it, and nobody else can take it yet.
        #expect(await social.holder(of: "elisa") == nil)
        #expect(await social.claimHandle("elisa", userID: "someone-else") == false)
    }

    @Test func change_toAHandleTaken_keepsTheOld() async throws {
        var withHandle = elisa
        withHandle.handle = "elisa"
        let social = HandleSocial()
        _ = await social.claimHandle("marina", userID: "marina-id")
        let profiles = ProfileBox(withHandle)
        await #expect(throws: HandleRegistry.ChangeError.taken) {
            try await HandleRegistry(social: social, profiles: profiles).change(to: "marina")
        }
        #expect(profiles.profile?.handle == "elisa")
    }

    @Test func change_toAnInvalidHandle_saysWhy() async throws {
        await #expect(throws: HandleRegistry.ChangeError.invalid(.tooShort)) {
            try await HandleRegistry(social: HandleSocial(), profiles: ProfileBox(elisa)).change(to: "@el")
        }
    }

    @Test func letGoHandle_comesBackToItsOwner() async throws {
        var withHandle = elisa
        withHandle.handle = "elisa.wine"
        let social = HandleSocial()
        _ = await social.claimHandle("elisa", userID: "elisa-id")
        await social.releaseHandle("elisa", userID: "elisa-id")
        let profiles = ProfileBox(withHandle)
        #expect(try await HandleRegistry(social: social, profiles: profiles).change(to: "elisa") == "elisa")
        #expect(await social.holder(of: "elisa") == "elisa-id")
    }

    @Test func freeExpired_removesOnlyWhatWasLetGoLongEnoughAgo() async throws {
        let social = HandleSocial()
        let now = Date(timeIntervalSince1970: 100 * 86_400)
        _ = await social.claimHandle("old", userID: "elisa-id")
        _ = await social.claimHandle("recent", userID: "elisa-id")
        await social.release("old", at: now.addingTimeInterval(-31 * 86_400))
        await social.release("recent", at: now.addingTimeInterval(-2 * 86_400))
        try await HandleRegistry(social: social, profiles: ProfileBox(elisa)).freeExpiredHandles(now: now)
        #expect(await social.claimHandle("old", userID: "someone-else"))
        #expect(await social.claimHandle("recent", userID: "someone-else") == false)
    }
}

private final class ProfileBox: ProfileRepository {
    private let stored: Mutex<Profile?>
    init(_ profile: Profile?) { stored = Mutex(profile) }
    var profile: Profile? { stored.withLock { $0 } }
    func currentProfile() async throws -> Profile? { profile }
    func profile(authUserID: String, waitingUpTo timeout: Duration) async throws -> Profile? { profile }
    func save(_ profile: Profile) async throws { stored.withLock { $0 = profile } }
    func saveHandle(_ handle: String?) async throws { stored.withLock { $0?.handle = handle } }
    func markTourSeen(_ tour: String) async throws {}
    func deleteAccount() async throws {}
}

private actor HandleSocial: SocialService {
    private var entries: [String: (userID: String, releasedAt: Date?)] = [:]
    private(set) var claims = 0

    func holder(of handle: String) -> String? {
        entries[handle].flatMap { $0.releasedAt == nil ? $0.userID : nil }
    }
    func release(_ handle: String, at date: Date) { entries[handle]?.releasedAt = date }

    func claimHandle(_ handle: String, userID: String) -> Bool {
        claims += 1
        if let entry = entries[handle] {
            guard entry.userID == userID else { return false }
            entries[handle]?.releasedAt = nil
            return true
        }
        entries[handle] = (userID, nil)
        return true
    }
    func releaseHandle(_ handle: String, userID: String) {
        if entries[handle]?.userID == userID, entries[handle]?.releasedAt == nil { entries[handle]?.releasedAt = .now }
    }
    func account(forHandle handle: String) async throws -> PublicProfile? { nil }
    func removeHandles(of userID: String, releasedBefore date: Date) {
        entries = entries.filter { !($0.value.userID == userID && ($0.value.releasedAt.map { $0 < date } ?? false)) }
    }

    func publishContactKey(phone: String, userID: String) async throws -> Bool { true }
    func accounts(forPhones phones: [String]) async throws -> [String: PublicProfile] { [:] }
    func sendFriendRequest(from: String, to: String) async throws {}
    func friendRequests(to userID: String) async throws -> [FriendRequestRecord] { [] }
    func friendRequests(from userID: String) async throws -> [FriendRequestRecord] { [] }
    func deleteFriendRequest(from: String, to: String) async throws {}
    func profiles(ids: [String]) async throws -> [String: PublicProfile] { [:] }
    func publish(_ profile: PublicProfile) async throws {}
    func removeContactKey(phone: String) async throws {}
    func deleteAccount(userID: String, phone: String?) async throws {}
}
