#if os(iOS)
import DesignSystem
import os
import SwiftUI

/// CELLAR-R16g: a scanner's screen, there at once, the grape curtain running down it from its first moment: for a second,
/// or longer while the camera's first picture has not arrived. Then it goes softly. The camera is made and started off the main thread, and kept from one scanner
/// to the next (`SharedLabelCamera`): over a camera already showing, there is no curtain at all. `content` comes in once
/// the video runs, so placing the preview never waits for the session.
struct CameraGate<Content: View>: View {
    /// The person allows the camera: until then it only waits.
    var isAllowed: Bool
    @ViewBuilder var content: (LabelCamera) -> Content

    @State private var id = UUID()
    @State private var camera: LabelCamera?
    @State private var isOpen: Bool
    /// When the screen first showed: the curtain's second counts from there.
    @State private var appeared: ContinuousClock.Instant?

    /// However quick the camera is, the curtain is seen, not glimpsed.
    private static var shortestCurtain: Duration { .seconds(1) }
    /// The curtain is on screen before the main thread is taken.
    private static var curtainShown: Duration { .milliseconds(100) }
    /// The picture comes through the dark, and the grapes go more slowly over it.
    private static var groundFade: Double { 0.9 }
    private static var curtainFade: Double { 1.4 }
    /// A camera that runs and sends no picture: the screen opens all the same.
    private static var longestWait: Duration { .milliseconds(1500) }

    init(isAllowed: Bool, @ViewBuilder content: @escaping (LabelCamera) -> Content) {
        self.isAllowed = isAllowed
        self.content = content
        let showing = SharedLabelCamera.shared.showing
        _camera = State(initialValue: showing)
        _isOpen = State(initialValue: showing != nil)
    }

    var body: some View {
        ZStack {
            NotePalette.cameraGround.ignoresSafeArea()
            if let camera { content(camera) }
            if !isOpen {
                NotePalette.cameraGround
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(.opacity.animation(.easeInOut(duration: Self.groundFade)))
                // Apart from its ground, and gone after it: the last bunches still fall over the picture as they fade.
                SteadyGrapeCurtain()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(.opacity.animation(.easeInOut(duration: Self.curtainFade)))
            }
        }
        .onAppear { if appeared == nil { appeared = .now } }
        .task(id: isAllowed) { await open() }
        .onDisappear { SharedLabelCamera.shared.giveBack(id) }
    }

    private func open() async {
        guard isAllowed else { return }
        let start = ContinuousClock.now
        async let taking = SharedLabelCamera.shared.take(id)
        // The spell checker's dictionaries, when the app had no quiet moment to open them: they hold the main thread, so
        // the curtain, which moves without it, is let on screen first.
        if !SpellingDictionary.shared.isWarm {
            try? await Task.sleep(for: Self.curtainShown)
            await SpellingDictionary.shared.warm()
        }
        guard let taken = await taking, !Task.isCancelled else { return }
        let running = ContinuousClock.now
        camera = taken
        await taken.nextImage(within: Self.longestWait)
        guard !Task.isCancelled else { return }
        SharedLabelCamera.shared.imageShown(id)
        Logger(subsystem: "app.uvva", category: "camera")
            .info("Scanner: video after \(start.duration(to: running), privacy: .public), picture after \(start.duration(to: .now), privacy: .public)")
        guard !isOpen else { return }
        if let appeared { try? await Task.sleep(until: appeared + Self.shortestCurtain, clock: .continuous) }
        guard !Task.isCancelled else { return }
        withAnimation { isOpen = true }
    }
}
#endif
