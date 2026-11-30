import Foundation

/// The wines of a photo of a wine list (WINELIST-R04), without a network: the runs of text put back into rows, the
/// rows into sections, and each priced row into a wine with the lines that go with it.
///
/// Lists print the lines around a wine in one of two ways: the name with the price, then the grape and region under
/// it; or the name alone, then the grape and region with the price. Each section votes on which, by its first wine.
/// The name is the wine's title as the list prints it: the first line of its block, with the line under it when the
/// title wraps ("Tempos de Góes Reserva Sauvignon" / "Blanc 2021"). Lines of a serving ("Taça (150 ml) …… 33",
/// "Garrafa (750 ml) …… 120", "Dose (50 ml) …… 55") are prices of the wine above, never a wine: the largest counts.
public enum WineListParser {
    /// A row that is mostly sentence is a description, kept only as a detail.
    static let longLine = 14

    public static func entries(in lines: [WineListLine]) -> [WineListEntry] {
        contents(in: lines).entries
    }

    /// The wines of the page and the headings it prints over them.
    public static func contents(in lines: [WineListLine]) -> WineListContents {
        let rows = columns(lines).flatMap(rows)
        let entries = rows.contains { $0.price != nil } ? priced(rows) : unpriced(rows)
        let headings = rows.filter { $0.sectionType != nil || $0.isWineHeading }.map(\.text)
        return WineListContents(entries: entries, wineHeadings: headings, rowCount: rows.count)
    }

    public static func currency(in lines: [WineListLine]) -> String? {
        WineListPrice.currency(in: lines.map(\.text))
    }

    // MARK: Rows

    struct Row: Equatable {
        var text: String
        var price: Double?
        var height: Double
        var sectionType: String? { price == nil ? WineListSection.type(of: text) : nil }
        var hasLetters: Bool { text.filter(\.isLetter).count >= 3 }
        var isFiller: Bool { WineListSection.isFiller(text) }
        /// "Refrigerantes", "Sobremesas": the rows under it are not wines.
        var isOtherHeading: Bool { price == nil && WineListSection.isOther(text) }
        /// "Carta de vinhos", "Vinhos a copo": wines again, of no type.
        var isWineHeading: Bool { price == nil && WineListSection.isWineHeading(text) }
        /// "Doces (Sweet)", "Sobremesas": sweet wines on a wine list, desserts on a menu.
        var isSweetHeading: Bool { price == nil && sectionType == nil && WineListSection.isSweet(text) }
        var isHeading: Bool { sectionType != nil || isOtherHeading || isWineHeading || isSweetHeading }
        /// "Taça (150 ml)", "Garrafa (750 ml)": a price of the wine above.
        var isServing: Bool { WineListSection.isServing(text) }
    }

    /// Two columns are read one after the other: the left one, then the right. A list is in two columns when a good
    /// part of its words sit wholly on each side and almost none cross the middle.
    static func columns(_ lines: [WineListLine]) -> [[WineListLine]] {
        let worded = lines.filter { $0.text.filter(\.isLetter).count >= 3 }
        guard worded.count >= 6 else { return [lines] }
        let left = worded.filter { $0.maxX < 0.52 }.count
        let right = worded.filter { $0.minX > 0.48 }.count
        let crossing = worded.count - left - right
        let total = Double(worded.count)
        guard Double(left) / total >= 0.3, Double(right) / total >= 0.3, Double(crossing) / total < 0.15 else {
            return [lines]
        }
        let isLeft: (WineListLine) -> Bool = { $0.minX + $0.width / 2 < 0.5 }
        return [lines.filter(isLeft), lines.filter { !isLeft($0) }]
    }

    /// Runs of text whose middles are level make one row, read left to right.
    static func rows(_ lines: [WineListLine]) -> [Row] {
        let sorted = lines.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }.sorted { $0.midY < $1.midY }
        var groups: [[WineListLine]] = []
        for line in sorted {
            if let last = groups.last, let anchor = last.first,
               abs(line.midY - anchor.midY) < max(min(line.height, anchor.height) * 0.6, 0.004) {
                groups[groups.count - 1].append(line)
            } else {
                groups.append([line])
            }
        }
        var rows: [Row] = []
        for group in groups {
            let text = group.sorted { $0.minX < $1.minX }.map(\.text).joined(separator: " ")
            let split = WineListPrice.split(text)
            let height = group.map(\.height).max() ?? 0
            // A price read on a row of its own goes to the wine above it, when that one has none.
            if !split.text.contains(where: \.isLetter), let price = split.price {
                if let last = rows.last, last.price == nil, last.hasLetters, !last.isHeading {
                    rows[rows.count - 1].price = price
                }
                continue
            }
            rows.append(Row(text: split.text, price: split.price, height: height))
        }
        return rows
    }

    // MARK: Entries

    private struct Builder {
        var entries: [WineListEntry] = []
        var section: String?
        var sectionType: String?
        /// False under a heading of the rest of the menu, until the next wine heading.
        var isWine = true
        /// Under "Doces" or "Sobremesas", only the lines that say they are wine are: the Porto, not the pudding.
        var needsWineWords = false
        var position = 0

        mutating func heading(_ row: Row) {
            section = row.text
            sectionType = row.sectionType ?? (row.isSweetHeading ? WineListSection.sweetType : nil)
            isWine = !row.isOtherHeading || row.isSweetHeading
            needsWineWords = row.isSweetHeading
            position = 0
        }

        mutating func add(name: String, details: [String], price: Double?) {
            guard isWine, name.filter(\.isLetter).count >= 3, !WineListSection.isFiller(name),
                  !WineListSection.isServing(name) else { return }
            if needsWineWords, !WineListSection.saysWine(([name] + details).joined(separator: " ")) { return }
            position += 1
            entries.append(WineListEntry(name: name, details: details, price: price, section: section,
                                         sectionType: sectionType, position: position))
        }
    }

    private static func priced(_ rows: [Row]) -> [WineListEntry] {
        let detailsFollow = detailsFollowName(rows)
        var builder = Builder()
        /// The lines since the last price, when the name comes first: the title and what is said of the wine.
        var block: [String] = []
        var current: (name: String, details: [String], price: Double?)?
        func close() {
            if let wine = current { builder.add(name: wine.name, details: wine.details, price: wine.price) }
            current = nil
        }
        for row in rows {
            if row.isHeading {
                close()
                block = []
                builder.heading(row)
                continue
            }
            guard row.hasLetters, !row.isFiller else { continue }
            if let price = row.price {
                // "Garrafa (750 ml) …… 120" under "Taça (150 ml) …… 33": the same wine, by the bottle.
                if row.isServing, block.isEmpty {
                    if let wine = current { current?.price = max(wine.price ?? 0, price) }
                    continue
                }
                close()
                if detailsFollow || block.isEmpty {
                    current = (row.text, [], price)
                } else {
                    let title = titleLength(block)
                    let said = Array(block.dropFirst(title)) + (row.isServing ? [] : [row.text])
                    current = (block.prefix(title).joined(separator: " "), Array(said.prefix(3)), price)
                }
                block = []
            } else if detailsFollow, current != nil {
                if current!.details.count < 3 { current!.details.append(row.text) }
            } else if !detailsFollow {
                // The lines before a price: the title, then what is said of the wine.
                close()
                if isLong(row) || row.isServing { continue }
                block.append(row.text)
            }
        }
        close()
        return builder.entries
    }

    /// How many of a block's first lines are its title: the first, and the next one or two when the title wraps,
    /// that is when what is said of the wine starts right after them ("Vinho branco seco | 100% Sauvignon").
    static func titleLength(_ block: [String]) -> Int {
        guard let said = block.indices.dropFirst().first(where: { WineListSection.saysWhatItIs(block[$0]) }),
              said <= 2 else { return 1 }
        return said
    }

    /// Without prices, the rows in the larger type are the wines and the smaller ones say what each one is.
    private static func unpriced(_ rows: [Row]) -> [WineListEntry] {
        let worded = rows.filter { $0.hasLetters && !$0.isFiller && !$0.isHeading && !isLong($0) }
        let heights = worded.map(\.height).sorted()
        let median = heights.isEmpty ? 0 : heights[heights.count / 2]
        var builder = Builder()
        var current: (name: String, details: [String])?
        func close() {
            if let wine = current { builder.add(name: wine.name, details: wine.details, price: nil) }
            current = nil
        }
        for row in rows {
            if row.isHeading {
                close()
                builder.heading(row)
                continue
            }
            guard row.hasLetters, !row.isFiller else { continue }
            if row.height >= median * 0.9, !isLong(row) {
                close()
                current = (row.text, [])
            } else if current != nil, current!.details.count < 3 {
                current!.details.append(row.text)
            }
        }
        close()
        return builder.entries
    }

    /// Each section's first wine row votes: priced first means the details follow the name. Ties follow the name.
    private static func detailsFollowName(_ rows: [Row]) -> Bool {
        var follow = 0
        var lead = 0
        var waitingForFirst = true
        for row in rows {
            if row.isHeading {
                // The rest of the menu does not vote: a soda's price says nothing of how the wines are printed.
                waitingForFirst = !row.isOtherHeading && !row.isSweetHeading
                continue
            }
            guard waitingForFirst, row.hasLetters, !row.isFiller, !isLong(row) else { continue }
            waitingForFirst = false
            if row.price != nil { follow += 1 } else { lead += 1 }
        }
        return follow >= lead
    }

    private static func isLong(_ row: Row) -> Bool {
        row.text.split(whereSeparator: \.isWhitespace).count > longLine
    }
}
