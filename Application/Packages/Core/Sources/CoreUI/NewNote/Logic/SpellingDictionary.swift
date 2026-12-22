import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// CELLAR-R17: the words of the label languages, from the phone's spell checker: a word any of them knows is a real
/// word. Each word is asked once; the answers are kept. The spell checker lives on the main thread: a reading off it
/// asks there, once per new word.
final class SpellingDictionary: @unchecked Sendable {
    static let shared = SpellingDictionary()
    /// The label languages, as the spell checker names them.
    static let languages = ["pt_PT", "pt_BR", "es_ES", "fr_FR", "it_IT", "en_US", "de_DE"]
    private let lock = NSLock()
    private var known: [String: Bool] = [:]
    private var written: [String: String?] = [:]
    /// The words asked of the main thread and not answered yet (`knowsNow`).
    private var asking: Set<String> = []

    /// True when a label language knows the word, lowercased.
    @Sendable func knows(_ word: String) -> Bool {
        if let answer = lock.withLock({ known[word] }) { return answer }
        // Asked without the lock: the main thread may be asking too.
        let answer = Self.check(word)
        lock.withLock { known[word] = answer }
        return answer
    }

    /// CELLAR-R17: the word as a label language writes it, when only its accents are missing ("passaros" is
    /// "pássaros"); nil when no language has the same letters. The camera often loses an accent, most of all one drawn
    /// apart from its letter.
    @Sendable func accented(_ word: String) -> String? {
        if let answer = lock.withLock({ written[word] }) { return answer }
        #if canImport(UIKit)
        let answer = Thread.isMainThread
            ? MainActor.assumeIsolated { Checker.accented(word) }
            : DispatchQueue.main.sync { MainActor.assumeIsolated { Checker.accented(word) } }
        #else
        let answer: String? = nil
        #endif
        lock.withLock { written[word] = .some(answer) }
        return answer
    }

    /// `knows` without waiting, for the camera's reads, which hold their own lock: a word not asked before is not
    /// known yet, and is asked of the main thread for the next frames.
    @Sendable func knowsNow(_ word: String) -> Bool {
        let (answer, ask): (Bool?, Bool) = lock.withLock {
            if let answer = known[word] { return (answer, false) }
            return (nil, asking.insert(word).inserted)
        }
        if let answer { return answer }
        #if canImport(UIKit)
        if ask {
            DispatchQueue.main.async { [self] in
                let answer = MainActor.assumeIsolated { Checker.spells(word) }
                lock.withLock {
                    known[word] = answer
                    asking.remove(word)
                }
            }
        }
        #endif
        return false
    }

    /// Opens every label language: the first question to each loads it, half a second in all, on the main thread, where
    /// the system's spell checker has to be used. Done under the scanner's curtain, which does not need the main
    /// thread to move, and never as the camera reads its first words.
    @MainActor func warm() async {
        #if canImport(UIKit)
        for language in Checker.available where Checker.opened.insert(language).inserted {
            Checker.open(language)
            await Task.yield()
        }
        #endif
    }

    /// Every label language is open: `warm` has nothing left to do.
    @MainActor var isWarm: Bool {
        #if canImport(UIKit)
        Checker.available.allSatisfy(Checker.opened.contains)
        #else
        true
        #endif
    }

    /// CELLAR-R16g: `warm` ahead of the first scanner, a language at a time, each only while nothing scrolls and with a
    /// pause after it, so the app is not felt to stop.
    @MainActor func warmWhenIdle() async {
        #if canImport(UIKit)
        for language in Checker.available {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            // The main run loop's default mode does not run while a finger scrolls.
            await withCheckedContinuation { continuation in
                RunLoop.main.perform(inModes: [.default]) { continuation.resume() }
            }
            if Checker.opened.insert(language).inserted { Checker.open(language) }
        }
        #endif
    }

    private static func check(_ word: String) -> Bool {
        #if canImport(UIKit)
        if Thread.isMainThread { return MainActor.assumeIsolated { Checker.spells(word) } }
        return DispatchQueue.main.sync { MainActor.assumeIsolated { Checker.spells(word) } }
        #else
        return false
        #endif
    }
}

#if canImport(UIKit)
@MainActor
private enum Checker {
    static let checker = UITextChecker()
    static let available = SpellingDictionary.languages.filter(UITextChecker.availableLanguages.contains)

    static var opened: Set<String> = []

    static func open(_ language: String) {
        // A word no language has: a known one is answered before the dictionary is loaded whole.
        _ = checker.rangeOfMisspelledWord(in: "arraiolqs", range: NSRange(location: 0, length: 9), startingAt: 0,
                                          wrap: false, language: language)
    }

    static func accented(_ word: String) -> String? {
        let range = NSRange(word.startIndex..., in: word)
        let letters = plain(word)
        for language in available {
            let guesses = checker.guesses(forWordRange: range, in: word, language: language) ?? []
            if let same = guesses.first(where: { plain($0) == letters }) { return same.lowercased() }
        }
        return nil
    }

    private static func plain(_ word: String) -> String {
        word.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    }

    static func spells(_ word: String) -> Bool {
        let range = NSRange(word.startIndex..., in: word)
        return available.contains { language in
            checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language)
                .location == NSNotFound
        }
    }
}
#endif
