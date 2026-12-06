import Foundation

struct ProgressStat: Equatable, Identifiable {
    var value: String
    var label: String
    var items: [ProgressStatItem] = []
    /// XP only: what each lesson added, newest first.
    var timeline: [ProgressTimelineEntry] = []
    /// Study days only: the streaks and the calendar.
    var studyDays: StudyDays?
    /// A line under the title, before the groups: "Your level" says how far the level is.
    var note: String?
    /// The groups in this order; groups not named follow, A to Z.
    var groupOrder: [String] = []
    var id: String { label }
    /// A count with nothing behind it opens no sheet.
    var opens: Bool { !items.isEmpty || !timeline.isEmpty || (studyDays?.count ?? 0) > 0 }

    var groups: [ProgressStatGroup] {
        Dictionary(grouping: items, by: \.group)
            .map { ProgressStatGroup(title: $0.key, items: $0.value) }
            .sorted { lhs, rhs in
                let left = groupOrder.firstIndex(of: lhs.title) ?? Int.max
                let right = groupOrder.firstIndex(of: rhs.title) ?? Int.max
                return left == right ? lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending : left < right
            }
    }
}

struct ProgressStatGroup: Identifiable {
    let title: String
    let items: [ProgressStatItem]
    var id: String { title }
}

struct ProgressStatItem: Equatable, Identifiable {
    var id: String
    var title: String
    var detail: String
    var group: String
    var chips: [String]
    /// A module: tapping the row opens it.
    var courseID: String? = nil
}

/// One lesson on the XP sheet: when it was first finished, what it added and the total it reached.
struct ProgressTimelineEntry: Equatable, Identifiable {
    var id: String
    var date: Date
    var lesson: String
    var course: String
    var xp: Int
    var total: Int
}
