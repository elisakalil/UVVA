import Core
import Foundation
import Synchronization

struct ProfilesStub: ProfileRepository {
    var profile: Profile? = Profile(id: "elisa", authProvider: .apple, authUserID: "apple", firstName: "Elisa", phone: nil)
    func currentProfile() async throws -> Profile? { profile }
    func profile(authUserID: String, waitingUpTo timeout: Duration) async throws -> Profile? { profile }
    func save(_ profile: Profile) async throws {}
    func saveHandle(_ handle: String?) async throws {}
    func markTourSeen(_ tour: String) async throws {}
    func deleteAccount() async throws {}
}

struct MapStub: PalateMapRepository {
    var map: PalateMap? = PalateMap([.acidity: 7, .fruit: 6])
    func currentMap() async throws -> PalateMap? { map }
    func saveQuizMap(_ map: PalateMap, at date: Date) async throws {}
    func history() async throws -> [MapChange] { [] }
    func saveRatedMap(_ map: PalateMap, wineKey: String, verdict: Verdict, at date: Date) async throws {}
}

/// The public database in memory: requests and profiles, like CloudKit keeps them.
final class SocialFake: SocialService {
    struct State {
        var requests: [FriendRequestRecord] = []
        var profiles: [String: PublicProfile] = [:]
        var phones: [String: String] = [:]
        var failsWriting = false
    }
    let state = Mutex(State())

    func profile(_ id: String, _ name: String, map: PalateMap? = PalateMap([.acidity: 7, .fruit: 6]), phone: String? = nil,
                 liked: LikedOrigins = LikedOrigins(), photo: Data? = nil) {
        state.withLock {
            $0.profiles[id] = PublicProfile(id: id, firstName: name, map: map, hasMap: map != nil, liked: liked,
                                            photo: photo)
            if let phone { $0.phones[phone] = id }
        }
    }

    func request(_ from: String, _ to: String, at date: Date = Date(timeIntervalSince1970: 0)) {
        state.withLock { $0.requests.append(FriendRequestRecord(from: from, to: to, createdAt: date)) }
    }

    var requests: [FriendRequestRecord] { state.withLock { $0.requests } }
    func failWrites() { state.withLock { $0.failsWriting = true } }

    func publishContactKey(phone: String, userID: String) async throws -> Bool { true }
    func accounts(forPhones phones: [String]) async throws -> [String: PublicProfile] {
        state.withLock { state in
            Dictionary(uniqueKeysWithValues: phones.compactMap { phone in
                state.phones[phone].flatMap { state.profiles[$0] }.map { (phone, $0) }
            })
        }
    }
    func sendFriendRequest(from: String, to: String) async throws {
        try state.withLock {
            if $0.failsWriting { throw URLError(.notConnectedToInternet) }
            if !$0.requests.contains(where: { $0.from == from && $0.to == to }) {
                $0.requests.append(FriendRequestRecord(from: from, to: to, createdAt: .now))
            }
        }
    }
    func friendRequests(to userID: String) async throws -> [FriendRequestRecord] { requests.filter { $0.to == userID } }
    func friendRequests(from userID: String) async throws -> [FriendRequestRecord] { requests.filter { $0.from == userID } }
    func deleteFriendRequest(from: String, to: String) async throws {
        try state.withLock {
            if $0.failsWriting { throw URLError(.notConnectedToInternet) }
            $0.requests.removeAll { $0.from == from && $0.to == to }
        }
    }
    func profiles(ids: [String]) async throws -> [String: PublicProfile] {
        state.withLock { $0.profiles.filter { ids.contains($0.key) } }
    }
    func publish(_ profile: PublicProfile) async throws {}
    func removeContactKey(phone: String) async throws {}
    let handles = HandleBook()
    func claimHandle(_ handle: String, userID: String) async throws -> Bool { handles.claim(handle, userID: userID) }
    func releaseHandle(_ handle: String, userID: String) async throws { handles.release(handle, userID: userID) }
    func account(forHandle handle: String) async throws -> PublicProfile? {
        guard let id = handles.holder(of: handle) else { return nil }
        return state.withLock { $0.profiles[id] }
    }
    func removeHandles(of userID: String, releasedBefore date: Date) async throws {
        handles.remove(of: userID, releasedBefore: date)
    }
    func deleteAccount(userID: String, phone: String?) async throws {}
}

final class FriendsRepositoryFake: FriendsRepository {
    struct State {
        var friends: [Friend] = []
        var declined: Set<String> = []
        var dismissed: Set<String> = []
        var lastTable: [String]?
        var invites: [InvitedContact] = []
        var saved: [SavedTable] = []
        var pinned: String?
    }
    let state = Mutex(State())

    func friends() async throws -> [Friend] { state.withLock { $0.friends } }
    func replaceFriends(_ friends: [Friend]) async throws { state.withLock { $0.friends = friends } }
    func declinedRequests() async throws -> Set<String> { state.withLock { $0.declined } }
    func decline(_ userID: String) async throws { state.withLock { _ = $0.declined.insert(userID) } }
    func dismissedSuggestions() async throws -> Set<String> { state.withLock { $0.dismissed } }
    func dismissSuggestion(_ userID: String) async throws { state.withLock { _ = $0.dismissed.insert(userID) } }
    func lastTable() async throws -> [String]? { state.withLock { $0.lastTable } }
    func saveLastTable(_ friendIDs: [String]) async throws { state.withLock { $0.lastTable = friendIDs } }
    func pinnedFriend() async throws -> String? { state.withLock { $0.pinned } }
    func pinFriend(_ friendID: String?) async throws { state.withLock { $0.pinned = friendID } }
    func invitedContacts() async throws -> [InvitedContact] { state.withLock { $0.invites } }
    func saveInvite(_ invite: InvitedContact) async throws {
        state.withLock { $0.invites.removeAll { $0.id == invite.id }; $0.invites.append(invite) }
    }
    func removeInvites(_ contactIDs: Set<String>) async throws {
        state.withLock { $0.invites.removeAll { contactIDs.contains($0.id) } }
    }
    func savedTables() async throws -> [SavedTable] { state.withLock { $0.saved.sorted { $0.savedAt > $1.savedAt } } }
    func saveTable(_ table: SavedTable) async throws {
        state.withLock { $0.saved.removeAll { $0.id == table.id }; $0.saved.append(table) }
    }
    func deleteTable(_ id: String) async throws { state.withLock { $0.saved.removeAll { $0.id == id } } }
}

final class ContactsFake: ContactsProviding {
    let state: Mutex<(access: ContactsAccess, grantOnRequest: Bool, contacts: [DeviceContact])>
    let gate: ContactsGate?

    init(access: ContactsAccess = .granted, grantOnRequest: Bool = true, contacts: [DeviceContact] = [],
         gate: ContactsGate? = nil) {
        state = Mutex((access, grantOnRequest, contacts))
        self.gate = gate
    }

    func access() -> ContactsAccess { state.withLock { $0.access } }
    func requestAccess() async -> Bool {
        state.withLock {
            if $0.access == .notDetermined { $0.access = $0.grantOnRequest ? .granted : .denied }
            return $0.access == .granted
        }
    }
    func fetch() async throws -> [DeviceContact] {
        await gate?.wait()
        return state.withLock { $0.contacts }
    }
}

/// Holds the address book until opened, as a long one, read on a slow phone, would.
final class ContactsGate: Sendable {
    private struct State {
        var isOpen = false
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())

    func wait() async {
        await withCheckedContinuation { continuation in
            let resumesNow = state.withLock { state in
                if state.isOpen { return true }
                state.waiting.append(continuation)
                return false
            }
            if resumesNow { continuation.resume() }
        }
    }

    func open() {
        let waiting = state.withLock { state in
            state.isOpen = true
            defer { state.waiting = [] }
            return state.waiting
        }
        waiting.forEach { $0.resume() }
    }
}

/// One wine and one dish per course, so every table has three bottles.
struct CatalogStub: CatalogRepository {
    static let wines = [
        Wine(id: "white", name: "Alvarinho", producer: "Soalheiro", type: "White", origin: "", profile: PalateMap([.acidity: 8, .fruit: 6])),
        Wine(id: "red", name: "Chianti", producer: "Isole e Olena", type: "Red", origin: "", profile: PalateMap([.acidity: 6, .fruit: 7])),
        Wine(id: "port", name: "Tawny", producer: "Graham's", type: "Fortified", origin: "", profile: PalateMap([.sweetness: 8, .fruit: 7]))
    ]
    static let recipes = [
        Recipe(id: "sardines", title: "Grilled sardines", why: "", course: "starter", wineTypes: ["White"], profile: PalateMap([.acidity: 7])),
        Recipe(id: "risotto", title: "Mushroom risotto", why: "", course: "main", wineTypes: ["Red"], profile: PalateMap([.fruit: 6])),
        Recipe(id: "nata", title: "Pastel de nata", why: "", course: "dessert", wineTypes: ["Fortified"], profile: PalateMap([.sweetness: 7]))
    ]
    var extraWines: [Wine] = []
    func winesClosest(to map: PalateMap, limit: Int) async throws -> [Wine] { Self.wines + extraWines }
    func recipes() async throws -> [Recipe] { Self.recipes }
    func firstPathModule() async throws -> CourseSummary? { nil }
}

/// The public database's wines sent, in memory (FRI-R11b, R11c).
final class SharingFake: WineSharingService {
    struct State {
        var records: [SharedWineRecord] = []
        var failsSending = false
        /// The friends a wine does not reach.
        var failsSendingTo: Set<String> = []
        var subscribed: [String] = []
    }
    let state = Mutex(State())

    var records: [SharedWineRecord] { state.withLock { $0.records } }
    func failSending() { state.withLock { $0.failsSending = true } }
    func failSending(to friendIDs: Set<String>) { state.withLock { $0.failsSendingTo = friendIDs } }

    func sent(_ wine: Wine, from: String, fromName: String, to: String, at date: Date = .now, withSnapshot: Bool = true) {
        state.withLock {
            $0.records.append(SharedWineRecord(id: "\(from)-\(to)-\(wine.id)", from: from, fromName: fromName, to: to,
                                               wineID: wine.id, wineName: wine.name, sentAt: date,
                                               snapshot: withSnapshot ? SharedWineSnapshot(wine) : nil))
        }
    }

    func sendWine(_ wine: Wine, from userID: String, fromName: String, to friendID: String) async throws {
        if state.withLock({ $0.failsSending || $0.failsSendingTo.contains(friendID) }) {
            throw URLError(.notConnectedToInternet)
        }
        sent(wine, from: userID, fromName: fromName, to: friendID)
    }

    func sharedWines(to userID: String) async throws -> [SharedWineRecord] {
        state.withLock { $0.records.filter { $0.to == userID }.sorted { $0.sentAt > $1.sentAt } }
    }

    func sharedWine(id: String) async throws -> SharedWineRecord? { state.withLock { $0.records.first { $0.id == id } } }

    func subscribeToSharedWines(userID: String) async throws { state.withLock { $0.subscribed.append(userID) } }
}

/// The catalog's wines by key, for the wines received.
struct WineLookupStub: WineLookup {
    var known: [Wine] = CatalogStub.wines
    func wines(keys: Set<String>) async throws -> [String: Wine] {
        Dictionary(uniqueKeysWithValues: known.filter { keys.contains($0.id) }.map { ($0.id, $0) })
    }
}

/// The model on the phone (FRI-R15a): writes what `write` says for each course, nil where it can't.
struct ExplainerFake: PairingExplaining {
    var write: @Sendable (PairingBrief) -> String?
    func explain(_ pairings: [PairingBrief]) async -> [String?] { pairings.map(write) }
}

/// Handles in memory, as `CloudKitSocialService` keeps them: the first account to claim one holds it; one let go
/// stays with its owner, unlisted, until removed.
final class HandleBook: Sendable {
    struct Entry: Equatable { var userID: String; var releasedAt: Date? }
    let entries = Mutex<[String: Entry]>([:])

    func claim(_ handle: String, userID: String) -> Bool {
        entries.withLock { entries in
            if let entry = entries[handle] {
                guard entry.userID == userID else { return false }
                entries[handle]?.releasedAt = nil
                return true
            }
            entries[handle] = Entry(userID: userID)
            return true
        }
    }
    func release(_ handle: String, userID: String, at date: Date = .now) {
        entries.withLock { if $0[handle]?.userID == userID, $0[handle]?.releasedAt == nil { $0[handle]?.releasedAt = date } }
    }
    func holder(of handle: String) -> String? {
        entries.withLock { entry in entry[handle].flatMap { $0.releasedAt == nil ? $0.userID : nil } }
    }
    func remove(of userID: String, releasedBefore date: Date) {
        entries.withLock { $0 = $0.filter { !($0.value.userID == userID && ($0.value.releasedAt.map { $0 < date } ?? false)) } }
    }
}
