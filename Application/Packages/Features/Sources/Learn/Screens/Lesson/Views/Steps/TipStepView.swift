import DesignSystem
import SwiftUI

/// LEARN-R15: the tip, wine on cream, one sentence. Red Grapes draws its full stop so faintly that it cannot part
/// two sentences, so the closing one is left off. A tip not yet rewritten to one sentence shows each sentence on a
/// line of its own, with air between them, until it is.
struct TipStepView: View {
    var bodyText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(Self.lines(of: bodyText).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(UVVAFont.redGrapes(26))
                    .lineSpacing(5)
                    .foregroundStyle(LessonPalette.wine)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, minHeight: 420, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// The sentences, each without its closing full stop. A question or exclamation mark stays: it is drawn clearly.
    static func lines(of text: String) -> [String] {
        var lines: [String] = []
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        trimmed.enumerateSubstrings(in: trimmed.startIndex..., options: .bySentences) { sentence, _, _, _ in
            guard var line = sentence?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return }
            if line.hasSuffix(".") && !line.hasSuffix("...") { line.removeLast() }
            lines.append(line)
        }
        return lines.isEmpty ? [trimmed] : lines
    }
}
