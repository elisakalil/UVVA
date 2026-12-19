import SwiftUI

public extension EnvironmentValues {
    /// What a `ShareScreen` shares (`map`, `certificate`, `lesson`, `table`, `invite`), set where it is presented.
    @Entry var shareContent: String?
    /// Told of each share: what, and how (`story`, `whatsapp`, `image`). The app sets it at the root and sends it to
    /// analytics (PLANO-ANALYTICS §5.1); DesignSystem knows nothing of them.
    @Entry var shareTracker: @MainActor (_ content: String, _ method: String) -> Void = { _, _ in }
}
