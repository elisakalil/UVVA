import SwiftUI

/// The scan, drawn like the bell: a viewfinder's four corners around a single reading line, in a thin stroke.
public struct ScanIcon: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 18
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        let near: CGFloat = 2.5, far: CGFloat = 15.5, arm: CGFloat = 4
        // Each corner: down the side, round the bend, along the edge.
        for (x, y, dx, dy) in [(near, near, 1.0, 1.0), (far, near, -1.0, 1.0), (near, far, 1.0, -1.0), (far, far, -1.0, -1.0)] {
            path.move(to: p(x, y + dy * arm))
            path.addLine(to: p(x, y + dy * 1.2))
            path.addQuadCurve(to: p(x + dx * 1.2, y), control: p(x, y))
            path.addLine(to: p(x + dx * arm, y))
        }
        path.move(to: p(5.6, 9))
        path.addLine(to: p(12.4, 9))
        return path
    }
}

/// The scan in a circle, the size of a tap: cream filled where it is the page's scan, a hairline ring where it sits
/// on a card beside other things.
public struct ScanCircle: View {
    public enum Style: Sendable { case filled, outline }

    var style: Style
    var size: CGFloat

    public init(style: Style = .filled, size: CGFloat = 38) {
        self.style = style
        self.size = size
    }

    public var body: some View {
        ScanIcon()
            .stroke(style == .filled ? UVVAColor.ink : UVVAColor.creamFill,
                    style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
            .frame(width: size * 0.47, height: size * 0.47)
            .frame(width: size, height: size)
            .background {
                switch style {
                case .filled: Circle().fill(UVVAColor.creamFill)
                case .outline: Circle().strokeBorder(UVVAColor.creamFill.opacity(0.5), lineWidth: 0.75)
                }
            }
            .contentShape(Circle())
    }
}

#Preview {
    ZStack {
        UVVAColor.moss.ignoresSafeArea()
        HStack(spacing: 24) {
            ScanCircle()
            ScanCircle(style: .outline, size: 34)
            ScanIcon().stroke(UVVAColor.creamFill, lineWidth: 1.1).frame(width: 22, height: 22)
        }
    }
}
