import Foundation

/// How a person signs in (ONB-R29): Sign in with Apple or with Google. Each gives its own account (D12).
public enum AuthProvider: String, Codable, Sendable {
    case apple, google
}
