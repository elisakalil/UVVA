import Core
import Foundation

struct LearnSearchPresentationBuilder {
    let courses: [CourseKind: [Course]]
    let query: String
    static let lessonLimit = 20

    var isSearching: Bool { !Self.words(query).isEmpty }

    var searchResults: [SearchGroupUIModel] { search.groups }

    /// What the search found, in bands: Regions, Grapes, The path, Lessons. With nothing as typed, it forgives a
    /// typo, then offers the closest courses and lessons instead of nothing.
    var search: (groups: [SearchGroupUIModel], isApproximate: Bool) {
        let words = Self.words(query)
        guard !words.isEmpty else { return ([], false) }
        let bands: [(CourseKind, String)] = [(.region, String(localized: "Regions", bundle: .module)),
                                             (.grape, String(localized: "Grapes", bundle: .module)),
                                             (.path, String(localized: "The path", bundle: .module))]
        let candidates: [Hit] = bands.flatMap { kind, _ in (courses[kind] ?? []).map(Hit.course) }
            + CourseKind.allCases.flatMap { courses[$0] ?? [] }.flatMap { course in
                course.lessons.map { Hit.lesson(course, $0) }
            }
        let found = FuzzySearch.search(candidates, query: query) { hit in
            switch hit {
            case let .course(course): Self.fields(of: course)
            case let .lesson(_, lesson): [lesson.title]
            }
        }
        let foundCourses = found.items.compactMap { hit -> Course? in
            if case let .course(course) = hit { return course } else { return nil }
        }
        var groups = bands.map { kind, title in
            let inBand = foundCourses.filter { $0.kind == kind }
            // As typed, names that match come before courses found only by a country or a grape; the closest keep
            // their nearness.
            let byName = found.isApproximate ? inBand : inBand.filter { Self.matches(words, in: [$0.title]) }
            let others = found.isApproximate ? [] : inBand.filter { !Self.matches(words, in: [$0.title]) }
            return SearchGroupUIModel(id: kind.rawValue, title: title, results: (byName + others).map(Self.result))
        }
        let lessons = found.items.compactMap { hit -> SearchResultUIModel? in
            guard case let .lesson(course, lesson) = hit else { return nil }
            return SearchResultUIModel(
                id: lesson.id, title: lesson.title,
                detail: "\(course.title) · " + String(localized: "Lesson \(lesson.order)", bundle: .module),
                target: .lesson(courseID: course.id, lessonID: lesson.id))
        }
        groups.append(SearchGroupUIModel(id: "lessons", title: String(localized: "Lessons", bundle: .module),
                                         results: Array(lessons.prefix(Self.lessonLimit))))
        return (groups.filter { !$0.results.isEmpty }, found.isApproximate)
    }

    /// One thing the search can find.
    private enum Hit {
        case course(Course)
        case lesson(Course, LessonSummary)
    }

    // MARK: Matching

    static func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    static func matches(_ words: [String], in fields: [String]) -> Bool {
        words.allSatisfy { word in
            fields.contains { $0.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    private static func fields(of course: Course) -> [String] {
        let localizedCountries = course.countries.map(LearnResourcesUIModel.countryLabel)
        let levels = [course.level, course.level.map(LearnListPresentationBuilder.levelLabel)].compactMap(\.self)
        return [course.title] + course.countries + localizedCountries + course.grapes + levels
    }

    private static func result(_ course: Course) -> SearchResultUIModel {
        let detail: String = switch course.kind {
        case .region: course.countries.first.map(LearnResourcesUIModel.countryLabel) ?? ""
        case .grape: ([course.color == "red" ? String(localized: "Red", bundle: .module) : String(localized: "White", bundle: .module)]
                      + course.countries.prefix(2).map(LearnResourcesUIModel.countryLabel)).joined(separator: " · ")
        case .path: course.level.map(LearnListPresentationBuilder.levelLabel) ?? ""
        }
        return SearchResultUIModel(id: course.id, title: course.title, detail: detail, target: .course(id: course.id))
    }
}
