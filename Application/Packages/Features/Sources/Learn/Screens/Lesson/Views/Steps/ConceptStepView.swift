import DesignSystem
import SwiftUI
import UIKit

/// LEARN-R15: a title, the text and, when there is one, the key idea.
///
/// Set like a magazine page, in the app's light type: the first sentence is the lede, a size up, and the rest follows
/// in short paragraphs. The page is read at the reader's pace: each part comes in, softly, only after the one before
/// had time to be read (about 300 words a minute), and a tap brings the next one at once. Every part already holds its
/// place, so nothing below ever jumps. The key idea comes last, as a pull quote hung from a grape rule.
struct ConceptStepView: View {
    var title: String
    var bodyText: String
    var highlight: String?
    /// Already read in this opening (Back to it): the whole page at once.
    var startsRead = false
    /// Every part is on screen: the player lets "Continue" go.
    var onRead: () -> Void = {}

    /// How many parts are on screen: the lede, then each paragraph, then the key idea.
    @State private var revealed = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var parts: [String] { Self.parts(of: bodyText) }
    private var hasKeyIdea: Bool { !(highlight ?? "").isEmpty }
    private var total: Int { parts.count + (hasKeyIdea ? 1 : 0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(UVVAFont.sans(38, .ultraLight))
                .tracking(-1.4)
                .lineSpacing(0)
                .fixedSize(horizontal: false, vertical: true)
                .lessonRise(revealed > 0)

            ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                Text(part)
                    // Thin throughout, like the rest of the app: the lede larger and full ink, the rest smaller and
                    // softer, with air between the lines rather than weight.
                    .font(UVVAFont.sans(index == 0 ? 23 : 18, index == 0 ? .ultraLight : .thin))
                    .tracking(index == 0 ? -0.5 : -0.1)
                    .lineSpacing(index == 0 ? 5 : 9)
                    .foregroundStyle(LessonPalette.ink.opacity(index == 0 ? 1 : 0.82))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, index == 0 ? 32 : 18)
                    .modifier(Arrival(isShown: revealed > index))
            }

            if let highlight, hasKeyIdea {
                keyIdea(highlight, isShown: revealed >= total)
                    .padding(.top, 40)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 12)
        .foregroundStyle(LessonPalette.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        // A tap: the next part now, for a reader faster than the clock.
        .onTapGesture { revealNext() }
        .accessibilityAction(named: Text(String(localized: "Show more", bundle: .module))) { revealNext() }
        .task(id: revealed) {
            guard revealed > 0 else {
                // VoiceOver and Reduce Motion get the whole page at once.
                let all = startsRead || reduceMotion || UIAccessibility.isVoiceOverRunning
                withAnimation(.easeOut(duration: 0.45)) { revealed = all ? total : 1 }
                return
            }
            guard revealed < total else { onRead(); return }
            try? await Task.sleep(for: .seconds(Self.readingTime(parts[revealed - 1])))
            guard !Task.isCancelled else { return }
            revealNext()
        }
    }

    private func revealNext() {
        guard revealed < total else { return }
        withAnimation(.easeOut(duration: 0.45)) { revealed += 1 }
    }

    /// A pull quote: a hairline rule in grape on the left, a small caption, and the idea in the handwritten face.
    private func keyIdea(_ text: String, isShown: Bool) -> some View {
        HStack(alignment: .top, spacing: 18) {
            Rectangle()
                .fill(LessonPalette.accent)
                .frame(width: 1.5)
                .scaleEffect(y: isShown || reduceMotion ? 1 : 0, anchor: .top)
                .animation(.easeOut(duration: 0.6), value: isShown)
            VStack(alignment: .leading, spacing: 10) {
                Text(String(localized: "Key idea", bundle: .module).uppercased())
                    .font(UVVAFont.sans(9))
                    .tracking(2.6)
                    .foregroundStyle(LessonPalette.dim)
                Text(text)
                    .font(UVVAFont.redGrapes(24))
                    .lineSpacing(5)
                    .foregroundStyle(LessonPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
            .lessonRise(isShown, delay: 0.2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    /// Seconds to read a part before the next one comes: about 300 words a minute, never under 0.9 s nor over 2.6 s.
    static func readingTime(_ text: String) -> Double {
        let words = text.split(whereSeparator: \.isWhitespace).count
        return min(2.6, max(0.9, Double(words) * 0.2))
    }

    /// The lede (the first sentence), then the rest in paragraphs of a sentence or two, about 24 words at most, so a
    /// run of short questions ("Fruit? Red fruit?") arrives together rather than one word at a time.
    static func parts(of text: String) -> [String] {
        let sentences = sentences(in: text)
        guard let lede = sentences.first else { return [] }
        var parts = [lede]
        var current = ""
        for sentence in sentences.dropFirst() {
            let joined = current.isEmpty ? sentence : current + " " + sentence
            if !current.isEmpty, joined.split(separator: " ").count > 24 {
                parts.append(current)
                current = sentence
            } else {
                current = joined
            }
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }

    /// Splits the text after each full stop, question or exclamation mark followed by a space, keeping the mark.
    static func sentences(in text: String) -> [String] {
        var result: [String] = []
        var current = ""
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            current.append(character)
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            if ".?!".contains(character), next == " " {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { result.append(rest) }
        return result
    }
}

/// A part of the page arriving: from clear and a little soft to sharp, rising a few points. It holds its place while
/// hidden, so the page never moves under the reader.
private struct Arrival: ViewModifier {
    var isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .blur(radius: isShown || reduceMotion ? 0 : 6)
            .offset(y: isShown || reduceMotion ? 0 : 6)
    }
}
