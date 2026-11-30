#if os(iOS)
import DesignSystem
import SwiftUI

/// "A bottle, up to" behind its "+" (WINELIST-R06): only a slider over the list's own prices, from the cheapest bottle
/// to the dearest, in the steps the limits are rounded to, with the limit it is on read above it, and "Use this limit".
/// Ink on parchment, as the questions.
struct WineListBudgetSheet: View {
    var range: ClosedRange<Double>
    var current: Double?
    var valueText: (Double) -> String
    var priceText: (Double) -> String
    var useText: String
    var accessibilityTitle: String
    var onChoose: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var value: Double = 0

    private let ink = UVVAColor.mossDeep
    private var step: Double { WineListBudget.step(range.lowerBound) }

    var body: some View {
        VStack(spacing: 0) {
            Text(valueText(value))
                .font(UVVAFont.sans(34, .ultraLight))
                .tracking(-0.8)
                .contentTransition(.numericText(value: value))
                .animation(.snappy(duration: 0.2), value: value)
                .accessibilityHidden(true)
            Slider(value: $value, in: range, step: step) {
                Text(accessibilityTitle)
            } minimumValueLabel: {
                Text(priceText(range.lowerBound)).font(UVVAFont.sans(11)).foregroundStyle(ink.opacity(0.62))
            } maximumValueLabel: {
                Text(priceText(range.upperBound)).font(UVVAFont.sans(11)).foregroundStyle(ink.opacity(0.62))
            }
            .tint(ink)
            .accessibilityValue(valueText(value))
            .padding(.top, 18)
            .sensoryFeedback(.selection, trigger: value)
            Spacer(minLength: 24)
            WineSheetButton(title: useText, style: .filled) {
                onChoose(value)
                dismiss()
            }
            .padding(.bottom, 14)
        }
        .padding(.horizontal, 26)
        .padding(.top, 36)
        .foregroundStyle(ink)
        .preferredColorScheme(.light)
        .presentationDetents([.height(250)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(UVVAColor.parchment)
        .onAppear { value = clamped(current ?? (range.lowerBound + range.upperBound) / 2) }
    }

    /// On the slider's steps, inside the list's prices.
    private func clamped(_ price: Double) -> Double {
        let stepped = range.lowerBound + ((price - range.lowerBound) / step).rounded() * step
        return min(range.upperBound, max(range.lowerBound, stepped))
    }
}
#endif
