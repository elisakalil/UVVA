@MainActor
protocol PinnedFriendUseCaseProtocol {
    /// The friend pinned to the Home's match card (FRI-R10a), if any.
    func load() async -> String?
    /// Pins the friend in place of any other, and says who that was, by name; nil leaves none pinned.
    func pin(_ friendID: String?) async throws -> String?
}
