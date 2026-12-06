import Core
import Foundation

/// FRI-R07c: finds a person by the handle typed in full, never by part of it, so no one can list who is on UVVA.
@MainActor
struct FindByHandleUseCase: FindByHandleUseCaseProtocol {
    let social: any SocialService

    func execute(_ handle: String, userID: String) async throws -> HandleMatch? {
        let handle = Handle.normalized(handle)
        guard Handle.isValid(handle), let account = try await social.account(forHandle: handle),
              account.id != userID, let map = account.map else { return nil }
        return HandleMatch(id: account.id, name: account.firstName, handle: handle, map: map, photo: account.photo)
    }
}
