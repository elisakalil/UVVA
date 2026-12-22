/// HOME-R11: the friend opened from the Home's match card, over the Home. The profile is nil while the friends are
/// read; the sheet shows the loading until then.
public struct HomeFriend: Identifiable {
    public let id: String
    public let profile: FriendProfileViewModel?
}
