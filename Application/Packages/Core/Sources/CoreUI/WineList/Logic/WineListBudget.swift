import Foundation

/// "A bottle, up to" (WINELIST-R06): two limits from the list's own prices, at a third and two thirds of the way up,
/// rounded up to a round number, and no limit. Behind the "+", the limits at every sixth of the way. A list without
/// two prices asks nothing.
enum WineListBudget {
    static func options(prices: [Double]) -> [Double] {
        limits(prices: prices, at: [1.0 / 3, 2.0 / 3])
    }

    private static func limits(prices: [Double], at shares: [Double]) -> [Double] {
        let sorted = Set(prices).sorted()
        guard sorted.count >= 2 else { return [] }
        let at: (Double) -> Double = { share in sorted[min(sorted.count - 1, Int(Double(sorted.count - 1) * share))] }
        return Array(Set(shares.map { round(at($0)) })).sorted()
            .filter { $0 < (sorted.last ?? 0) }
    }

    /// The slider of the budget's sheet: from the cheapest bottle to the dearest, rounded up.
    static func range(prices: [Double]) -> ClosedRange<Double>? {
        guard let low = prices.min(), let high = prices.max(), high > low else { return nil }
        let lower = round(low)
        let upper = max(round(high), lower + step(lower))
        return lower...upper
    }

    /// The slider's step around `price`: the step its limits are rounded to.
    static func step(_ price: Double) -> Double { price < 100 ? 5 : price < 300 ? 10 : 50 }

    /// Up to the next 5 under 100, 10 under 300, 50 above.
    static func round(_ price: Double) -> Double {
        let step = step(price)
        return (price / step).rounded(.up) * step
    }
}
