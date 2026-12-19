import Core
import Foundation
import OSLog
#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseAnalytics)
import FirebaseAnalytics
#endif
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

/// The app's analytics (PLANO-ANALYTICS §9). Firebase when its package is linked and a `GoogleService-Info.plist` is
/// in the bundle; otherwise the console in Debug and nothing in Release, so the app runs the same before Firebase is
/// set up.
@MainActor
enum AppAnalytics {
    static let consent = UserDefaultsAnalyticsConsent()

    static let shared: any Core.Analytics = {
        #if canImport(FirebaseCore) && canImport(FirebaseAnalytics)
        if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            return FirebaseAnalyticsService()
        }
        #endif
        #if DEBUG
        return ConsoleAnalytics()
        #else
        return NoopAnalytics()
        #endif
    }()

    /// At launch, before anything is tracked.
    static func start() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil, Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
        }
        #endif
        consent.apply()
    }
}

/// "Share usage data" (YOU-R22a), on this device only.
@MainActor
final class UserDefaultsAnalyticsConsent: AnalyticsConsent {
    private static let key = "analytics.sharesUsageData"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var sharesUsageData: Bool { defaults.bool(forKey: Self.key) }

    func setSharesUsageData(_ shares: Bool) {
        defaults.set(shares, forKey: Self.key)
        apply()
    }

    /// Firebase starts with collection off (`Info.plist`), and follows the choice from then on. Ads storage is never
    /// granted: UVVA shows no ads.
    func apply() {
        let shares = sharesUsageData
        #if canImport(FirebaseAnalytics)
        guard FirebaseApp.app() != nil else { return }
        FirebaseAnalytics.Analytics.setAnalyticsCollectionEnabled(shares)
        FirebaseAnalytics.Analytics.setConsent([.analyticsStorage: shares ? .granted : .denied, .adStorage: .denied,
                              .adUserData: .denied, .adPersonalization: .denied])
        #endif
        #if canImport(FirebaseCrashlytics)
        guard FirebaseApp.app() != nil else { return }
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(shares)
        #endif
    }
}

#if canImport(FirebaseAnalytics)
/// Sends the catalog to Google Analytics for Firebase. Firebase itself drops everything while collection is off.
struct FirebaseAnalyticsService: Core.Analytics {
    func track(_ event: AnalyticsEvent) {
        let parameters = event.parameters.mapValues { value -> Any in
            switch value {
            case let .text(text): text
            case let .number(number): number
            }
        }
        FirebaseAnalytics.Analytics.logEvent(event.name, parameters: parameters.isEmpty ? nil : parameters)
    }

    func set(_ property: AnalyticsUserProperty) {
        FirebaseAnalytics.Analytics.setUserProperty(property.value, forName: property.name)
    }
}
#endif

/// Debug without Firebase: each event in the console, under the `analytics` category.
struct ConsoleAnalytics: Core.Analytics {
    private let logger = Logger(subsystem: "app.uvva", category: "analytics")

    func track(_ event: AnalyticsEvent) {
        let parameters = event.parameters.sorted { $0.key < $1.key }.map { key, value in
            switch value {
            case let .text(text): "\(key)=\(text)"
            case let .number(number): "\(key)=\(number)"
            }
        }.joined(separator: " ")
        logger.debug("\(event.name, privacy: .public) \(parameters, privacy: .public)")
    }

    func set(_ property: AnalyticsUserProperty) {
        logger.debug("user property \(property.name, privacy: .public)=\(property.value, privacy: .public)")
    }
}
