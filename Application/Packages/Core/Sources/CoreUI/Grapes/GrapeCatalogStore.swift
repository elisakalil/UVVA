import Core
import CryptoKit
import Foundation
import Observation

/// The grape profiles shown in the grape sheet.
///
/// The catalog (about 500 KB of JSON) is read and decoded off the main thread: decoded in `init`, it held the first
/// screen for ~60 ms on an iPhone 15 Pro Max. `init` only works out where the files are; `load()` reads them.
@MainActor
@Observable
public final class GrapeCatalogStore {
    private var catalog: GrapeCatalog?
    private var version: String?
    /// False until the first read of the saved or bundled catalog ends, whether or not it found one.
    public private(set) var isLoaded = false
    @ObservationIgnored private let cacheURL: URL
    @ObservationIgnored private let bundledURL: URL?
    @ObservationIgnored private var loading: Task<Void, Never>?

    public convenience init() {
        let directory = URL.applicationSupportDirectory.appending(path: "GrapeCatalog", directoryHint: .isDirectory)
        self.init(cacheURL: directory.appending(path: "GrapeCatalog.json"),
                  bundledURL: Bundle.module.url(forResource: "GrapeCatalog", withExtension: "json"))
    }

    init(cacheURL: URL, bundledURL: URL?) {
        self.cacheURL = cacheURL
        self.bundledURL = bundledURL
    }

    public func profile(named name: String) -> GrapeProfile? {
        catalog?.profile(named: name)
    }

    /// Reads the saved catalog, or the bundled one, off the main thread. Every caller waits for the same read.
    public func load() async {
        if isLoaded { return }
        if loading == nil {
            let urls = [cacheURL, bundledURL].compactMap { $0 }
            loading = Task {
                let read = await Task.detached(priority: .utility) { Self.read(urls) }.value
                // A refresh always waits for this read, so nothing newer can be here yet; checked all the same.
                if catalog == nil, let read {
                    catalog = read.catalog
                    version = read.version
                }
                isLoaded = true
                loading = nil
            }
        }
        await loading?.value
    }

    /// Downloads a newer catalog, if there is one, and decodes and saves it off the main thread.
    ///
    /// It first waits for `load()`, whoever calls it: so it asks for what differs from the catalog really on the
    /// device, and the older read can never land after it and put the old catalog back.
    public func refresh(download: (String?) async throws -> Data?) async {
        await load()
        do {
            guard let data = try await download(version) else { return }
            try Task.checkCancellation()
            let cacheURL = cacheURL
            let updated = try await Task.detached(priority: .utility) { try Self.save(data, at: cacheURL) }.value
            catalog = updated.catalog
            version = updated.version
            isLoaded = true
        } catch {
            // Keep the last valid catalog, including when CloudKit is unavailable.
        }
    }

    private nonisolated static func read(_ urls: [URL]) -> (catalog: GrapeCatalog, version: String)? {
        for url in urls {
            if let data = try? Data(contentsOf: url),
               let catalog = try? JSONDecoder().decode(GrapeCatalog.self, from: data) {
                return (catalog, hash(data))
            }
        }
        return nil
    }

    private nonisolated static func save(_ data: Data, at url: URL) throws -> (catalog: GrapeCatalog, version: String) {
        let catalog = try JSONDecoder().decode(GrapeCatalog.self, from: data)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        return (catalog, hash(data))
    }

    private nonisolated static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
