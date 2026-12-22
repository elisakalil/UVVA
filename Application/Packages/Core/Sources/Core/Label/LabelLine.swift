import Foundation

/// One line of text read on a label photo.
public struct LabelLine: Equatable, Codable, Sendable {
    public var text: String
    public var side: LabelSide
    /// The height of the line against the photo, 0...1: the bigger the type, the likelier it is the name or the
    /// producer.
    public var height: Double
    /// How sure the text recognizer is, 0...1.
    public var confidence: Double
    /// Where the line is on the photo, 0...1 from its top left: its top edge, its left edge and its width. Nil when
    /// the reader did not say (an older export, a test): the lines' order stands in for it.
    public var top: Double?
    public var left: Double?
    public var width: Double?
    /// The recognizer's other readings of the line, likeliest first: the one with the most real words may be the
    /// right one (`LabelLexicon`).
    public var alternatives: [String]?
    /// How many accurate reads gave this very text (the fast reads of a scan misread alike too often to count).
    /// Nil for one.
    public var reads: Int?

    public init(_ text: String, side: LabelSide = .front, height: Double = 0.05, confidence: Double = 1,
                top: Double? = nil, left: Double? = nil, width: Double? = nil, reads: Int? = nil) {
        self.text = text
        self.side = side
        self.height = height
        self.confidence = confidence
        self.top = top
        self.left = left
        self.width = width
        self.reads = reads
    }

    /// The line's box as Vision gives it, from the bottom left of the image, 0...1.
    public init(_ text: String, side: LabelSide, confidence: Double, visionBox box: CGRect,
                alternatives: [String] = []) {
        self.init(text, side: side, height: Double(box.height), confidence: confidence,
                  top: Double(1 - box.maxY), left: Double(box.minX), width: Double(box.width))
        self.alternatives = alternatives.isEmpty ? nil : alternatives
    }
}
