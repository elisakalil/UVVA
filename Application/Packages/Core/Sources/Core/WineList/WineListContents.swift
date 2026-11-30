import Foundation

/// What the parser read on one photo (WINELIST-R04): the wines, and what tells whether the page is a wine list at all.
public struct WineListContents: Equatable, Sendable {
    public var entries: [WineListEntry]
    /// The wine headings as printed, "Tintos", "Carta de vinhos"; not "Refrigerantes".
    public var wineHeadings: [String]
    /// The rows of text on the page, headings and descriptions included.
    public var rowCount: Int

    public init(entries: [WineListEntry], wineHeadings: [String] = [], rowCount: Int = 0) {
        self.entries = entries
        self.wineHeadings = wineHeadings
        self.rowCount = rowCount
    }
}
