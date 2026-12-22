import Foundation

/// The catalog prepared for reading labels, kept as one file (ARCHITECTURE §4.7): every wine and the vocabulary of
/// grapes, places and producers built from them. Opening it is a decode, not a build: the scanner finds the catalog
/// ready from its first frame. One ships in the app, made at build time from the catalog's seed; the app writes its
/// own after a sync or a scan changes the wines, and reads that one from then on.
public struct LabelCatalogPack: Codable, Sendable {
    /// The format; a pack of another format is ignored.
    public static let format = 1

    public var format: Int
    /// The catalog's revision it was made from (`LabelCatalogRepository.catalogRevision`), or "seed-…" for the one
    /// in the app.
    public var revision: String
    public var wines: [CatalogWineData]
    public var vocabulary: LabelVocabulary

    public init(revision: String, wines: [Wine]) {
        format = Self.format
        self.revision = revision
        self.wines = wines.map { CatalogWineData($0) }
        vocabulary = LabelVocabulary(wines: wines)
    }

    public init(revision: String, catalog: [CatalogWineData]) {
        format = Self.format
        self.revision = revision
        wines = catalog
        vocabulary = LabelVocabulary(wines: catalog.map(\.wine))
    }

    /// The pack as stored: JSON, compressed.
    public func encoded() throws -> Data {
        let json = try JSONEncoder().encode(self)
        return try (json as NSData).compressed(using: .zlib) as Data
    }

    /// Nil when the data is not a pack of this format.
    public static func decoded(_ data: Data) -> LabelCatalogPack? {
        guard let json = try? (data as NSData).decompressed(using: .zlib) as Data,
              let pack = try? JSONDecoder().decode(LabelCatalogPack.self, from: json),
              pack.format == format else { return nil }
        return pack
    }
}
