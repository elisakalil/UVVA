import Core
import DesignSystem
import Foundation

/// FRI-R15b: a table as "Save for later" keeps it, and a kept table as the sheet and the thumbnails show it again.
/// Pure.
enum SavedTableBuilder {
    /// The table as it is shown now: its bottles with why each was picked, and how to make each dish.
    static func table(friends: [Friend], guests: String, footer: String, bottles: [TableBottleUIModel],
                      recipes: [TableRecipeUIModel], now: Date = .now) -> SavedTable {
        SavedTable(friendIDs: friends.map(\.id), savedAt: now, guests: guests, friendNames: friends.map(\.name),
                   footer: footer, courses: bottles.map { bottle in
                       let recipe = recipes.first { $0.id == bottle.id }
                       return SavedTable.Course(wineID: bottle.id, courseText: bottle.courseText,
                                                wineName: bottle.wineName, producer: bottle.producer, why: bottle.why,
                                                grapes: bottle.grapes, region: bottle.region, dish: bottle.dishTitle,
                                                dishWhy: recipe?.why ?? "", servesText: recipe?.servesText ?? "",
                                                ingredients: recipe?.ingredients ?? [], steps: recipe?.steps ?? [])
                   })
    }

    /// The kept table in the table sheet, read only.
    static func sheet(_ table: SavedTable) -> SavedTableSheetUIModel {
        SavedTableSheetUIModel(
            id: table.id, guests: table.guests, footer: table.footer,
            bottles: table.courses.map { course in
                TableBottleUIModel(id: course.wineID, courseText: course.courseText, wineName: course.wineName,
                                   producer: course.producer, axisText: "", why: course.why, dishTitle: course.dish,
                                   grapes: course.grapes, region: course.region)
            },
            recipes: table.courses.map { course in
                TableRecipeUIModel(id: course.wineID, courseText: course.courseText,
                                   wineText: course.producer.isEmpty ? course.wineName : "\(course.wineName), \(course.producer)",
                                   title: course.dish, why: course.dishWhy, servesText: course.servesText,
                                   ingredients: course.ingredients, steps: course.steps)
            })
    }

    /// The thumbnail of a kept table: its menu on cream paper, as the certificates are shown (YOU-R23).
    static func card(_ table: SavedTable, locale: Locale = .current) -> SavedTableCardModel {
        SavedTableCardModel(
            dateText: table.savedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale)),
            guests: table.guests,
            courses: table.courses.map {
                SavedTableCardModel.Course(courseText: $0.courseText, wineText: $0.wineName, dishText: $0.dish)
            })
    }
}

/// A kept table open in the table sheet (FRI-R15b).
struct SavedTableSheetUIModel: Identifiable, Equatable {
    var id: String
    var guests: String
    var footer: String
    var bottles: [TableBottleUIModel]
    var recipes: [TableRecipeUIModel]
}

/// A kept table in a row of thumbnails (FRI-R15b).
struct SavedTableRowUIModel: Identifiable, Equatable {
    var id: String
    var card: SavedTableCardModel
}
