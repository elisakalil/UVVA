#if os(iOS)
@preconcurrency import AVFoundation
import UIKit

/// The back camera for the label photos: a live preview, a still at full size and, on the back label, its video read
/// frame after frame (`scanner`). Each photo is then made into two copies: a light one the Cellar keeps, and a sharp
/// one the label is read from. The session runs on its own queue, off the main thread, as AVFoundation asks.
final class LabelCamera: NSObject, @unchecked Sendable {
    /// The longest side of a kept photo, in pixels: light enough for iCloud.
    static let maxSide: CGFloat = 1800
    /// The longest side of the copy that is read: the camera's full 12 MP, so the small print of a back label
    /// stays tall enough for Vision (shrunk to 1800, it was a few pixels high and went unread).
    static let readingMaxSide: CGFloat = 4032

    let session = AVCaptureSession()
    /// What it sees, on screen. Joined to the session here, while it is empty: joined to a running one from the main
    /// thread, it held the main thread while the session was put together again.
    let previewLayer: AVCaptureVideoPreviewLayer
    /// Reads the back label off the video while it moves over it (CELLAR-R17).
    let scanner = LabelScanner()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "app.uvva.label-camera")
    private var isConfigured = false
    private var pending: CheckedContinuation<Data?, Never>?

    /// False in the simulator and on a device without a back camera.
    let isAvailable = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil

    override init() {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        super.init()
    }

    func start() {
        guard isAvailable else { return }
        queue.async { [self] in
            configureIfNeeded()
            if !session.isRunning { session.startRunning() }
        }
    }

    /// `start`, waiting until the video runs; false when it could not be started.
    func run() async -> Bool {
        guard isAvailable else { return true }
        return await withCheckedContinuation { continuation in
            queue.async { [self] in
                configureIfNeeded()
                if !session.isRunning { session.startRunning() }
                continuation.resume(returning: session.isRunning)
            }
        }
    }

    /// Waits for the next picture of the video, `limit` at most.
    func nextImage(within limit: Duration) async {
        guard isAvailable else { return }
        await scanner.nextFrame(within: limit)
    }

    /// The first question to the phone about its cameras in a run of the app is a slow one: asked in the background as
    /// the app opens, so that the first scanner does not wait for it. It turns no camera on and asks for no permission.
    static func warm() {
        Task.detached(priority: .utility) {
            _ = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    /// The photo as the camera took it, or nil when it could not take it. `LabelCamera.prepare` makes it into the
    /// two copies.
    func takePhoto() async -> Data? {
        guard isAvailable else { return nil }
        return await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard session.isRunning, pending == nil else {
                    continuation.resume(returning: nil)
                    return
                }
                pending = continuation
                output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            }
        }
    }

    private func configureIfNeeded() {
        guard !isConfigured,
              let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        if session.canAddOutput(scanner.output) { session.addOutput(scanner.output) }
        session.commitConfiguration()
        scanner.watch(device)
        isConfigured = true
    }

    private func finish(_ data: Data?) {
        queue.async { [self] in
            pending?.resume(returning: data)
            pending = nil
        }
    }

    /// The kept photo and the copy to read, both upright: drawing them bakes in the camera's orientation, which
    /// Vision would otherwise have to guess. Slow on a 12 MP photo: call it off the main thread.
    static func prepare(_ data: Data) -> LabelPhoto? {
        guard let kept = shrink(data), let reading = shrink(data, maxSide: readingMaxSide, quality: 0.9) else {
            return nil
        }
        return LabelPhoto(kept: kept, reading: reading)
    }

    /// A photo ready to draw, decoded off the main thread. Drawn from its data in a view's body, it was decoded again
    /// on the main thread each time the body ran: on the back label, with every frame the scan read.
    static func decoded(_ data: Data) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { UIImage(data: data)?.preparingForDisplay() }.value
    }

    static func shrink(_ data: Data, maxSide: CGFloat = maxSide, quality: CGFloat = 0.72) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}

/// A screen's camera, made the first time it is asked for. A view's `@State` default is built again every time the
/// view is, with each change of its parent, and only the first is kept: with `@State var camera = LabelCamera()`,
/// an `AVCaptureSession` was made and thrown away on the main thread each time, and the camera stuttered as it
/// opened. This holder costs nothing to throw away.
@MainActor
final class LabelCameraHolder {
    private(set) lazy var camera = LabelCamera()
}

/// A label photo in its two copies (CELLAR-R17).
struct LabelPhoto: Sendable {
    /// What the Cellar keeps and shows.
    var kept: Data
    /// What the label is read from, at full size.
    var reading: Data
}

extension LabelCamera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        finish(error == nil ? photo.fileDataRepresentation() : nil)
    }
}
#endif
