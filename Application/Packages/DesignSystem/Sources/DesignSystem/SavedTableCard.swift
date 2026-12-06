import SwiftUI

/// What a kept table's card shows (FRI-R15b): when it was kept, who was at it and its menu.
public struct SavedTableCardModel: Equatable, Sendable {
    public struct Course: Equatable, Sendable {
        public var courseText: String
        public var wineText: String
        public var dishText: String

        public init(courseText: String, wineText: String, dishText: String) {
            self.courseText = courseText
            self.wineText = wineText
            self.dishText = dishText
        }
    }

    public var dateText: String
    public var guests: String
    public var courses: [Course]

    public init(dateText: String, guests: String, courses: [Course]) {
        self.dateText = dateText
        self.guests = guests
        self.courses = courses
    }
}

/// A kept table as a Story-sized picture (FRI-R15b), shown in thumbnails like the certificates (YOU-R23): the
/// wordmark and date, who was at it, and each course with its wine and dish, on the cream paper and ink of the
/// shared tables.
public struct SavedTableCard: View {
    var model: SavedTableCardModel

    /// The ink and cream paper of the shared tables, also behind the sheet that lists them.
    public static let ink = Color(hex: 0x293022)
    public static let paper = Color(hex: 0xF3EDDF)

    public init(model: SavedTableCardModel) {
        self.model = model
    }

    public var body: some View {
        let size = ShareFormat.story.cardSize
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "UVVA").font(UVVAFont.whiteGrape(13)).tracking(3)
                Spacer()
                Text(model.dateText.uppercased()).font(UVVAFont.sans(6.5, .medium)).tracking(1.8).opacity(0.6)
            }
            Text(model.guests)
                .font(UVVAFont.whiteGrape(26))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .padding(.top, 34)
            Spacer(minLength: 12)
            VStack(spacing: 20) {
                ForEach(Array(model.courses.enumerated()), id: \.offset) { _, course in
                    VStack(spacing: 4) {
                        Text(course.courseText.uppercased()).font(UVVAFont.sans(6, .semibold)).tracking(1.8).opacity(0.55)
                        Text(course.wineText).font(UVVAFont.sans(10.5))
                        Text(course.dishText).font(UVVAFont.sans(8)).italic().opacity(0.7)
                    }
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 12)
            Rectangle().fill(Self.ink.opacity(0.2)).frame(height: 0.5)
            Text(verbatim: "UVVA.APP").font(UVVAFont.sans(6)).tracking(1.8).opacity(0.55).padding(.top, 10)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 26)
        .frame(width: size.width, height: size.height)
        .foregroundStyle(Self.ink)
        .background(Self.paper)
    }
}

/// A kept table's card at `width`, as a thumbnail: scaled down whole, cut to its Story shape.
public struct SavedTableThumbnail: View {
    var model: SavedTableCardModel
    var width: CGFloat
    var cornerRadius: CGFloat

    public init(model: SavedTableCardModel, width: CGFloat, cornerRadius: CGFloat = 0) {
        self.model = model
        self.width = width
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let size = ShareFormat.story.cardSize
        SavedTableCard(model: model)
            .scaleEffect(width / size.width, anchor: .topLeading)
            .frame(width: width, height: width * size.height / size.width, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
