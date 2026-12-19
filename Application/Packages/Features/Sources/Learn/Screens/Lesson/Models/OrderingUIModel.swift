import Foundation

/// ordering as a tile bank: the answer's numbered places on top, the shuffled tiles below.
struct OrderingUIModel: Equatable {
    var prompt: String
    /// The tiles placed, in the answer's order; `key` is the item, `state` turns right or wrong after the check.
    var placed: [OptionUIModel]
    /// How many places the answer has.
    var total: Int
    /// Every tile, in the bank's shuffled order; `key` is the item.
    var bank: [OptionUIModel]
    /// Items already placed: they leave the bank.
    var placedKeys: Set<Int>
    var isChecked: Bool
}
