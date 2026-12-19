import Foundation

/// One thing the user did that answers a product question (PLANO-ANALYTICS §5). Made only through the static
/// functions below, one per event of the catalog, so a name or a parameter is never typed by hand at the call site.
///
/// Firebase rules the names follow (§5.1): letters, digits and `_`, at most 40 characters, starting with a letter; at
/// most 25 parameters; none of its reserved names (`AnalyticsEventTests` checks them all).
public struct AnalyticsEvent: Sendable, Equatable {
    public let name: String
    public let parameters: [String: AnalyticsValue]

    init(_ name: String, _ parameters: [String: AnalyticsValue] = [:]) {
        self.name = name
        self.parameters = parameters
    }
}

// MARK: - Closed lists of values

public extension AnalyticsEvent {
    enum LaunchSource: String, Sendable { case icon, notification, inviteLink = "invite_link", shareLink = "share_link" }
    enum NotificationKind: String, Sendable {
        case friendRequest = "friend_request", sharedWine = "shared_wine", announcement, reminder
    }
    enum OnboardingStep: String, Sendable, CaseIterable {
        case splash, welcome, name, phone, legal, contacts, findFriends = "find_friends"
    }
    enum QuizEntrySource: String, Sendable { case onboarding, redo }
    enum ShareContent: String, Sendable { case map, certificate, lesson, table, invite }
    enum ShareMethod: String, Sendable { case story, whatsapp, image, link, sms }
    enum HomeCard: String, Sendable {
        case palateWines = "palate_wines", findMyWine = "find_my_wine", course, table
        case pinnedFriend = "pinned_friend", map
    }
    enum WineSheetSource: String, Sendable { case palate, findMyWine = "find_my_wine" }
    enum ScanOrigin: String, Sendable { case home, cellar, friend }
    enum WineListFailure: String, Sendable { case notAList = "not_a_list", noWines = "no_wines", unreadable }
    enum LabelResult: String, Sendable { case ok, incomplete, unreadable, notAWine = "not_a_wine" }
    enum NoteOrigin: String, Sendable { case camera, gallery, manual, home, friend, winelist }
    enum MapChangeCause: String, Sendable { case rating, quiz, recalc }
    enum ModuleType: String, Sendable { case path, grape, region }
    enum TableKind: String, Sendable { case two, group }
    enum FriendRequestVia: String, Sendable { case quickAdd = "quick_add", handle, inviteLink = "invite_link" }
}

// MARK: - App and session

public extension AnalyticsEvent {
    static func appLaunched(from source: LaunchSource) -> Self {
        .init("app_launched", ["from": .text(source.rawValue)])
    }

    /// `tab` is `AppTab.rawValue` (`home`, `learn`, `cellar`, `friends`, `you`).
    static func tabOpened(_ tab: String) -> Self { .init("app_tab_opened", ["tab": .text(tab)]) }

    /// SwiftUI screens are not seen by Firebase on its own (§5.1).
    static func screenView(_ screen: String) -> Self {
        .init("screen_view", ["screen_name": .text(screen), "screen_class": .text(screen)])
    }

    /// HOME-R04a, YOU-R20.
    static func notificationOpened(_ kind: NotificationKind) -> Self {
        .init("notification_opened", ["kind": .text(kind.rawValue)])
    }
}

// MARK: - Onboarding and Quiz

public extension AnalyticsEvent {
    static func onboardingStepViewed(_ step: OnboardingStep) -> Self {
        .init("onboarding_step_viewed", ["step": .text(step.rawValue)])
    }

    /// Firebase's recommended `login` (ONB-R30, ONB-R27).
    static func login(_ provider: AuthProvider, isReturning: Bool) -> Self {
        .init("login", ["method": .text(provider.rawValue), "is_returning": .flag(isReturning)])
    }

    /// ONB-R38.
    static func loginFailed(_ provider: AuthProvider) -> Self {
        .init("onboarding_login_failed", ["method": .text(provider.rawValue)])
    }

    static func phoneSaved() -> Self { .init("onboarding_phone_saved") }
    static func phoneSkipped() -> Self { .init("onboarding_phone_skipped") }

    /// ONB-R36a.
    static func contactsAnswered(granted: Bool) -> Self {
        .init("onboarding_contacts_answered", ["granted": .flag(granted)])
    }

    /// QUIZ-R24.
    static func quizStarted(_ entry: QuizEntrySource) -> Self { .init("quiz_started", ["entry": .text(entry.rawValue)]) }

    /// QUIZ-R09.
    static func quizQuestionChanged(axis: String) -> Self { .init("quiz_question_changed", ["axis": .text(axis)]) }

    /// QUIZ-R13a, QUIZ-R26: the index of the question left on.
    static func quizAbandoned(atQuestion index: Int) -> Self {
        .init("quiz_abandoned", ["last_axis_index": .number(index)])
    }

    /// QUIZ-R18, QUIZ-R18a.
    static func quizCompleted(duration: TimeInterval, isRedo: Bool) -> Self {
        .init("quiz_completed", ["duration": .text(AnalyticsBucket.duration(duration)), "is_redo": .flag(isRedo)])
    }

    /// Firebase's recommended `tutorial_begin` / `tutorial_complete` (HOME-R29…R33).
    static func tourBegan(_ tour: String) -> Self { .init("tutorial_begin", ["tour": .text(tour)]) }
    static func tourCompleted(_ tour: String) -> Self { .init("tutorial_complete", ["tour": .text(tour)]) }
    static func tourSkipped(_ tour: String, atStep step: Int) -> Self {
        .init("tour_skipped", ["tour": .text(tour), "step": .number(step)])
    }
}

// MARK: - Sharing

public extension AnalyticsEvent {
    /// Firebase's recommended `share`, sent for every share in the app (§5.1).
    static func share(_ content: ShareContent, method: ShareMethod) -> Self {
        .init("share", ["content_type": .text(content.rawValue), "method": .text(method.rawValue)])
    }
}

// MARK: - Home

public extension AnalyticsEvent {
    /// HOME-R01.
    static func homeCardTapped(_ card: HomeCard) -> Self { .init("home_card_tapped", ["card": .text(card.rawValue)]) }

    /// HOME-R28a. `match` from 0 to 100.
    static func wineSheetOpened(_ source: WineSheetSource, match: Int) -> Self {
        .init("home_wine_sheet_opened", ["source": .text(source.rawValue), "match": .text(AnalyticsBucket.percent(match))])
    }

    /// HOME-R27, HOME-R28.
    static func findMyWineSearched(notes: Int) -> Self {
        .init("home_find_my_wine_searched", ["notes_count": .number(notes)])
    }

    /// HOME-R28: "Show another", the nth one.
    static func findMyWineAnother(index: Int) -> Self {
        .init("home_find_my_wine_another", ["index": .number(index)])
    }
}

// MARK: - Scan and wine list

public extension AnalyticsEvent {
    /// HOME-R03, WINELIST-R01. From the Home the same camera reads a label or a wine list; `winelist_read` says
    /// which it was.
    static func scanOpened(from origin: ScanOrigin) -> Self {
        .init("scan_opened", ["from": .text(origin.rawValue)])
    }

    /// WINELIST-R03…R05.
    static func wineListRead(pages: Int, winesFound: Int) -> Self {
        .init("winelist_read", ["pages": .number(pages), "wines_found": .text(AnalyticsBucket.count(winesFound))])
    }

    /// WINELIST-R04a.
    static func wineListReadFailed(_ reason: WineListFailure) -> Self {
        .init("winelist_read_failed", ["reason": .text(reason.rawValue)])
    }

    /// WINELIST-R07, HOME-R11a.
    static func wineListSuggestionsShown(count: Int, forTwo: Bool) -> Self {
        .init("winelist_suggestions_shown", ["count": .number(count), "for_two": .flag(forTwo)])
    }

    /// WINELIST-R07: the wine ordered, and where it was among the picks (1 is the first).
    static func wineListWineChosen(rank: Int) -> Self { .init("winelist_wine_chosen", ["rank": .number(rank)]) }
}

// MARK: - Cellar

public extension AnalyticsEvent {
    /// CELLAR-R17, R21, R21a, R23a.
    static func labelRead(_ result: LabelResult) -> Self {
        .init("cellar_label_read", ["result": .text(result.rawValue)])
    }

    /// CELLAR-R14, R16a, R23.
    static func noteStarted(from origin: NoteOrigin) -> Self {
        .init("cellar_note_started", ["from": .text(origin.rawValue)])
    }

    /// CELLAR-R18, R19, R13b. A note saved without a verdict is "Want to try" (CELLAR-R09).
    static func noteSaved(verdict: Verdict?, hasPhoto: Bool, hasText: Bool, isUpdate: Bool) -> Self {
        .init("cellar_note_saved", ["verdict": .text(verdict?.rawValue ?? "none"), "has_photo": .flag(hasPhoto),
                                    "has_text": .flag(hasText), "is_update": .flag(isUpdate)])
    }

    /// CELLAR-R25.
    static func noteDiscarded() -> Self { .init("cellar_note_discarded") }
    /// CELLAR-R28.
    static func noteDeleted() -> Self { .init("cellar_note_deleted") }

    /// CELLAR-R10: `filter` is the Cellar's facet (`tag`, `match`, `type`, `grape`, `region`, `producer`, `vintage`).
    static func cellarFilterUsed(_ filter: String) -> Self {
        .init("cellar_filter_used", ["filter": .text(filter)])
    }

    /// CELLAR-R29, QUIZ-R17.
    static func mapChanged(_ cause: MapChangeCause) -> Self { .init("map_changed", ["cause": .text(cause.rawValue)]) }
}

// MARK: - Learn

public extension AnalyticsEvent {
    /// LEARN-R01, R04.
    static func courseOpened(_ moduleID: String) -> Self { .init("learn_course_opened", ["module_id": .text(moduleID)]) }

    /// LEARN-R14.
    static func lessonStarted(_ lessonID: String, isResume: Bool) -> Self {
        .init("learn_lesson_started", ["lesson_id": .text(lessonID), "is_resume": .flag(isResume)])
    }

    /// LEARN-R17.
    static func lessonStepAnswered(kind: String, correct: Bool) -> Self {
        .init("learn_lesson_step_answered", ["step_kind": .text(kind), "correct": .flag(correct)])
    }

    /// LEARN-R14: left before the end, on step `index`.
    static func lessonAbandoned(_ lessonID: String, atStep index: Int) -> Self {
        .init("learn_lesson_abandoned", ["lesson_id": .text(lessonID), "step_index": .number(index)])
    }

    /// LEARN-R19, R20.
    static func lessonCompleted(_ lessonID: String, xp: Int) -> Self {
        .init("learn_lesson_completed", ["lesson_id": .text(lessonID), "xp": .number(xp)])
    }

    /// YOU-R23.
    static func certificateEarned(_ moduleID: String) -> Self {
        .init("learn_certificate_earned", ["module_id": .text(moduleID)])
    }

    /// YOU-R16…R18.
    static func reminderSaved(weekdays: Int) -> Self { .init("reminder_saved", ["weekdays_count": .number(weekdays)]) }
    /// YOU-R19.
    static func reminderTurnedOff() -> Self { .init("reminder_turned_off") }
}

// MARK: - Friends

public extension AnalyticsEvent {
    /// FRI-R07, R07c, R08.
    static func friendRequestSent(via: FriendRequestVia) -> Self {
        .init("friends_request_sent", ["via": .text(via.rawValue)])
    }

    /// FRI-R08a.
    static func friendRequestAnswered(accepted: Bool) -> Self {
        .init("friends_request_answered", ["accepted": .flag(accepted)])
    }

    /// FRI-R11b.
    static func wineSentToFriend() -> Self { .init("friends_wine_sent") }

    /// FRI-R13, R18.
    static func tableCreated(_ kind: TableKind, size: Int) -> Self {
        .init("table_created", ["kind": .text(kind.rawValue), "size": .number(size)])
    }

    /// FRI-R13a, R15.
    static func dinnerGenerated(_ kind: TableKind) -> Self { .init("table_dinner_generated", ["kind": .text(kind.rawValue)]) }

    /// FRI-R15b.
    static func tableSaved() -> Self { .init("table_saved") }
}
