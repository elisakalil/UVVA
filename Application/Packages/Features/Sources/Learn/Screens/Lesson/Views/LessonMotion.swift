import SwiftUI

/// The small movements of the lesson, each one quiet and each one dropped under Reduce Motion.
extension View {
    /// A right answer breathes once, from its leading edge, when it turns right.
    func lessonBreath(_ isOn: Bool) -> some View { modifier(LessonBreath(isOn: isOn)) }

    /// A term that is not a pair leans aside a few points and settles: a nudge, never a shake.
    func lessonNudge(_ isOn: Bool) -> some View { modifier(LessonNudge(isOn: isOn)) }

    /// Rises a little into place, after `delay`, when it first appears.
    func lessonRise(_ isShown: Bool, delay: Double = 0) -> some View { modifier(LessonRise(isShown: isShown, delay: delay)) }
}

private struct LessonBreath: ViewModifier {
    var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.keyframeAnimator(initialValue: 1.0, trigger: isOn) { view, scale in
                view.scaleEffect(scale, anchor: .leading)
            } keyframes: { _ in
                CubicKeyframe(isOn ? 1.02 : 1, duration: 0.18)
                SpringKeyframe(1, duration: 0.45, spring: .smooth)
            }
        }
    }
}

private struct LessonNudge: ViewModifier {
    var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.keyframeAnimator(initialValue: 0.0, trigger: isOn) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                CubicKeyframe(isOn ? 3 : 0, duration: 0.09)
                SpringKeyframe(0, duration: 0.35, spring: .snappy)
            }
        }
    }
}

private struct LessonRise: ViewModifier {
    var isShown: Bool
    var delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 8)
            .animation(.easeOut(duration: 0.32).delay(delay), value: isShown)
    }
}

extension View {
    /// A wrong answer shakes side to side, like a head saying no.
    func lessonShake(_ isOn: Bool) -> some View { modifier(LessonShake(isOn: isOn)) }

    /// Pops in from small to a touch over size, then settles: a right answer landing.
    func lessonPop(_ isShown: Bool, delay: Double = 0) -> some View { modifier(LessonPop(isShown: isShown, delay: delay)) }
}

private struct LessonShake: ViewModifier {
    var isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.keyframeAnimator(initialValue: 0.0, trigger: isOn) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                LinearKeyframe(isOn ? -9 : 0, duration: 0.06)
                LinearKeyframe(isOn ? 8 : 0, duration: 0.08)
                LinearKeyframe(isOn ? -6 : 0, duration: 0.08)
                LinearKeyframe(isOn ? 4 : 0, duration: 0.07)
                SpringKeyframe(0, duration: 0.25, spring: .snappy)
            }
        }
    }
}

private struct LessonPop: ViewModifier {
    var isShown: Bool
    var delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(isShown || reduceMotion ? 1 : 0.4)
            .opacity(isShown ? 1 : 0)
            .animation(.spring(duration: 0.45, bounce: 0.55).delay(delay), value: isShown)
    }
}

/// Every tappable surface of the lesson sinks a little under the finger and springs back.
struct LessonPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}
