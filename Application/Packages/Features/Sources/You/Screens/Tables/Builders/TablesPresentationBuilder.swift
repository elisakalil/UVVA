import Core
import DesignSystem
import Foundation

struct TablesPresentationBuilder {
    func build(from content: YouContentModel) -> [TableRowUIModel] {
        content.savedTables.map { table in
            TableRowUIModel(id: table.id, card: SavedTableCardModel(
                dateText: table.savedAt.formatted(.dateTime.day().month(.abbreviated).year()),
                guests: table.guests,
                courses: table.courses.map {
                    SavedTableCardModel.Course(courseText: $0.courseText, wineText: $0.wineName, dishText: $0.dish)
                }))
        }
    }
}
