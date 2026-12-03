import CoreUI
import Core
import Foundation
import Match

/// What a saved note shows (CELLAR-R26): the wine as the Home's wine sheet shows it, with the photos and the note.
/// Pure: the entry, the catalog wine and the user's map in, the UI model's parts out.
struct NotePresentationBuilder {
    var entry: CellarEntry
    var wine: Wine?
    var palate: PalateMap?
    /// The wines the user rated; nil until it loads, and the grape and region lines wait for it.
    var history: TasteHistory?
    var resources = NoteResourcesUIModel()
    var dateStyle = Date.FormatStyle().day().month(.abbreviated)
    var now = Date()

    var date: String { entry.createdAt.formatted(dateStyle) }

    var again: String { resources.verdict(CellarTag(entry)) }

    var coverTag: String? { entry.verdict == nil ? nil : again }

    /// The entry's own copy of the wine first, the catalog's behind it: how to serve it lives only there.
    var paperWine: Wine { entry.wine(over: wine) }

    /// The match with the user's map, as a number; nil before the Quiz.
    var match: Int? { palate.map { Similarity.percent(paperWine.profile, $0) } }

    /// The grape, the region and the palate lines, as on the new note.
    var insights: [NoteInsightUIModel] {
        history.map { NoteInsightUIModel.lines(wine: paperWine, palate: palate, history: $0, resources: resources.paper) }
            ?? []
    }

    var content: WineSheetContent {
        var content = WineSheetContent(wine: paperWine, palate: palate, now: now, resources: resources.paper)
        // The "Top X%" as it was when the note was saved; a new note works it out again (CELLAR-R30).
        if let kept = entry.certificateTop {
            content.certificate = WineCertificateUIModel(wine: paperWine, keptTop: kept)
        }
        return content
    }
}
