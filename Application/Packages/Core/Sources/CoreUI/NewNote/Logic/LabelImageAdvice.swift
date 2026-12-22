import Foundation

/// CELLAR-R16h: how good a frame of the camera is for reading a label.
struct LabelImageQuality: Equatable, Sendable {
    /// The scene's light as the camera measured it (EXIF brightness, in stops); a lit room is above 0.
    var brightness: Double?
    /// How far the frame is from the exposure the camera wants, in stops: well below 0, it cannot brighten it more.
    var exposureOffset: Double?
    /// The detail of the frame's middle against its light (`sharpness(luma:…)`).
    var sharpness: Double?

    /// To be tuned with real bottles: the note's debug table shows what was measured.
    static let darkBrightness = -2.0
    static let darkOffset = -1.0
    static let blurredSharpness = 0.05

    var isDark: Bool { (brightness ?? 0) < Self.darkBrightness || (exposureOffset ?? 0) < Self.darkOffset }
    var isBlurred: Bool { (sharpness ?? 1) < Self.blurredSharpness }

    /// The variance of the Laplacian over the middle half of a frame's light, against the square of its mean, as a
    /// percentage: high with crisp letters, near zero out of focus or moving, much the same bright or dim.
    static func sharpness(luma: UnsafePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int) -> Double? {
        // The same distance on the label whatever the size of the frame.
        let reach = max(1, max(width, height) / 2000)
        let columns = width / 4..<(width * 3 / 4), rows = height / 4..<(height * 3 / 4)
        guard columns.lowerBound > reach, rows.lowerBound > reach else { return nil }
        var sum = 0.0, squares = 0.0, light = 0.0, count = 0.0
        for y in stride(from: rows.lowerBound, to: rows.upperBound, by: 4 * reach) {
            let row = luma + y * bytesPerRow
            for x in stride(from: columns.lowerBound, to: columns.upperBound, by: 4 * reach) {
                let center = Int(row[x])
                let around = Int(row[x - reach]) + Int(row[x + reach])
                    + Int(row[x - reach * bytesPerRow]) + Int(row[x + reach * bytesPerRow])
                let edge = Double(4 * center - around)
                sum += edge
                squares += edge * edge
                light += Double(center)
                count += 1
            }
        }
        guard count > 0, light > 0 else { return nil }
        let mean = light / count
        return (squares / count - (sum / count) * (sum / count)) / (mean * mean) * 100
    }
}

/// CELLAR-R16h: when to tell the person that the picture is what holds the reading back: it has been bad for a while
/// and nothing new was read meanwhile. A dim label that still reads well says nothing.
struct LabelImageAdvice: Equatable {
    enum Kind: Equatable {
        /// Too dark: somewhere brighter.
        case dark
        /// Out of focus or moving: hold steady.
        case shaky
    }

    /// How long the picture is bad, with nothing new read, before it is said.
    static let stalledFor = 3.0
    /// How long it must be good again for the advice to go, when nothing new is read.
    static let goodFor = 1.0

    private(set) var kind: Kind?
    private var lastNews: Date
    private var words = 0
    private var badSince: Date?
    private var goodSince: Date?
    private var brightness: [Double] = []
    private var offsets: [Double] = []
    private var sharpnesses: [Double] = []
    private var advised: Set<String> = []

    init(at start: Date) { lastNews = start }

    /// A frame. `words`: the words read so far on this side; `canBeShaky`: there is text in view to be sharp.
    mutating func update(_ quality: LabelImageQuality, words: Int, canBeShaky: Bool, at now: Date) {
        if let value = quality.brightness { brightness.append(value) }
        if let value = quality.exposureOffset { offsets.append(value) }
        if let value = quality.sharpness { sharpnesses.append(value) }
        if words != self.words {
            self.words = words
            lastNews = now
            kind = nil
        }
        let bad: Kind? = quality.isDark ? .dark : quality.isBlurred && canBeShaky ? .shaky : nil
        guard let bad else {
            let since = goodSince ?? now
            goodSince = since
            if now.timeIntervalSince(since) >= Self.goodFor {
                badSince = nil
                kind = nil
            }
            return
        }
        goodSince = nil
        let since = badSince ?? now
        badSince = since
        guard kind == nil, now.timeIntervalSince(max(since, lastNews)) >= Self.stalledFor else { return }
        kind = bad
        advised.insert(bad == .dark ? "escuro" : "tremido")
    }

    /// What was measured, for the note's debug table: the average and the worst of each.
    var summary: String {
        func text(_ name: String, _ values: [Double], _ digits: Int) -> String? {
            guard let least = values.min() else { return nil }
            let mean = values.reduce(0, +) / Double(values.count)
            return String(format: "%@ %.\(digits)f (mín. %.\(digits)f)", name, mean, least)
        }
        let parts = [text("luz", brightness, 1), text("exposição", offsets, 1), text("nitidez", sharpnesses, 3),
                     advised.isEmpty ? nil : "aviso: \(advised.sorted().joined(separator: ", "))"]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}
