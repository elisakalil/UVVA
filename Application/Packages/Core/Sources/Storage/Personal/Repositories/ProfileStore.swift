import Core
import Foundation
import SwiftData

/// `ProfileRepository` on the Personal store.
public actor ProfileStore: StoreActor, ProfileRepository {
    public nonisolated let executor: StoreExecutor

    public init(modelContainer: ModelContainer) {
        executor = StoreExecutor(modelContainer, label: "app.uvva.store.profiles")
    }

    /// The oldest profile, in case two devices each made one before syncing.
    public func currentProfile() throws -> Profile? {
        try profileEntities().first?.profile
    }

    /// The oldest profile, with `login` connected to it if it was not yet: an iCloud holds one UVVA account, so
    /// signing in on it with another provider opens the account already there.
    public func account(signingInWith login: AuthLogin) throws -> Profile? {
        guard let entity = try profileEntities().first else { return nil }
        if !entity.profile.logins.contains(login) {
            entity.logins.append(login)
            try modelContext.save()
        }
        return entity.profile
    }

    /// An iCloud holds one UVVA account. Accounts made before that rule, or on two devices before they synced,
    /// are joined here: the oldest stays, with the logins of the others, and the others are deleted (also from
    /// iCloud, through SwiftData's sync). Their map, cellar and lessons have no owner, so they already belong to
    /// the one that stays. Nil when there was nothing to join.
    public func mergeDuplicateAccounts() throws -> (kept: Profile, removed: [Profile])? {
        let entities = try profileEntities()
        guard let kept = entities.first, entities.count > 1 else { return nil }
        let others = entities.dropFirst()
        var logins = kept.profile.logins
        for login in others.flatMap(\.profile.logins) where !logins.contains(login) { logins.append(login) }
        // The first is the login the kept account was made with.
        kept.logins = Array(logins.dropFirst())
        let removed = others.map(\.profile)
        for entity in others { modelContext.delete(entity) }
        try modelContext.save()
        return (kept.profile, removed)
    }

    /// Oldest first; the id breaks a tie, so every device keeps the same one.
    private func profileEntities() throws -> [ProfileEntity] {
        try modelContext.fetch(FetchDescriptor<ProfileEntity>(sortBy: [SortDescriptor(\.createdAt), SortDescriptor(\.id)]))
    }

    public func save(_ profile: Profile) throws {
        let existing = try modelContext.fetch(FetchDescriptor<ProfileEntity>()).first { $0.id == profile.id }
        if let existing {
            existing.update(from: profile)
        } else {
            modelContext.insert(ProfileEntity(profile, createdAt: .now))
        }
        try modelContext.save()
    }

    public func saveHandle(_ handle: String?) throws {
        guard let entity = try profileEntities().first,
              entity.handle != handle else { return }
        entity.handle = handle
        try modelContext.save()
    }

    public func markTourSeen(_ tour: String) throws {
        guard let entity = try profileEntities().first,
              !entity.seenTours.contains(tour) else { return }
        entity.seenTours.append(tour)
        try modelContext.save()
    }

    /// Deleting the records here also deletes them from the private iCloud database, through SwiftData's sync.
    public func deleteAccount() throws {
        for profile in try modelContext.fetch(FetchDescriptor<ProfileEntity>()) { modelContext.delete(profile) }
        for map in try modelContext.fetch(FetchDescriptor<PalateMapEntity>()) { modelContext.delete(map) }
        for reminder in try modelContext.fetch(FetchDescriptor<ReminderEntity>()) { modelContext.delete(reminder) }
        for entry in try modelContext.fetch(FetchDescriptor<CellarEntryEntity>()) { modelContext.delete(entry) }
        for lesson in try modelContext.fetch(FetchDescriptor<LessonProgressEntity>()) { modelContext.delete(lesson) }
        for module in try modelContext.fetch(FetchDescriptor<ModuleProgressEntity>()) { modelContext.delete(module) }
        for certificate in try modelContext.fetch(FetchDescriptor<CertificateEntity>()) { modelContext.delete(certificate) }
        try modelContext.save()
    }
}
