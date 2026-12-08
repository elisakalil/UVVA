import Foundation

/// The account (ARCHITECTURE §2.1). `id` is a UUID made at sign-up: it names the person in invite links and
/// friend requests, and does not depend on Apple or iCloud.
public struct Profile: Equatable, Sendable {
    public var id: String
    public var authProvider: AuthProvider
    public var authUserID: String
    public var firstName: String
    /// E.164
    public var phone: String?
    public var mapIsPublic: Bool
    public var seenTours: Set<String>
    /// JPEG of the profile photo (YOU-R14).
    public var photo: Data?
    /// The handle (`Handle`), without the `@`; nil until one is reserved. Written only by
    /// `ProfileRepository.saveHandle`, once the public database holds it for this account.
    public var handle: String?
    /// The other logins connected to this account: an iCloud holds one UVVA account, so signing in on it with
    /// another provider adds that login here. Only the store writes it, never `ProfileRepository.save`.
    public var linkedLogins: [AuthLogin]

    public init(id: String, authProvider: AuthProvider, authUserID: String, firstName: String, phone: String?,
                mapIsPublic: Bool = true, seenTours: Set<String> = [], photo: Data? = nil, handle: String? = nil,
                linkedLogins: [AuthLogin] = []) {
        self.id = id
        self.authProvider = authProvider
        self.authUserID = authUserID
        self.firstName = firstName
        self.phone = phone
        self.mapIsPublic = mapIsPublic
        self.seenTours = seenTours
        self.photo = photo
        self.handle = handle
        self.linkedLogins = linkedLogins
    }

    /// Every login that opens this account: the one it was made with first, then the ones connected to it.
    public var logins: [AuthLogin] {
        var logins = [AuthLogin(provider: authProvider, userID: authUserID)]
        for login in linkedLogins where !logins.contains(login) { logins.append(login) }
        return logins
    }

    public var inviteLink: URL { URL(string: "https://uvva.app/invite/\(id)")! }
}
