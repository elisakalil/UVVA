import CloudKit
import Core
import Foundation

/// `AccountCloudLookup` on the zone where SwiftData mirrors the Personal store in the private CloudKit database.
/// SwiftData names each record type `CD_` + the model's name and each field `CD_` + the property's name.
/// Reads the zone's records with only the auth user ID, so photos and other large fields are never downloaded.
public struct CloudKitAccountLookup: AccountCloudLookup {
    static let zoneID = CKRecordZone.ID(zoneName: "com.apple.coredata.cloudkit.zone", ownerName: CKCurrentUserDefaultName)

    enum RecordType {
        static let profile = "CD_ProfileEntity"
        static let map = "CD_PalateMapEntity"
    }

    static let authUserIDKey = "CD_authUserID"
    static let pageSize = 400

    private let containerIdentifier: String

    public init(containerIdentifier: String = PersonalStore.cloudKitContainer) {
        self.containerIdentifier = containerIdentifier
    }

    public func account(authUserID: String) async throws -> CloudAccount? {
        let database = CKContainer(identifier: containerIdentifier).privateCloudDatabase
        var token: CKServerChangeToken?
        var hasProfile = false
        var hasMap = false
        var moreComing = true
        while moreComing, !(hasProfile && hasMap) {
            let page: (modificationResultsByID: [CKRecord.ID: Result<CKDatabase.RecordZoneChange.Modification, any Error>],
                       deletions: [CKDatabase.RecordZoneChange.Deletion],
                       changeToken: CKServerChangeToken, moreComing: Bool)
            do {
                page = try await database.recordZoneChanges(inZoneWith: Self.zoneID, since: token,
                                                            desiredKeys: [Self.authUserIDKey], resultsLimit: Self.pageSize)
            } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone {
                // SwiftData never synced anything to this iCloud: there is no account.
                return nil
            }
            for case let .success(modification) in page.modificationResultsByID.values {
                let record = modification.record
                switch record.recordType {
                case RecordType.profile where record[Self.authUserIDKey] as? String == authUserID: hasProfile = true
                case RecordType.map: hasMap = true
                default: break
                }
            }
            token = page.changeToken
            moreComing = page.moreComing
        }
        return hasProfile ? CloudAccount(hasMap: hasMap) : nil
    }
}
