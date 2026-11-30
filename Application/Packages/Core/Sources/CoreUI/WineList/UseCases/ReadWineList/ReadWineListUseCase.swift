import Core
import Foundation
import Match

/// WINELIST-R03 to R05: the page's text (Vision, on the phone), its rows and sections, and each wine looked up in the
/// catalog on the phone, or made from the grape, region and type the list prints. No network. A photo that is no
/// wine list gives none (WINELIST-R04a).
@MainActor
struct ReadWineListUseCase: ReadWineListUseCaseProtocol {
    let reader: any WineListReading
    let catalog: LabelCatalogCache
    let now: () -> Date

    func execute(_ photo: Data) async throws -> WineListPage {
        let lines = try await reader.read(photo)
        let prepared = try await catalog.load()
        let year = Calendar(identifier: .gregorian).component(.year, from: now())
        // Hundreds of lookups over 10 000 wines: off the main actor.
        return await Task.detached(priority: .userInitiated) {
            let contents = WineListParser.contents(in: lines)
            let wines = contents.entries.compactMap {
                WineListIdentifier.wine(for: $0, index: prepared.index, vocabulary: prepared.vocabulary,
                                        wines: prepared.wines, currentYear: year)
            }
            // A page that is no wine list gives no wines, whatever its lines looked like (WINELIST-R04a).
            guard WineListEvidence.isWineList(contents, wines: wines) else {
                return WineListPage(wines: [], currency: nil, isWineList: false)
            }
            return WineListPage(wines: wines, currency: WineListParser.currency(in: lines))
        }.value
    }
}
