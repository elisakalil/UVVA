import Foundation

/// The user's handle (YOU-R14b): reserved on its own from the name, changed in Settings, and the handles let go freed
/// once their time is up. The public profile is written by the caller afterwards, from the profile as stored.
public struct HandleRegistry: Sendable {
    let social: any SocialService
    let profiles: any ProfileRepository

    public init(social: any SocialService, profiles: any ProfileRepository) {
        self.social = social
        self.profiles = profiles
    }

    public enum ChangeError: Error, Equatable {
        case invalid(Handle.Problem)
        case taken
        /// No account on the device to hold it.
        case noAccount
    }

    /// At launch: an account without a handle takes the first free one among the suggestions for its name, so no one
    /// has to type one. Nil without a profile, or when nothing could be reserved (offline: the next launch tries again).
    @discardableResult
    public func ensureHandle(numbers: [Int] = Handle.randomNumbers()) async throws -> String? {
        guard let profile = try await profiles.currentProfile() else { return nil }
        if let handle = profile.handle { return handle }
        for candidate in Handle.suggestions(for: profile.firstName, numbers: numbers)
        where try await social.claimHandle(candidate, userID: profile.id) {
            try await profiles.saveHandle(candidate)
            return candidate
        }
        return nil
    }

    /// YOU-R14b: the new handle is reserved before the old one is let go, so the account never goes without one.
    /// Returns the handle as stored.
    public func change(to text: String) async throws -> String {
        let handle = Handle.normalized(text)
        if let problem = Handle.problem(with: handle) { throw ChangeError.invalid(problem) }
        guard let profile = try await profiles.currentProfile() else { throw ChangeError.noAccount }
        guard profile.handle != handle else { return handle }
        guard try await social.claimHandle(handle, userID: profile.id) else { throw ChangeError.taken }
        try await profiles.saveHandle(handle)
        if let old = profile.handle { try? await social.releaseHandle(old, userID: profile.id) }
        return handle
    }

    /// At launch: the handles let go more than `Handle.cooldown` ago become free for anyone.
    public func freeExpiredHandles(now: Date = .now) async throws {
        guard let profile = try await profiles.currentProfile() else { return }
        try await social.removeHandles(of: profile.id, releasedBefore: now.addingTimeInterval(-Handle.cooldown))
    }
}
