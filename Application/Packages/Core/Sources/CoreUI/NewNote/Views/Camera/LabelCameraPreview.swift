#if os(iOS)
import AVFoundation
import SwiftUI
import UIKit

/// What the back camera sees, filling its frame.
struct LabelCameraPreview: UIViewRepresentable {
    let camera: LabelCamera

    func makeUIView(context: Context) -> PreviewView { PreviewView(camera.previewLayer) }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        private let preview: AVCaptureVideoPreviewLayer

        init(_ preview: AVCaptureVideoPreviewLayer) {
            self.preview = preview
            super.init(frame: .zero)
            layer.addSublayer(preview)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            // Taken by the next scanner, over this one: its size is no longer this one's to set.
            guard preview.superlayer === layer else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            preview.frame = bounds
            CATransaction.commit()
        }
    }
}
#endif
