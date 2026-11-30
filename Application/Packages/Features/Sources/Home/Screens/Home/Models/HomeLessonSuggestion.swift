import Core

public struct HomeLessonSuggestion: Equatable, Sendable {
    public var courseID: String { course.id }
    public var lessonID: String { lesson.id }
    var course: Course
    var lesson: LessonSummary
    /// "Learn a grape" (HOME-R18a): where the grape comes from, for the card's subtitle; nil for other courses.
    var grapeOrigin: GrapeOrigin?
}

/// Where a grape comes from, as the Learn catalog tells it (HOME-R18a): the region course that grows it, in the first
/// of its countries that has one, or only its first country when no region course lists it.
struct GrapeOrigin: Equatable, Sendable {
    /// The region course's title, as the catalog names it in the app's language; nil when only the country is known.
    var region: String?
    /// The country as the catalog stores it, in English: "France".
    var country: String

    init(region: String?, country: String) {
        self.region = region
        self.country = country
    }

    /// The region whose course lists the grape (by name or alias) highest among its grapes, in the first of the
    /// grape's countries that has one; equally high, the region first in the catalog.
    init?(grape: Course, regions: [Course]) {
        let names = Set(([grape.title] + grape.aliases).map { $0.lowercased() })
        for country in grape.countries {
            let ranked = regions.compactMap { region -> (course: Course, rank: Int)? in
                guard region.kind == .region, region.countries.first == country,
                      let rank = region.grapes.firstIndex(where: { names.contains($0.lowercased()) }) else { return nil }
                return (region, rank)
            }
            if let best = ranked.min(by: { ($0.rank, $0.course.order) < ($1.rank, $1.course.order) }) {
                self.init(region: best.course.title, country: country)
                return
            }
        }
        guard let country = grape.countries.first else { return nil }
        self.init(region: nil, country: country)
    }
}
