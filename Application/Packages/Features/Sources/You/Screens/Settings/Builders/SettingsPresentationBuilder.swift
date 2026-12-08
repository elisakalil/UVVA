import Core
import Foundation

struct SettingsPresentationBuilder {
    func build(from content: YouContentModel) -> SettingsUIModel {
        let profile = content.profile
        let reminder = content.reminder
        let certificates = content.certificates
        let isPublic = profile?.mapIsPublic ?? true
        return SettingsUIModel(
            name: profile?.firstName ?? "",
            handle: profile?.handle.map { "@" + $0 } ?? String(localized: "Choose", bundle: .module),
            signedInWith: Self.providerNames(of: profile),
            phone: profile?.phone.map(Self.displayPhone) ?? String(localized: "Add", bundle: .module),
            photo: profile?.photo,
            reminder: reminder?.time ?? String(localized: "Set a time", bundle: .module),
            mapVisibility: isPublic ? String(localized: "Public", bundle: .module) : String(localized: "Friends", bundle: .module),
            tables: "\(content.savedTables.count)",
            certificates: "\(certificates.count)",
            canOpenCertificates: !certificates.isEmpty,
            canOpenTables: !content.savedTables.isEmpty,
            mapIsPublic: isPublic,
            mapPublicNote: isPublic
                ? String(localized: "Anyone with your link can see your palate map.", bundle: .module)
                : String(localized: "Only friends you share a table with can see your map.", bundle: .module)
        )
    }

    /// "Apple", or "Apple and Google" once a second login is connected to the account.
    static func providerNames(of profile: Profile?) -> String {
        guard let profile else { return "Apple" }
        var names: [String] = []
        for login in profile.logins {
            let name = login.provider == .google ? "Google" : "Apple"
            if !names.contains(name) { names.append(name) }
        }
        return names.formatted(.list(type: .and))
    }

    /// "+351 912 345 678"
    static func displayPhone(_ e164: String) -> String {
        let digits = String(e164.dropFirst())
        guard let country = PhoneCountries.all.filter({ digits.hasPrefix($0.callingCode) })
            .max(by: { $0.callingCode.count < $1.callingCode.count }) else { return e164 }
        return "+\(country.callingCode) " + PhoneNumber.grouped(String(digits.dropFirst(country.callingCode.count)))
    }

}
