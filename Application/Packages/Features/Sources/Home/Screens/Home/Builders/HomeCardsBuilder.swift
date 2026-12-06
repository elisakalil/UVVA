import Core
import Foundation
import Match

/// Builds the Home cards from the model. Pure: no UI, no clock or randomness of its own (SHARED-R04). Sendable, as
/// it reads the whole catalog and is run off the main actor.
struct HomeCardsBuilder: Sendable {
    var calendar: Calendar = .current

    func build(from model: HomeContentModel, now: Date) -> [HomeCardModel] {
        var cards: [HomeCardModel] = [header(model)]
        cards.append(.glassMap(glassMap(model)))
        cards += friendsCardStates(model.friends, map: model.palateMap, pinned: model.pinnedFriendID)
            .map(HomeCardModel.friends)
        if let course = continueLesson(model.courses) { cards.append(.continueLesson(course)) }
        if let changed = axisChanged(model.lastRating) { cards.append(.changedMapCard(axis: changed.axis, delta: changed.delta)) }
        let lessons = dailyLessons(model, now: now)
        if !lessons.isEmpty { cards.append(.learnShortcuts(lessons)) }
        let wines = winesForPalate(model)
        if !wines.isEmpty { cards.append(.winesForPalate(wines)) }
        // The catalog holds only new wines already (HOME-R08a): "Choose yourself" takes it as it is.
        cards.append(.chooseYourWine(WineList(model.catalog)))
        return cards
    }

    // HOME-R02, HOME-R04
    func header(_ model: HomeContentModel) -> HomeCardModel {
        .header(greeting: String(localized: "Welcome back, \(model.firstName)", bundle: .module),
                hasUnread: model.notifications.contains { !$0.isRead })
    }

    // HOME-R06: the map of the tasted wines, and how many regions and countries they came from.
    func glassMap(_ model: HomeContentModel) -> GlassMapCardModel {
        func distinct(_ name: (CellarEntry) -> String?) -> Int {
            Set(model.tasted.compactMap { name($0).flatMap { $0.isEmpty ? nil : $0.lowercased() } }).count
        }
        return GlassMapCardModel(map: GlassMapBuilder().build(tasted: model.tasted),
                                 wines: model.tasted.count, regions: distinct(\.region), countries: distinct(\.country))
    }

    /// Daily deterministic shuffle of unfinished lessons, one per Learn category.
    func dailyLessons(_ model: HomeContentModel, now: Date) -> [HomeLessonSuggestion] {
        let regions = model.lessonCatalog.filter { $0.kind == .region }
        let day = calendar.ordinality(of: .day, in: .era, for: now) ?? 0
        return [CourseKind.region, .grape, .path].compactMap { kind in
            let candidates = model.lessonCatalog.filter { $0.kind == kind }.flatMap { course -> [HomeLessonSuggestion] in
                let module = model.modules[course.id]
                guard CourseRules.state(of: course, module: module) != .done,
                      let entry = CourseRules.entry(for: course, module: module, progress: model.lessonProgress),
                      let lesson = course.lessons.first(where: { $0.id == entry.lessonID }), !lesson.isReview else { return [] }
                let origin = kind == .grape ? GrapeOrigin(grape: course, regions: regions) : nil
                return [HomeLessonSuggestion(course: course, lesson: lesson, grapeOrigin: origin)]
            }
            return candidates.min { lhs, rhs in
                let a = dailyRank("\(day):\(lhs.course.id)")
                let b = dailyRank("\(day):\(rhs.course.id)")
                return a == b ? lhs.lesson.id < rhs.lesson.id : a < b
            }
        }
    }

    private func dailyRank(_ text: String) -> UInt64 {
        text.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }

    // HOME-R11: no friend, the invite; one or more, the match with the friend pinned (FRI-R10a) or else the closest
    // one; two or more, also the table.
    func friendsCardStates(_ friends: [Friend], map: PalateMap,
                           pinned: String? = nil) -> [HomeCardModel.FriendsCardState] {
        let matches = friends.map { (friend: $0, compatibility: TableMatch.compatibility(map, $0.map)) }
        // Ties keep the first friend in the list.
        let closest = matches.enumerated().max(by: { lhs, rhs in
            lhs.element.compatibility == rhs.element.compatibility ? lhs.offset > rhs.offset
                : lhs.element.compatibility < rhs.element.compatibility
        })?.element
        // A pin left by someone no longer a friend counts for nothing.
        guard let best = matches.first(where: { $0.friend.id == pinned }) ?? closest else { return [.noFriends] }
        var states: [HomeCardModel.FriendsCardState] = [
            .hasMatch(friendID: best.friend.id, name: best.friend.name, compatibility: best.compatibility),
        ]
        if friends.count >= 2 { states.append(.hasFriends(count: friends.count)) }
        return states
    }

    // HOME-R12, R13
    func continueLesson(_ courses: [CourseProgress]) -> CourseProgress? {
        courses
            .filter(\.isInProgress)
            .max { ($0.lastOpenedAt ?? .distantPast) < ($1.lastOpenedAt ?? .distantPast) }
    }

    // HOME-R15, R16: the axis that moved most; ties follow the canonical order.
    func axisChanged(_ rating: Rating?) -> (axis: PalateAxis, delta: Double)? {
        guard let rating else { return nil }
        var best: (axis: PalateAxis, delta: Double)?
        for axis in PalateAxis.allCases {
            let delta = rating.deltas[axis] ?? 0
            if abs(delta) > abs(best?.delta ?? 0) { best = (axis, delta) }
        }
        return best ?? (PalateAxis.allCases[0], 0)
    }

    // HOME-R22, R23, R25, R08a: only new wines; a rated one stays until it is kept in the Cellar.
    func winesForPalate(_ model: HomeContentModel) -> [PalateWineSuggestion] {
        let candidates = model.catalog.filter { !model.cellarWineKeys.contains($0.id) }
        return PalateAxis.allCases.compactMap { axis in
            let target = model.palateMap[axis]
            guard let level = PalateWineSuggestion.Level(target) else { return nil }
            let matches = candidates.lazy.filter { level.matches($0.profile[axis], target: target) }
            let wine = matches.min { lhs, rhs in
                let left = abs(lhs.profile[axis] - target)
                let right = abs(rhs.profile[axis] - target)
                if left != right { return left < right }
                let leftSimilarity = Similarity.between(lhs.profile, model.palateMap)
                let rightSimilarity = Similarity.between(rhs.profile, model.palateMap)
                return leftSimilarity == rightSimilarity ? lhs.id < rhs.id : leftSimilarity > rightSimilarity
            }
            return wine.map {
                PalateWineSuggestion(wine: $0, axis: axis, level: level,
                                     match: Similarity.percent($0.profile, model.palateMap))
            }
        }
    }
}
