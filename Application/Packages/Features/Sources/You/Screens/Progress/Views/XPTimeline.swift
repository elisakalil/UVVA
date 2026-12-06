import DesignSystem
import SwiftUI

/// The XP sheet's history: a vertical bar that grows with the total, one stop per lesson, newest at the top. Each stop
/// says when the lesson was finished, which lesson and course it was, what it added and the total it reached.
struct XPTimeline: View {
    let entries: [ProgressTimelineEntry]

    private var highest: Int { max(entries.first?.total ?? 1, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(highest)").font(UVVAFont.sans(40, .ultraLight))
                    Text(verbatim: "XP").font(UVVAFont.sans(11)).tracking(2.2).opacity(0.82)
                }
                Text("Each lesson adds XP the first time you finish it.", bundle: .module)
                    .font(UVVAFont.sans(12.5)).opacity(0.84)
            }
            .accessibilityElement(children: .combine)
            .padding(.bottom, 30)

            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                row(entry, isFirst: index == 0, isLast: index == entries.count - 1)
            }
        }
    }

    private func row(_ entry: ProgressTimelineEntry, isFirst: Bool, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 18) {
            rail(isNewest: isFirst, isLast: isLast)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(date(entry.date).uppercased())
                        .font(UVVAFont.sans(9)).tracking(2.2).opacity(0.82)
                    Spacer(minLength: 12)
                    Text(verbatim: "+\(entry.xp)").font(UVVAFont.sans(15))
                }
                Text(entry.lesson).font(UVVAFont.sans(17))
                HStack(alignment: .firstTextBaseline) {
                    if !entry.course.isEmpty {
                        Text(entry.course).font(UVVAFont.sans(12)).opacity(0.84)
                    }
                    Spacer(minLength: 12)
                    Text("\(entry.total) XP in total", bundle: .module)
                        .font(UVVAFont.sans(11)).foregroundStyle(UVVAColor.cream60)
                }
            }
            .padding(.bottom, isLast ? 0 : 28)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([date(entry.date), entry.lesson, entry.course,
                             String(localized: "\(entry.xp) XP earned", bundle: .module),
                             String(localized: "\(entry.total) XP in total", bundle: .module)]
            .filter { !$0.isEmpty }.joined(separator: ", "))
    }

    /// The lesson's StepDots stood upright: one dot per lesson joined by a hairline, the newest glowing in grape. Every
    /// lesson here is done, so the dots are filled and the line is solid.
    private func rail(isNewest: Bool, isLast: Bool) -> some View {
        let ink = UVVAColor.creamFill
        return VStack(spacing: 0) {
            // Joins the stop above, across its bottom padding, to this dot.
            Rectangle()
                .fill(isNewest ? .clear : ink.opacity(0.85))
                .frame(width: 1, height: Self.dotTop)
            if isNewest {
                Circle().fill(UVVAColor.grape).frame(width: 7, height: 7)
                    .shadow(color: UVVAColor.grape.opacity(0.75), radius: 4)
            } else {
                Circle().fill(ink).frame(width: 6, height: 6)
                    .padding(.vertical, 0.5)
            }
            if !isLast {
                Rectangle()
                    .fill(ink.opacity(0.85))
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 7)
    }

    /// Lines the dot up with the date beside it.
    private static let dotTop: CGFloat = 5

    /// "3 Dec", with the year only when it is not this one.
    private func date(_ date: Date) -> String {
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return sameYear ? date.formatted(.dateTime.day().month(.abbreviated))
            : date.formatted(.dateTime.day().month(.abbreviated).year())
    }
}
