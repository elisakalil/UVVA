import Foundation

/// The handle (`@elisa`), what friends find a person by when they are not in the address book (YOU-R14b, FRI-R07c).
/// From 3 to 20 characters: lowercase letters, digits, `.` and `_`, starting with a letter or a digit, with no `.` at
/// the end and no two in a row. Unique across UVVA, without regard to case or accents.
public enum Handle {
    public static let minLength = 3
    public static let maxLength = 20
    /// How long a handle let go stays with its owner before anyone else can take it, so no one poses as them.
    public static let cooldown: TimeInterval = 30 * 24 * 60 * 60

    /// Names that would read as UVVA speaking, or that anyone could mistake for a role.
    static let reserved: Set<String> = [
        "uvva", "uvva.app", "uvvaapp", "admin", "administrator", "support", "suporte", "help", "ajuda", "staff",
        "team", "equipe", "official", "oficial", "root", "system", "sistema", "security", "seguranca", "privacy",
        "about", "settings", "invite", "convite", "friends", "amigos", "sommelier", "null", "undefined", "me", "you",
    ]

    public enum Problem: Error, Equatable, Sendable {
        case tooShort, tooLong, invalidCharacters, reserved
    }

    /// As it is stored and compared: without the `@`, in lowercase, without accents ("@Élisa" → "elisa").
    public static func normalized(_ text: String) -> String {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasPrefix("@") { text.removeFirst() }
        return text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
            .lowercased()
    }

    /// What is wrong with a normalized handle; nil when it is good.
    public static func problem(with handle: String) -> Problem? {
        if handle.count < minLength { return .tooShort }
        if handle.count > maxLength { return .tooLong }
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789._")
        guard handle.allSatisfy(allowed.contains),
              let first = handle.first, first.isLetter || first.isNumber,
              !handle.hasSuffix("."), !handle.contains("..") else { return .invalidCharacters }
        if reserved.contains(handle) { return .reserved }
        return nil
    }

    public static func isValid(_ handle: String) -> Bool { problem(with: handle) == nil }

    /// The handles to try for a name, best first: the first name, the first and last names, then the first name with
    /// the given numbers ("elisa", "elisa.kalil", "elisakalil", "elisa27"…). Only valid ones, each once.
    public static func suggestions(for name: String, numbers: [Int]) -> [String] {
        let words = normalized(name)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .map { $0.filter { $0.isASCII && ($0.isLetter || $0.isNumber) } }
            .filter { !$0.isEmpty }
        let first = String((words.first ?? "uvva").prefix(maxLength - 5))
        var candidates = [first]
        if words.count > 1, let last = words.last {
            candidates += [String((first + "." + last).prefix(maxLength)), String((first + last).prefix(maxLength))]
        }
        candidates += numbers.map { first + String($0) }
        var seen = Set<String>()
        return candidates.filter { isValid($0) && seen.insert($0).inserted }
    }

    /// Two numbers of two digits, then two of four, so a common name still finds a free handle in a few tries.
    public static func randomNumbers() -> [Int] {
        [Int.random(in: 10...99), Int.random(in: 10...99), Int.random(in: 1000...9999), Int.random(in: 1000...9999)]
    }
}
