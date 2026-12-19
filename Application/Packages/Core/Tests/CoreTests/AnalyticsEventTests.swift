import Foundation
import Testing
@testable import Core

/// The catalog keeps Firebase's rules (PLANO-ANALYTICS §5.1): an event that breaks them is dropped by Firebase
/// without a word.
struct AnalyticsEventTests {
    static let catalog: [AnalyticsEvent] = [
        .appLaunched(from: .icon), .tabOpened("home"), .screenView("cellar"), .notificationOpened(.sharedWine),
        .onboardingStepViewed(.findFriends), .login(.apple, isReturning: false), .loginFailed(.google),
        .phoneSaved(), .phoneSkipped(), .contactsAnswered(granted: true), .quizStarted(.onboarding),
        .quizQuestionChanged(axis: "acidity"), .quizAbandoned(atQuestion: 3),
        .quizCompleted(duration: 95, isRedo: false), .tourBegan("home"), .tourCompleted("home"),
        .tourSkipped("home", atStep: 2), .share(.map, method: .story), .homeCardTapped(.findMyWine),
        .wineSheetOpened(.palate, match: 87), .findMyWineSearched(notes: 2), .findMyWineAnother(index: 1),
        .scanOpened(from: .home), .wineListRead(pages: 2, winesFound: 34),
        .wineListReadFailed(.notAList), .wineListSuggestionsShown(count: 3, forTwo: false), .wineListWineChosen(rank: 1),
        .labelRead(.ok), .noteStarted(from: .camera),
        .noteSaved(verdict: .yes, hasPhoto: true, hasText: false, isUpdate: false), .noteDiscarded(),
        .noteDeleted(), .cellarFilterUsed("grape"), .mapChanged(.rating), .courseOpened("grape-merlot"),
        .lessonStarted("grape-merlot-l01", isResume: false), .lessonStepAnswered(kind: "choice", correct: true),
        .lessonAbandoned("grape-merlot-l01", atStep: 2), .lessonCompleted("grape-merlot-l01", xp: 20),
        .certificateEarned("grape-merlot"), .reminderSaved(weekdays: 5), .reminderTurnedOff(),
        .friendRequestSent(via: .handle), .friendRequestAnswered(accepted: true), .wineSentToFriend(),
        .tableCreated(.group, size: 4), .dinnerGenerated(.two), .tableSaved()
    ]

    /// Names Firebase keeps for itself.
    static let reserved: Set<String> = [
        "ad_activeview", "ad_click", "ad_exposure", "ad_impression", "ad_query", "ad_reward", "adunit_exposure",
        "app_background", "app_clear_data", "app_exception", "app_remove", "app_store_refund",
        "app_store_subscription_cancel", "app_store_subscription_convert", "app_store_subscription_renew",
        "app_update", "app_upgrade", "dynamic_link_app_open", "dynamic_link_app_update", "dynamic_link_first_open",
        "error", "first_open", "first_visit", "in_app_purchase", "notification_dismiss", "notification_foreground",
        "notification_open", "notification_receive", "os_update", "session_start", "session_start_with_rollout",
        "user_engagement"
    ]

    private static func isValidName(_ name: String) -> Bool {
        name.wholeMatch(of: /[a-z][a-z0-9_]{0,39}/) != nil
            && !name.hasPrefix("firebase_") && !name.hasPrefix("google_") && !name.hasPrefix("ga_")
    }

    @Test(arguments: catalog)
    func everyEvent_keepsFirebasesRules(event: AnalyticsEvent) {
        #expect(Self.isValidName(event.name), "\(event.name)")
        #expect(!Self.reserved.contains(event.name), "\(event.name)")
        #expect(event.parameters.count <= 25)
        for (key, value) in event.parameters {
            #expect(Self.isValidName(key), "\(event.name).\(key)")
            if case let .text(text) = value { #expect(text.count <= 100) }
        }
    }

    @Test func counts_goInRanges() {
        #expect([0, 1, 2, 5, 6, 20, 21, 400].map(AnalyticsBucket.count) == ["0", "1", "2-5", "2-5", "6-20", "6-20",
                                                                             "21+", "21+"])
    }

    @Test func percents_goInStepsOfTen() {
        #expect(AnalyticsBucket.percent(87) == "80-90")
        #expect(AnalyticsBucket.percent(100) == "90-100")
        #expect(AnalyticsBucket.percent(-3) == "0-10")
    }

    @Test func aNoteWithoutVerdict_isSentAsNone() {
        let event = AnalyticsEvent.noteSaved(verdict: nil, hasPhoto: false, hasText: false, isUpdate: false)
        #expect(event.parameters["verdict"] == .text("none"))
    }

    @Test func recording_keepsTheEventsInOrder() {
        let analytics = RecordingAnalytics()
        analytics.track(.phoneSaved())
        analytics.track(.tableSaved())
        #expect(analytics.eventNames == ["onboarding_phone_saved", "table_saved"])
    }
}
