import Core
import Foundation
import Testing
@testable import Onboarding

/// ONB-R27b: after a reinstall the phone is empty; iCloud says whether the account exists, and the phone waits for
/// its data instead of opening the sign-up.
@MainActor
struct FindExistingAccountUseCaseTests {
    let existing = Profile(id: "u1", authProvider: .apple, authUserID: "apple-1", firstName: "Elisa", phone: nil)

    private func useCase(profiles: ProfileRepositorySpy = ProfileRepositorySpy(),
                         maps: any PalateMapRepository = MapRepositoryStub(),
                         cloud: AccountLookupStub = AccountLookupStub(),
                         restoreTimeout: Duration = .seconds(2)) -> FindExistingAccountUseCase {
        FindExistingAccountUseCase(profiles: profiles, maps: maps, cloud: cloud, restoreTimeout: restoreTimeout,
                                   pollInterval: .milliseconds(10))
    }

    @Test func notInICloud_isNotFound_withoutWaiting() async {
        var waited = false
        let lookUp = await useCase().execute(userID: "apple-1") { waited = true }
        guard case .notFound = lookUp else { Issue.record("\(lookUp)"); return }
        #expect(!waited)
    }

    @Test func onThePhoneWithItsMap_isFound_withoutAskingICloud() async {
        let lookUp = await useCase(profiles: ProfileRepositorySpy(existing: [existing]),
                                   maps: MapRepositoryStub(map: PalateMap([.acidity: 5])),
                                   cloud: AccountLookupStub(fails: true)).execute(userID: "apple-1") {}
        guard case let .found(account) = lookUp else { Issue.record("\(lookUp)"); return }
        #expect(account.profile == existing)
        #expect(account.hasMap)
    }

    @Test func inICloud_waitsForTheProfileToReachThePhone() async {
        let profiles = ProfileRepositorySpy()
        var waited = false
        let arrival = Task { [existing] in
            try await Task.sleep(for: .milliseconds(50))
            try await profiles.save(existing)
        }
        let lookUp = await useCase(profiles: profiles, cloud: AccountLookupStub(account: CloudAccount(hasMap: false)))
            .execute(userID: "apple-1") { waited = true }
        _ = await arrival.result
        guard case let .found(account) = lookUp else { Issue.record("\(lookUp)"); return }
        #expect(waited)
        #expect(account.profile == existing)
        #expect(!account.hasMap)
    }

    @Test func inICloudWithAMap_waitsForTheMapToo_soTheQuizIsNotMadeAgain() async {
        let maps = MapRepositorySpy()
        let arrival = Task {
            try await Task.sleep(for: .milliseconds(50))
            maps.arrive(PalateMap([.acidity: 5]))
        }
        let lookUp = await useCase(profiles: ProfileRepositorySpy(existing: [existing]), maps: maps,
                                   cloud: AccountLookupStub(account: CloudAccount(hasMap: true)))
            .execute(userID: "apple-1") {}
        _ = await arrival.result
        guard case let .found(account) = lookUp else { Issue.record("\(lookUp)"); return }
        #expect(account.hasMap)
    }

    @Test func inICloudButNeverOnThePhone_isStillArriving() async {
        let lookUp = await useCase(cloud: AccountLookupStub(account: CloudAccount(hasMap: false)),
                                   restoreTimeout: .milliseconds(30)).execute(userID: "apple-1") {}
        guard case .stillArriving = lookUp else { Issue.record("\(lookUp)"); return }
    }

    @Test func iCloudUnreachable_withNothingOnThePhone_isUnreachable() async {
        let lookUp = await useCase(cloud: AccountLookupStub(fails: true)).execute(userID: "apple-1") {}
        guard case .unreachable = lookUp else { Issue.record("\(lookUp)"); return }
    }

    @Test func iCloudUnreachable_withTheProfileOnThePhone_isFound() async {
        let lookUp = await useCase(profiles: ProfileRepositorySpy(existing: [existing]),
                                   cloud: AccountLookupStub(fails: true)).execute(userID: "apple-1") {}
        guard case .found = lookUp else { Issue.record("\(lookUp)"); return }
    }

    @Test func notYetUploaded_butOnThePhone_isFound() async {
        let lookUp = await useCase(profiles: ProfileRepositorySpy(existing: [existing])).execute(userID: "apple-1") {}
        guard case .found = lookUp else { Issue.record("\(lookUp)"); return }
    }
}
