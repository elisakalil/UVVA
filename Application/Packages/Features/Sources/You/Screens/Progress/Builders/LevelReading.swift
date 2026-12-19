import Core
import Foundation

/// "Your level" (D5): the levels of The Path in order. The learner is at the first level with a module left, and moves
/// up by finishing every module of it. With nothing left, they are at the last level, done. The tab shows the levels
/// only; the sheet says how far the current one is and lists its modules.
struct LevelReading {
    private static let order = ["Essentials", "Intermediate", "Advanced", "Expert"]

    /// `lessonsDone`: the lessons finished, so the bar moves with every lesson, not only when a level is done.
    func build(path: [Course], completed: Set<String>, lessonsDone: Set<String> = []) -> ProgressLevel? {
        let byLevel = Dictionary(grouping: path.filter { $0.level != nil }, by: { $0.level ?? "" })
        let levels = Self.order.compactMap { level in
            byLevel[level].map { (level: level, courses: $0.sorted { ($0.order, $0.id) < ($1.order, $1.id) }) }
        }
        guard !levels.isEmpty else { return nil }
        let index = levels.firstIndex { $0.courses.contains { !completed.contains($0.id) } } ?? levels.count - 1
        let current = levels[index]
        let done = current.courses.filter { completed.contains($0.id) }
        let left = current.courses.filter { !completed.contains($0.id) }
        let name = Self.name(current.level)
        // The lessons of the level: a finished module counts all of its own.
        let lessons = current.courses.reduce(0) { $0 + $1.lessons.count }
        let lessonsFinished = current.courses.reduce(0) { total, course in
            total + (completed.contains(course.id) ? course.lessons.count
                : course.lessons.filter { lessonsDone.contains($0.id) }.count)
        }
        let fraction = left.isEmpty ? 1 : (lessons > 0 ? Double(lessonsFinished) / Double(lessons) : 0)

        let count = String(localized: "\(done.count) of \(current.courses.count) modules", bundle: .module)
        let line: String = if left.isEmpty {
            String(localized: "You finished The Path.", bundle: .module)
        } else if index + 1 < levels.count {
            count + " · " + String(localized: "Next: \(Self.name(levels[index + 1].level))", bundle: .module)
        } else {
            count
        }

        let leftGroup = String(localized: "To do", bundle: .module)
        let doneGroup = String(localized: "Done", bundle: .module)
        let items = left.map { ProgressStatItem(id: $0.id, title: $0.title, detail: "", group: leftGroup, chips: [], courseID: $0.id) }
            + done.map { ProgressStatItem(id: $0.id, title: $0.title, detail: "", group: doneGroup, chips: []) }
        return ProgressLevel(name: name, levels: levels.map { Self.name($0.level) }, index: left.isEmpty ? levels.count : index,
                             line: line, fraction: fraction,
                             lessonsLine: left.isEmpty ? line
                                : String(localized: "\(lessonsFinished) of \(lessons) lessons in this level", bundle: .module),
                             sheet: ProgressStat(value: "", label: name, items: items, note: line, groupOrder: [leftGroup, doneGroup]))
    }

    static func name(_ level: String) -> String {
        switch level {
        case "Essentials": String(localized: "Essential", bundle: .module)
        case "Intermediate": String(localized: "Intermediate", bundle: .module)
        case "Advanced": String(localized: "Advanced", bundle: .module)
        case "Expert": String(localized: "Expert", bundle: .module)
        default: level
        }
    }
}
