import QuartzCore

/// Waits for the screen's next frame. A change made before the wait has been laid out and handed to the render server
/// by the time it resumes: the next display tick only comes once the main thread is free again.
@MainActor
public enum DisplayFrame {
    public static func next() async {
        await withCheckedContinuation { continuation in
            FrameWaiter(continuation).start()
        }
    }
}

/// One tick of a display link, then gone. The display link holds it until the tick.
@MainActor
private final class FrameWaiter: NSObject {
    private var continuation: CheckedContinuation<Void, Never>?
    private var link: CADisplayLink?

    init(_ continuation: CheckedContinuation<Void, Never>) {
        self.continuation = continuation
    }

    func start() {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick() {
        link?.invalidate()
        link = nil
        continuation?.resume()
        continuation = nil
    }
}
