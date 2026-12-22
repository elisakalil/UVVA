#if os(iOS)
import Core
import DesignSystem
import SwiftUI

/// CELLAR-R16b: what the recording has read of the wine, pointed at where it is on the label. From the line read, a
/// straight horizontal line draws out to the nearer side of the screen, and the value appears at its end, as a
/// film's subtitle. It follows the bottle as it moves, and fades once its text has been out of view for a while.
struct ScanCalloutLayer: View {
    var callouts: [ScanCallout]
    /// The label frame the points are measured in, on screen (global).
    var labelFrame: CGRect

    /// The ends of the lines, from the screen's sides.
    static let edgeInset: CGFloat = 18
    /// The least room between two values on the same side.
    static let rowGap: CGFloat = 32

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let frame = labelFrame.offsetBy(dx: -origin.x, dy: -origin.y)
            ForEach(Self.place(callouts, in: frame)) { placed in
                ScanCalloutView(placed: placed, width: proxy.size.width)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Each value on the side nearer its line, top to bottom; on one side, values too close are moved apart.
    static func place(_ callouts: [ScanCallout], in frame: CGRect) -> [PlacedCallout] {
        let all = callouts.map { callout in
            PlacedCallout(id: callout.id, value: callout.id,
                          x: frame.minX + callout.point.x * frame.width,
                          y: frame.minY + callout.point.y * frame.height,
                          toLeft: callout.point.x < 0.5)
        }
        var placed: [PlacedCallout] = []
        for side in [true, false] {
            var lastY = -CGFloat.infinity
            for var callout in all.filter({ $0.toLeft == side }).sorted(by: { $0.y < $1.y }) {
                callout.y = max(callout.y, lastY + rowGap)
                lastY = callout.y
                placed.append(callout)
            }
        }
        return placed
    }
}

/// A value read and where its line is, 0 to 1 inside the label frame from its top left.
struct ScanCallout: Identifiable, Equatable {
    /// The value, as the chips said it.
    let id: String
    var point: CGPoint
}

struct PlacedCallout: Identifiable, Equatable {
    let id: String
    var value: String
    var x: CGFloat
    var y: CGFloat
    var toLeft: Bool
}

/// One line, drawn from the text out to the side, then its value.
private struct ScanCalloutView: View {
    var placed: PlacedCallout
    var width: CGFloat

    @State private var drawn: CGFloat = 0
    @State private var isNamed = false

    private var edge: CGFloat {
        placed.toLeft ? ScanCalloutLayer.edgeInset : width - ScanCalloutLayer.edgeInset
    }

    var body: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: placed.x, y: placed.y))
                path.addLine(to: CGPoint(x: edge, y: placed.y))
            }
            .trim(from: 0, to: drawn)
            .stroke(NotePalette.readDot.opacity(0.85), lineWidth: 1)
            Circle()
                .fill(NotePalette.readDot)
                .frame(width: 6, height: 6)
                .position(x: placed.x, y: placed.y)
            Text(placed.value)
                .font(UVVAFont.sans(13, .medium))
                .lineLimit(1)
                .subtitled()
                .frame(width: max(0, width - ScanCalloutLayer.edgeInset * 2),
                       alignment: placed.toLeft ? .leading : .trailing)
                .position(x: width / 2, y: placed.y - 13)
                .opacity(isNamed ? 1 : 0)
                .offset(y: isNamed ? 0 : 4)
        }
        .animation(.easeOut(duration: 0.25), value: placed)
        .transition(.opacity)
        .onAppear {
            withAnimation(.easeOut(duration: 0.45)) { drawn = 1 }
            withAnimation(.easeOut(duration: 0.3).delay(0.35)) { isNamed = true }
        }
    }
}

/// Where a value read shows among a frame's lines.
enum ScanCalloutMatch {
    /// The middle of the line that holds the value's words; nil when no line of the frame does. "13,5%" is found
    /// in "13,5% vol", "Alentejo" in "Regional Alentejano". A name written over several lines ("CONDE DE / ARRAIOLOS")
    /// is found at the one with the most of its letters, when the lines together hold most of its words.
    static func locate(_ value: String, in lines: [LocatedText]) -> CGPoint? {
        let wanted = WineText.tokens(value)
        guard !wanted.isEmpty else { return nil }
        let found = lines.map { line in (point: line.point, words: words(wanted, in: line.text)) }
        if let whole = found.filter({ isEnough($0.words.count, of: wanted.count) })
            .max(by: { $0.words.count < $1.words.count }) { return whole.point }
        guard wanted.count >= 2, isEnough(Set(found.flatMap(\.words)).count, of: wanted.count) else { return nil }
        let letters = { (words: Set<Int>) in words.reduce(0) { $0 + wanted[$1].count } }
        return found.max { letters($0.words) < letters($1.words) }?.point
    }

    /// The line holds the value by itself.
    static func holds(_ value: String, in line: String) -> Bool {
        let wanted = WineText.tokens(value)
        return !wanted.isEmpty && isEnough(words(wanted, in: line).count, of: wanted.count)
    }

    private static func isEnough(_ hits: Int, of count: Int) -> Bool {
        hits == count || (count >= 3 && hits >= count - 1)
    }

    /// Which of the value's words the line has: the same, alike in their first five letters, or a letter off (the
    /// video's fast reading misreads one, and the value shown was put right).
    private static func words(_ wanted: [String], in line: String) -> Set<Int> {
        let tokens = WineText.tokens(line)
        return Set(wanted.indices.filter { index in
            let word = wanted[index]
            return tokens.contains { token in
                if token == word { return true }
                guard word.count >= 5, token.count >= 5 else { return false }
                return token.prefix(5) == word.prefix(5)
                    || (abs(token.count - word.count) <= 1 && FuzzySearch.distance(token, word) <= 1)
            }
        })
    }
}
#endif
