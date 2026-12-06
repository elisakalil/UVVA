import Core
import Foundation
import Synchronization

final class ProfilesSpy: ProfileRepository {
    private let state: Mutex<(profile: Profile?, deleted: Bool)>
    let failsSaving: Bool
    init(_ profile: Profile?, failsSaving: Bool = false) {
        state = Mutex((profile, false))
        self.failsSaving = failsSaving
    }
    var profile: Profile? { state.withLock { $0.profile } }
    var deleted: Bool { state.withLock { $0.deleted } }
    func currentProfile() async throws -> Profile? { profile }
    func profile(authUserID: String, waitingUpTo timeout: Duration) async throws -> Profile? { profile }
    func save(_ profile: Profile) async throws {
        if failsSaving { throw URLError(.cannotWriteToFile) }
        // As the store: the handle is left as it is (only `saveHandle` writes it).
        state.withLock { state in
            var saved = profile
            saved.handle = state.profile?.handle
            state.profile = saved
        }
    }
    func saveHandle(_ handle: String?) async throws { state.withLock { $0.profile?.handle = handle } }
    func markTourSeen(_ tour: String) async throws {}
    func deleteAccount() async throws { state.withLock { $0 = (nil, true) } }
}

struct MapsStub: PalateMapRepository {
    var history: [MapChange]
    func currentMap() async throws -> PalateMap? { history.last.map { PalateMap($0.values) } }
    func saveQuizMap(_ map: PalateMap, at date: Date) async throws {}
    func history() async throws -> [MapChange] { history }
    func saveRatedMap(_ map: PalateMap, wineKey: String, verdict: Verdict, at date: Date) async throws {}
}

struct CatalogStub: CatalogRepository {
    func winesClosest(to map: PalateMap, limit: Int) async throws -> [Wine] { [] }
    func recipes() async throws -> [Recipe] { [] }
    func firstPathModule() async throws -> CourseSummary? {
        CourseSummary(id: "path-01", title: "What Wine Is", lessonCount: 5, minutes: 15)
    }
}

final class SocialSpy: SocialService {
    private let log = Mutex<[String]>([])
    let failsDeleting: Bool
    init(failsDeleting: Bool = false) { self.failsDeleting = failsDeleting }
    var calls: [String] { log.withLock { $0 } }
    func publishContactKey(phone: String, userID: String) async throws -> Bool { log.withLock { $0.append("key+\(phone)") }; return true }
    func accounts(forPhones phones: [String]) async throws -> [String: PublicProfile] { [:] }
    func sendFriendRequest(from: String, to: String) async throws {}
    func friendRequests(to userID: String) async throws -> [FriendRequestRecord] { [] }
    func friendRequests(from userID: String) async throws -> [FriendRequestRecord] { [] }
    func deleteFriendRequest(from: String, to: String) async throws {}
    func profiles(ids: [String]) async throws -> [String: PublicProfile] { [:] }
    func publish(_ profile: PublicProfile) async throws {
        log.withLock { $0.append("publish map:\(profile.map != nil)") }
        published.withLock { $0.append(profile) }
    }
    private let published = Mutex<[PublicProfile]>([])
    var lastPublished: PublicProfile? { published.withLock { $0.last } }
    func removeContactKey(phone: String) async throws { log.withLock { $0.append("key-\(phone)") } }
    let handles = HandleBook()
    func claimHandle(_ handle: String, userID: String) async throws -> Bool { handles.claim(handle, userID: userID) }
    func releaseHandle(_ handle: String, userID: String) async throws { handles.release(handle, userID: userID) }
    func account(forHandle handle: String) async throws -> PublicProfile? { nil }
    func removeHandles(of userID: String, releasedBefore date: Date) async throws {
        handles.remove(of: userID, releasedBefore: date)
    }
    func deleteAccount(userID: String, phone: String?) async throws {
        if failsDeleting { throw URLError(.notConnectedToInternet) }
        log.withLock { $0.append("delete \(userID)") }
    }
}

final class RemindersSpy: ReminderRepository, ReminderScheduling {
    private let state = Mutex<(saved: Reminder?, scheduled: [Reminder?], asked: Int)>((nil, [], 0))
    let failsSaving: Bool
    init(failsSaving: Bool = false) { self.failsSaving = failsSaving }
    var scheduled: [Reminder?] { state.withLock { $0.scheduled } }
    var permissionRequests: Int { state.withLock { $0.asked } }
    func reminder() async throws -> Reminder? { state.withLock { $0.saved } }
    func save(_ reminder: Reminder?) async throws {
        if failsSaving { throw URLError(.cannotWriteToFile) }
        state.withLock { $0.saved = reminder }
    }
    func requestPermission() async -> Bool { state.withLock { $0.asked += 1 }; return true }
    func schedule(_ reminder: Reminder?) async { state.withLock { $0.scheduled.append(reminder) } }
}

struct CoursesStub: CourseCatalog {
    var catalog: [Course] = []
    func courses(_ kind: CourseKind) async throws -> [Course] { catalog.filter { $0.kind == kind } }
    func course(id: String) async throws -> Course? {
        Course(id: id, kind: CourseKind(courseID: id) ?? .path, order: 1, title: "Tannat", about: "", lessons: [])
    }
    func lesson(id: String) async throws -> Lesson? { nil }
}

struct LearningStub: LearningRepository {
    func snapshot(for courses: [Course]) async throws -> LearningSnapshot { testSnapshot(courses, lessons: try await progress()) }
    func save(_ progress: LessonProgress, in course: Course) async throws { try await save(progress) }

    var lessons: [LessonProgress] = []
    var earned: [Certificate] = []
    func progress() async throws -> [String: LessonProgress] {
        Dictionary(uniqueKeysWithValues: lessons.map { ($0.lessonID, $0) })
    }
    func save(_ progress: LessonProgress) async throws {}
    func certificates() async throws -> [Certificate] { earned }
    func addCertificate(_ certificate: Certificate) async throws {}
}

struct CellarStub: CellarRepository {
    var stored: [CellarEntry] = []
    func entries() async throws -> [CellarEntry] { stored }
    func wineKeys() async throws -> Set<String> { Set(stored.map(\.id)) }
    func addWantToTry(_ wine: Wine) async throws {}
    func tastedWineKeys() async throws -> Set<String> { Set(stored.filter { $0.verdict != nil }.map(\.id)) }
    func addTasted(_ wine: Wine, verdict: Verdict) async throws {}
    func save(_ draft: NewNoteDraft) async throws -> CellarEntry? { nil }
    func update(_ wineKey: String, verdict: Verdict?, score: Int?, note: String?) async throws {}
    func delete(_ wineKey: String) async throws {}
}

/// The tables kept with "Save for later" (FRI-R15b); nothing else of the friends is read on You.
struct SavedTablesStub: FriendsRepository {
    var saved: [SavedTable] = []
    var pinned: String?
    func friends() async throws -> [Friend] { [] }
    func replaceFriends(_ friends: [Friend]) async throws {}
    func declinedRequests() async throws -> Set<String> { [] }
    func decline(_ userID: String) async throws {}
    func dismissedSuggestions() async throws -> Set<String> { [] }
    func dismissSuggestion(_ userID: String) async throws {}
    func lastTable() async throws -> [String]? { nil }
    func saveLastTable(_ friendIDs: [String]) async throws {}
    func pinnedFriend() async throws -> String? { pinned }
    func pinFriend(_ friendID: String?) async throws {}
    func invitedContacts() async throws -> [InvitedContact] { [] }
    func saveInvite(_ invite: InvitedContact) async throws {}
    func removeInvites(_ contactIDs: Set<String>) async throws {}
    func savedTables() async throws -> [SavedTable] { saved }
    func saveTable(_ table: SavedTable) async throws {}
    func deleteTable(_ id: String) async throws {}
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
