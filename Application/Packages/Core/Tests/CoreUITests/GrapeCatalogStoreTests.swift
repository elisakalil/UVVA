import Foundation
import Testing
@testable import CoreUI

@MainActor
struct GrapeCatalogStoreTests {
    /// The version the download was asked with.
    private final class AskedVersion {
        var value: String?
    }

    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "GrapeCatalogStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private var cacheURL: URL { directory.appending(path: "Cache/GrapeCatalog.json") }
    private var bundledURL: URL { directory.appending(path: "Bundled.json") }

    private func catalog(_ paragraph: String) -> Data {
        Data("""
        {"grapes":[{"id":"syrah","name":"Syrah","title":"Syrah","aliases":["Shiraz"],"paragraphs":["\(paragraph)"]}]}
        """.utf8)
    }

    private func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    @Test func readsNothingUntilLoaded() async throws {
        try write(catalog("Bundled"), to: bundledURL)
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        #expect(!store.isLoaded)
        #expect(store.profile(named: "Syrah") == nil)

        await store.load()
        #expect(store.isLoaded)
        #expect(store.profile(named: "Shiraz")?.paragraphs == ["Bundled"])
    }

    @Test func prefersTheSavedCatalogOverTheBundledOne() async throws {
        try write(catalog("Bundled"), to: bundledURL)
        try write(catalog("Saved"), to: cacheURL)
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        await store.load()
        #expect(store.profile(named: "Syrah")?.paragraphs == ["Saved"])
    }

    @Test func isLoadedEvenWithoutACatalog() async {
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: nil)
        await store.load()
        #expect(store.isLoaded)
        #expect(store.profile(named: "Syrah") == nil)
    }

    @Test func refreshWaitsForTheFirstReadAndWins() async throws {
        let bundled = catalog("Bundled")
        try write(bundled, to: bundledURL)
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        let asked = AskedVersion()

        // Started together, the first read can no longer land after the download and put the old catalog back.
        let downloaded = catalog("Downloaded")
        let loading = Task { await store.load() }
        let refreshing = Task {
            await store.refresh { version in
                asked.value = version
                return downloaded
            }
        }
        await loading.value
        await refreshing.value
        await store.load()

        #expect(asked.value != nil, "The download asked before the bundled catalog was read")
        #expect(store.isLoaded)
        #expect(store.profile(named: "Syrah")?.paragraphs == ["Downloaded"])
    }

    @Test func refreshWithoutLoadStillReadsFirst() async throws {
        try write(catalog("Bundled"), to: bundledURL)
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        let asked = AskedVersion()
        await store.refresh { version in
            asked.value = version
            return nil
        }
        #expect(asked.value != nil)
        #expect(store.isLoaded)
        #expect(store.profile(named: "Syrah")?.paragraphs == ["Bundled"])
    }

    @Test func refreshSavesTheNewCatalogForTheNextLaunch() async throws {
        try write(catalog("Bundled"), to: bundledURL)
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        await store.refresh { _ in catalog("Downloaded") }

        let nextLaunch = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        await nextLaunch.load()
        #expect(nextLaunch.profile(named: "Syrah")?.paragraphs == ["Downloaded"])
    }

    @Test func refreshKeepsTheCatalogWhenTheDownloadIsInvalid() async throws {
        try write(catalog("Bundled"), to: bundledURL)
        let store = GrapeCatalogStore(cacheURL: cacheURL, bundledURL: bundledURL)
        await store.refresh { _ in Data("{}".utf8) }
        #expect(store.profile(named: "Syrah")?.paragraphs == ["Bundled"])
        #expect(!FileManager.default.fileExists(atPath: cacheURL.path()))
    }
}
