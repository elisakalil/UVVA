import CoreGraphics
import Foundation

/// The bento of the grid: each match has its own card width, and the wines are arranged so the widths fit (CELLAR-R06).
/// Pure: it only decides the order of the cards, which share a row and how big they are.
enum CellarMosaic {
    /// The share of the row a card takes, in percent, set by its match.
    enum Size: Int, CaseIterable, Sendable {
        /// Below 30%.
        case third = 30
        /// 30% to 44%.
        case small = 40
        /// 45% to 59%, or no match to compare.
        case half = 50
        /// 60% to 69%.
        case large = 60
        /// 70% to 77%.
        case wide = 70
        /// Above 77%: always the whole row, and the only size that ever takes it.
        case full = 100

        init(percent: Int?) {
            guard let percent else { self = .half; return }
            switch percent {
            case 78...: self = .full
            case 70...77: self = .wide
            case 60...69: self = .large
            case 45...59: self = .half
            case 30...44: self = .small
            default: self = .third
            }
        }
    }

    enum Row: Equatable, Identifiable {
        case full(CellarItemUIModel)
        case pair(CellarItemUIModel, CellarItemUIModel)
        /// Only ever the last row: the card left when the smaller ones are an odd count.
        case last(CellarItemUIModel)

        var id: String {
            switch self {
            case let .full(item), let .last(item): item.id
            case let .pair(first, second): "\(first.id)|\(second.id)"
            }
        }
    }

    static func size(_ item: CellarItemUIModel) -> Size { Size(percent: item.matchPercent) }

    /// The wines in the order the grid shows them. The fit comes first: every pair that adds up to a whole row is made,
    /// then the rest pair with whatever comes closest. Between equal fits the most recent wine wins, and each row sits
    /// where its most recent wine would. A card with no partner left goes to the end.
    static func arrange(_ items: [CellarItemUIModel]) -> [CellarItemUIModel] {
        let sizes = items.map(size)
        var partners: [Int: Int] = [:]
        var left = items.indices.filter { sizes[$0] != .full }

        // Exact fits: each card takes the most recent one waiting for its size.
        var waiting: [Int: [Int]] = [:]
        var heads: [Int: Int] = [:]
        for index in left {
            let share = sizes[index].rawValue
            let wanted = 100 - share
            let head = heads[wanted, default: 0]
            if let queue = waiting[wanted], head < queue.count {
                partners[queue[head]] = index
                heads[wanted] = head + 1
            } else {
                waiting[share, default: []].append(index)
            }
        }
        let paired = Set(partners.keys).union(partners.values)
        left.removeAll { paired.contains($0) }

        // The rest: the closest to a whole row.
        while left.count > 1 {
            let first = left.removeFirst()
            let misfit = { (position: Int) in abs(100 - sizes[first].rawValue - sizes[left[position]].rawValue) }
            // `min` keeps the first of equals: the most recent.
            guard let best = left.indices.min(by: { misfit($0) < misfit($1) }) else { break }
            partners[first] = left.remove(at: best)
        }

        var arranged: [CellarItemUIModel] = []
        for index in items.indices {
            if sizes[index] == .full {
                arranged.append(items[index])
            } else if let partner = partners[index] {
                arranged += [items[index], items[partner]]
            }
        }
        return arranged + left.map { items[$0] }
    }

    /// The rows of wines already arranged. While more are loading (`isComplete` false), a card whose partner is not
    /// here yet waits for it.
    static func rows(_ arranged: [CellarItemUIModel], isComplete: Bool) -> [Row] {
        var rows: [Row] = []
        var waiting: CellarItemUIModel?
        for item in arranged {
            if size(item) == .full {
                rows.append(.full(item))
            } else if let first = waiting {
                rows.append(.pair(first, item))
                waiting = nil
            } else {
                waiting = item
            }
        }
        if isComplete, let waiting { rows.append(.last(waiting)) }
        return rows
    }

    /// The height of a row for a page `width` wide: a wide rectangle for a whole row, a little
    /// lower for every other.
    static func height(_ row: Row, width: CGFloat) -> CGFloat {
        if case .full = row { return (width * 0.62).rounded() }
        return (width * 0.56).rounded()
    }

    /// The width of a card with a row to itself, or the last one, with the row's remainder left open.
    static func width(_ size: Size, width: CGFloat, spacing: CGFloat) -> CGFloat {
        size == .full ? width : ((width - spacing) * CGFloat(size.rawValue) / 100).rounded()
    }

    /// The widths of a pair: their own sizes when they add up to a whole row, else in the same proportion, so the row
    /// is always filled.
    static func widths(_ first: Size, _ second: Size, width: CGFloat, spacing: CGFloat) -> (CGFloat, CGFloat) {
        let available = width - spacing
        let share = CGFloat(first.rawValue) / CGFloat(first.rawValue + second.rawValue)
        let firstWidth = (available * share).rounded()
        return (firstWidth, available - firstWidth)
    }
}
