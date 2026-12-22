#if os(iOS)
import Foundation

/// CELLAR-R16g: the scanners' one camera, kept from one opening to the next: put together once, off the main thread,
/// then only started and stopped. Kept off while no scanner shows, it takes no battery and lights no camera sign.
///
/// Each scanner takes it by its own id. From the label to the wine list the next scanner takes it before the last one
/// is gone, so the last one giving it back stops nothing: the video runs on.
@MainActor
final class SharedLabelCamera {
    static let shared = SharedLabelCamera()

    private var camera: LabelCamera?
    private var making: Task<LabelCamera, Never>?
    private var holder: UUID?
    private var hasImage = false

    /// The camera, when it is already showing its picture: a scanner that opens over another starts with it.
    var showing: LabelCamera? { hasImage ? camera : nil }
    var isTaken: Bool { holder != nil }

    /// The camera, its video running; nil when the scanner gave it back meanwhile, or another took it.
    func take(_ id: UUID) async -> LabelCamera? {
        holder = id
        var taken = await made()
        if await !taken.run() {
            // One that no longer starts (the phone's media services were reset) is made again.
            if camera === taken { camera = nil }
            taken = await made()
            _ = await taken.run()
        }
        // Closed while it started: the stop may have gone before the start.
        if holder == nil { taken.stop() }
        return holder == id ? taken : nil
    }

    /// Its picture is on screen.
    func imageShown(_ id: UUID) { if holder == id { hasImage = true } }

    /// The scanner is gone: the camera stops, unless another scanner has taken it.
    func giveBack(_ id: UUID) {
        guard holder == id else { return }
        holder = nil
        hasImage = false
        camera?.stop()
        camera?.scanner.forget()
    }

    private func made() async -> LabelCamera {
        if let camera { return camera }
        let task = making ?? Task.detached(priority: .userInitiated) { LabelCamera() }
        making = task
        let made = await task.value
        making = nil
        if let camera { return camera }
        camera = made
        return made
    }
}
#endif
