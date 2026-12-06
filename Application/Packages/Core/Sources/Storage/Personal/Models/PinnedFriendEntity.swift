import Foundation
import SwiftData

/// The friend pinned to the Home's match card (FRI-R10a). One at most: pinning another replaces it.
@Model
public final class PinnedFriendEntity {
    public var friendID = ""
    public var pinnedAt = Date.distantPast

    init(friendID: String, pinnedAt: Date) {
        self.friendID = friendID
        self.pinnedAt = pinnedAt
    }
}
