import Foundation

/// A price as the list writes it (WINELIST-R04): "42 €", "R$ 180", "$42". A list that prints no currency is read in
/// the phone's, as its settings write it (WINELIST-R06): the number alone says nothing of what it costs.
struct WineListPriceFormat {
    var currency: String?
    var locale = Locale.current

    func text(_ price: Double) -> String {
        let whole = price == price.rounded()
        let number = whole ? String(Int(price)) : price.formatted(.number.precision(.fractionLength(2)))
        switch currency {
        case "€": return "\(number) €"
        case "R$": return "R$ \(number)"
        case let symbol?: return "\(symbol)\(number)"
        case nil:
            guard let code = locale.currency?.identifier else { return number }
            return price.formatted(.currency(code: code).locale(locale).precision(.fractionLength(whole ? 0 : 2)))
        }
    }
}
