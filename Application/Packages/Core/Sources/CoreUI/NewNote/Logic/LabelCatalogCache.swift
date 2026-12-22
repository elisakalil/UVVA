import Core
import Foundation
import Match
#if os(iOS)
import DesignSystem
#endif

/// The catalog prepared for label lookups: the index of names, the vocabulary of grapes and places, and every wine
/// for estimating a map (ARCHITECTURE §4.7).
///
/// It is opened, not built, on the scanner's path: from the pack this app wrote the last time the catalog changed,
/// or, before any, from the one the app ships (`LabelCatalogPack`). Whether the phone's catalog has changed since is
/// asked by its revision, a few counts, and a new pack is built from it in the background and swapped in, the scanner
/// using the one it has meanwhile. One cache per catalog lives as long as the app (`shared`); the app warms it as it
/// opens (`LabelRecognition.warm`).
///
/// A catalog with no revision (the tests' fakes) is read from itself every time it changes, with no pack.
@MainActor
final class LabelCatalogCache {
    struct Prepared {
        var wines: [Wine]
        var index: LabelCatalogIndex
        var vocabulary: LabelVocabulary
        /// CELLAR-R16e: the wines' names, which prove a label that shows only its name.
        var names: CatalogWineNames
        /// CELLAR-R17c: who made the wine of a label.
        var producers: ProducerFinder
        /// CELLAR-R17d: which words of a name are its own.
        var nameWords: WineNameWords
        /// The catalog revision it was made from; "" when the catalog has none.
        var revision: String
        /// CELLAR-R17: the words a label may say, so only real ones reach the note.
        var lexicon: LabelLexicon

        init(wines: [Wine], index: LabelCatalogIndex, vocabulary: LabelVocabulary, names: CatalogWineNames,
             revision: String) {
            self.wines = wines
            self.index = index
            self.vocabulary = vocabulary
            self.names = names
            self.revision = revision
            nameWords = WineNameWords(vocabulary: vocabulary)
            producers = ProducerFinder(wines: wines, vocabulary: vocabulary, names: names)
            lexicon = LabelLexicon(wines: wines, vocabulary: vocabulary, dictionary: SpellingDictionary.shared.knows,
                                   accented: SpellingDictionary.shared.accented)
            // The camera reads far from the catalog, under its own lock: it finds the lexicon here, with a dictionary
            // that never waits for the main thread.
            LabelLexiconStore.shared.current = lexicon.with(dictionary: SpellingDictionary.shared.knowsNow)
        }
    }

    private let catalog: any LabelCatalogRepository
    private var prepared: Prepared?
    private var loading: Task<Prepared, Error>?
    private var refreshing: Task<Void, Never>?
    /// Where the app's own pack is kept; nil for none (a catalog without revisions).
    private let packURL: URL?
    /// The pack the app ships; nil for none.
    private let shippedPackURL: URL?

    init(catalog: any LabelCatalogRepository, packURL: URL? = nil, shippedPackURL: URL? = nil) {
        self.catalog = catalog
        self.packURL = packURL
        self.shippedPackURL = shippedPackURL
    }

    /// A cache and its catalog, held weakly: a catalog gone, another made at its address does not get its cache.
    private struct Entry {
        weak var catalog: AnyObject?
        let cache: LabelCatalogCache
    }

    private static var caches: [ObjectIdentifier: Entry] = [:]

    /// The one cache of this catalog, kept between scanners, with the packs on disk.
    static func shared(for catalog: any LabelCatalogRepository) -> LabelCatalogCache {
        let object = catalog as AnyObject
        let key = ObjectIdentifier(object)
        if let entry = caches[key], entry.catalog === object { return entry.cache }
        caches = caches.filter { $0.value.catalog != nil }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let cache = LabelCatalogCache(catalog: catalog,
                                      packURL: support?.appendingPathComponent("LabelCatalogPack.zlib"),
                                      shippedPackURL: Bundle.module.url(forResource: "LabelCatalogPack",
                                                                        withExtension: "zlib"))
        caches[key] = Entry(catalog: object, cache: cache)
        return cache
    }

    /// The catalog changed (a note added a wine, the public catalog brought some): read it again, keeping what is
    /// ready until then.
    func invalidate() {
        guard let prepared else { return }
        if prepared.revision.isEmpty {
            self.prepared = nil
        } else {
            refresh()
        }
    }

    /// Makes the catalog ready without waiting for it, and brings it up to date: as the app opens, after a sync, and
    /// as a scanner opens.
    func prepare() {
        Task {
            _ = try? await load()
            refresh()
        }
    }

    func load() async throws -> Prepared {
        if let prepared { return prepared }
        // Asked again while it loads (the scan's checks, then the reading): the same load is waited for.
        if let loading { return try await loading.value }
        let task = Task { [catalog, packURL, shippedPackURL] in
            // A catalog with revisions opens a pack: the app's own, or the one it ships.
            if packURL != nil, let pack = await Self.openPack(at: [packURL, shippedPackURL].compactMap { $0 }) {
                return pack
            }
            let revision = (try? await catalog.catalogRevision()) ?? ""
            return await Self.prepared(from: try await catalog.allWines(), revision: revision)
        }
        loading = task
        defer { loading = nil }
        let opened = try await task.value
        prepared = opened
        return opened
    }

    /// When the phone's catalog is not the one prepared, prepares it again in the background, swaps it in, and keeps
    /// it as the app's pack. One at a time.
    private func refresh() {
        guard refreshing == nil, let packURL, let current = prepared else { return }
        refreshing = Task { [weak self, catalog] in
            defer { self?.refreshing = nil }
            guard let revision = try? await catalog.catalogRevision(), !revision.isEmpty,
                  revision != current.revision,
                  let wines = try? await catalog.allWines(), !wines.isEmpty else { return }
            let fresh = await Self.prepared(from: wines, revision: revision)
            self?.prepared = fresh
            await Task.detached(priority: .utility) {
                guard let data = try? LabelCatalogPack(revision: revision, wines: wines).encoded() else { return }
                try? FileManager.default.createDirectory(at: packURL.deletingLastPathComponent(),
                                                         withIntermediateDirectories: true)
                try? data.write(to: packURL, options: .atomic)
            }.value
        }
    }

    /// The first pack that opens, prepared; off the main actor.
    private static func openPack(at urls: [URL]) async -> Prepared? {
        await Task.detached(priority: .userInitiated) {
            for url in urls {
                guard let data = try? Data(contentsOf: url), let pack = LabelCatalogPack.decoded(data) else { continue }
                let wines = pack.wines.map(\.wine)
                return Prepared(wines: wines, index: LabelCatalogIndex(wines: wines), vocabulary: pack.vocabulary,
                                names: CatalogWineNames(wines: wines), revision: pack.revision)
            }
            return nil
        }.value
    }

    /// Every lookup built from the wines; off the main actor.
    private static func prepared(from wines: [Wine], revision: String) async -> Prepared {
        await Task.detached(priority: .userInitiated) {
            Prepared(wines: wines, index: LabelCatalogIndex(wines: wines), vocabulary: LabelVocabulary(wines: wines),
                     names: CatalogWineNames(wines: wines), revision: revision)
        }.value
    }

    /// The label's wine in the public catalog, when the phone's copy does not have it (ARCHITECTURE §4.1): asked by
    /// the words of its name and producer. The wines found stay on the phone; the next note reads them with the rest.
    /// Nil without a network or a confident match.
    func publicMatch(for facts: LabelFacts) async -> LabelMatchResult? {
        var tokens = WineText.significantTokens([facts.name, facts.producer].compactMap { $0 }.joined(separator: " "))
        if tokens.isEmpty { tokens = WineText.significantTokens(facts.titleLines.joined(separator: " ")) }
        guard let words = try? await load().nameWords,
              let wines = try? await catalog.publicWines(sharing: tokens), !wines.isEmpty else { return nil }
        // Kept on the phone: the catalog is prepared again with them.
        invalidate()
        return await Task.detached(priority: .userInitiated) {
            LabelMatch.recognized(facts, in: LabelCatalogIndex(wines: wines), words: words)
        }.value
    }
}

/// The label reading's catalog for the app (ARCHITECTURE §4.7).
public enum LabelRecognition {
    /// Opens the catalog prepared for reading labels, and brings it up to date, in the background: as the app opens,
    /// so the first scanner finds it ready, and after a sync.
    @MainActor
    public static func warm(_ catalog: any LabelCatalogRepository) {
        LabelCatalogCache.shared(for: catalog).prepare()
        #if os(iOS)
        // CELLAR-R16g: and the phone's cameras, for the first scanner to open quickly.
        LabelCamera.warm()
        // And the grapes of the curtain it opens under.
        Task { await GrapeSprites.prepare() }
        #endif
    }

    /// CELLAR-R16g: with the Home on screen and still, the phone's dictionaries, for the first scanner not to wait.
    @MainActor
    public static func warmWhenIdle() {
        Task(priority: .utility) {
            try? await Task.sleep(for: .seconds(1))
            await SpellingDictionary.shared.warmWhenIdle()
        }
    }
}
