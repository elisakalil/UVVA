import Core
import Foundation

/// What a band of an axis asks for, in plain words, to follow "You both like" (FRI-R12, R19): "tannin in measure".
/// For beginners: what it feels like in the glass, not the term.
public enum AxisLikes {
    public static func clause(_ axis: PalateAxis, _ band: AxisBand) -> String {
        switch (axis, band) {
        case (.acidity, .low): String(localized: "soft wines, low in acidity", bundle: .module)
        case (.acidity, .middle): String(localized: "acidity in measure", bundle: .module)
        case (.acidity, .high): String(localized: "lively acidity that makes your mouth water", bundle: .module)
        case (.fruit, .low): String(localized: "subtle fruit", bundle: .module)
        case (.fruit, .middle): String(localized: "fruit in measure", bundle: .module)
        case (.fruit, .high): String(localized: "fruit that stands out in the glass", bundle: .module)
        case (.body, .low): String(localized: "light wines", bundle: .module)
        case (.body, .middle): String(localized: "a medium body", bundle: .module)
        case (.body, .high): String(localized: "full-bodied wines", bundle: .module)
        case (.tannin, .low): String(localized: "wines that barely grip the mouth", bundle: .module)
        case (.tannin, .middle): String(localized: "tannin in measure", bundle: .module)
        case (.tannin, .high): String(localized: "firm tannin that dries the mouth", bundle: .module)
        case (.sweetness, .low): String(localized: "dry wines", bundle: .module)
        case (.sweetness, .middle): String(localized: "a touch of sweetness", bundle: .module)
        case (.sweetness, .high): String(localized: "sweet wines", bundle: .module)
        case (.oak, .low): String(localized: "little oak", bundle: .module)
        case (.oak, .middle): String(localized: "a touch of oak", bundle: .module)
        case (.oak, .high): String(localized: "pronounced oak, with vanilla and toast", bundle: .module)
        case (.spice, .low): String(localized: "little spice", bundle: .module)
        case (.spice, .middle): String(localized: "a touch of spice", bundle: .module)
        case (.spice, .high): String(localized: "spicy wines, with pepper", bundle: .module)
        case (.floral, .low): String(localized: "little floral aroma", bundle: .module)
        case (.floral, .middle): String(localized: "a floral touch", bundle: .module)
        case (.floral, .high): String(localized: "very floral wines", bundle: .module)
        }
    }
}
