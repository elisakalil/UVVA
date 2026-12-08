#if os(iOS)
import DesignSystem
import SwiftUI
import UIKit

/// The shutter of the label camera (CELLAR-R16, R17), in the shape of what it does: a white disc takes the front
/// photo, a red dot starts recording the back label, and a red square stops it, its ring filling as lines are read.
/// Once the count stops growing, the square beats: it is time to stop.
struct CaptureShutter: View {
    enum Mode { case photo, record, recording }

    var mode: Mode
    /// How far the recording has got, 0 to 1.
    var progress: Double
    var isSettled: Bool
    var isBusy: Bool

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(UVVAColor.creamFill.opacity(mode == .recording ? 0.25 : 1), lineWidth: 1.5)
            Circle()
                .inset(by: 1.5)
                .trim(from: 0, to: mode == .recording ? max(0.02, progress) : 0)
                .stroke(NotePalette.record, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.35), value: progress)
            RoundedRectangle(cornerRadius: mode == .recording ? 7 : 29)
                .fill(mode == .photo ? UVVAColor.creamFill : NotePalette.record)
                .frame(width: side, height: side)
                .phaseAnimator([1.0, 1.16]) { inner, scale in
                    inner.scaleEffect(isSettled && mode == .recording ? scale : 1)
                } animation: { _ in .easeInOut(duration: 0.5) }
                .opacity(isBusy ? 0.5 : 1)
        }
        .frame(width: 72, height: 72)
        .animation(.spring(duration: 0.35, bounce: 0.25), value: mode)
        .contentShape(Circle())
    }

    private var side: CGFloat {
        switch mode {
        case .photo: 58
        case .record: 50
        case .recording: 26
        }
    }
}

/// "REC 0:04" at the top of the frame while the back label is recorded, its dot beating.
struct CaptureRecordingBadge: View {
    var start: Date
    var text: String

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20)) { context in
            let elapsed = max(0, context.date.timeIntervalSince(start))
            let beat = (sin(elapsed * .pi * 1.6) + 1) / 2
            HStack(spacing: 6) {
                Circle()
                    .fill(NotePalette.record)
                    .frame(width: 7, height: 7)
                    .opacity(0.3 + 0.7 * beat)
                Text(text).font(UVVAFont.sans(9, .semibold)).tracking(2.3)
                Text(Duration.seconds(Int(elapsed)).formatted(.time(pattern: .minuteSecond)))
                    .font(UVVAFont.sans(10))
                    .monospacedDigit()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(NotePalette.cameraGround.opacity(0.6), in: Capsule())
        }
    }
}

/// A line of light that sweeps the frame up and down: the camera is reading what is inside it.
///
/// Drawn by Core Animation, not by SwiftUI frame after frame: the render server moves it on its own, so it keeps
/// going while the main thread is busy, as it is at the end of a recording and while the label is read.
struct CaptureScanSweep: UIViewRepresentable {
    var color: Color

    func makeUIView(context: Context) -> CaptureScanSweepView {
        CaptureScanSweepView()
    }

    func updateUIView(_ view: CaptureScanSweepView, context: Context) {
        view.color = UIColor(color)
    }
}

/// The line and its glow, going down and up the frame for as long as it shows.
final class CaptureScanSweepView: UIView {
    /// From the top to the bottom of the frame: a full sweep down and up takes twice as long.
    private static let pass: CFTimeInterval = 1.4
    private static let glowHeight: CGFloat = 80
    private static let animationKey = "sweep"

    private let sweep = CALayer()
    private let glow = CAGradientLayer()
    private let line = CALayer()
    /// The height the running animation was made for.
    private var sweptHeight: CGFloat = 0

    var color: UIColor = .white {
        didSet { if color != oldValue { applyColor() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        line.shadowOffset = .zero
        line.shadowRadius = 6
        line.shadowOpacity = 1
        sweep.addSublayer(glow)
        sweep.addSublayer(line)
        layer.addSublayer(sweep)
        applyColor()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sweep.bounds = CGRect(x: 0, y: 0, width: bounds.width, height: Self.glowHeight)
        sweep.position = CGPoint(x: bounds.midX, y: 0)
        glow.frame = sweep.bounds
        line.frame = CGRect(x: 0, y: (Self.glowHeight - 1.5) / 2, width: bounds.width, height: 1.5)
        CATransaction.commit()
        if bounds.height != sweptHeight { startSweeping() }
    }

    /// Core Animation drops a layer's animations when its view leaves the window: back on screen, it starts again.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, sweep.animation(forKey: Self.animationKey) == nil { startSweeping() }
    }

    /// Down and back up, eased at each end as the bottle's turn is.
    private func startSweeping() {
        sweptHeight = bounds.height
        sweep.removeAnimation(forKey: Self.animationKey)
        guard bounds.height > 0 else { return }
        let animation = CABasicAnimation(keyPath: "position.y")
        animation.fromValue = 0
        animation.toValue = bounds.height
        animation.duration = Self.pass
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.isRemovedOnCompletion = false
        sweep.add(animation, forKey: Self.animationKey)
    }

    private func applyColor() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glow.colors = [0, 0.28, 0].map { color.withAlphaComponent($0).cgColor }
        line.backgroundColor = color.cgColor
        line.shadowColor = color.cgColor
        CATransaction.commit()
    }
}

/// The three steps of the reading as icons on a line (CELLAR-R17): each lights up as it starts and takes a tick as it
/// ends, with what it is doing underneath.
struct CaptureReadingStages: View {
    var stage: LabelReadStage?
    var isDone: Bool
    var resources: NewNoteResourcesUIModel

    private var current: LabelReadStage { stage ?? .text }
    private var caption: String { isDone ? resources.readingDoneText : resources.readingStageText(stage) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                ForEach(LabelReadStage.allCases, id: \.self) { step in
                    let isPast = isDone || step < current
                    let isNow = !isDone && step == current
                    if step != .text {
                        Rectangle()
                            .fill(UVVAColor.creamFill.opacity(isPast || isNow ? 0.6 : 0.16))
                            .frame(height: 0.75)
                    }
                    Image(systemName: isPast ? "checkmark" : resources.readingStageIcon(step))
                        .font(.system(size: 14, weight: .light))
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.pulse, isActive: isNow)
                        .frame(width: 38, height: 38)
                        .background(UVVAColor.creamFill.opacity(isNow ? 0.16 : 0), in: Circle())
                        .overlay {
                            Circle().strokeBorder(UVVAColor.creamFill.opacity(isPast || isNow ? 0.7 : 0.22),
                                                  lineWidth: 0.75)
                        }
                        .opacity(isPast || isNow ? 1 : 0.4)
                }
            }
            Text(caption.uppercased())
                .font(UVVAFont.sans(9))
                .tracking(2.3)
                .opacity(0.75)
                .id(caption)
                .transition(.push(from: .bottom).combined(with: .opacity))
        }
        .animation(.easeOut(duration: 0.3), value: stage)
        .animation(.easeOut(duration: 0.3), value: isDone)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
#endif
