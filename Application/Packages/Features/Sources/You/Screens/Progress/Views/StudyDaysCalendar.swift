import DesignSystem
import SwiftUI

/// The Study days sheet: how many days, the current and the longest streak, then one calendar per month, newest first,
/// with the days a lesson was finished filled in.
struct StudyDaysCalendar: View {
    let days: StudyDays

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "\(days.count)").font(UVVAFont.sans(40, .ultraLight))
                Text("Every day you finished at least one lesson.", bundle: .module)
                    .font(UVVAFont.sans(12.5)).opacity(0.84)
            }
            .accessibilityElement(children: .combine)

            HStack(alignment: .top, spacing: 36) {
                streak(days.currentStreak, label: String(localized: "Current streak", bundle: .module))
                streak(days.longestStreak, label: String(localized: "Longest streak", bundle: .module))
            }
            .padding(.top, 28)

            VStack(alignment: .leading, spacing: 36) {
                ForEach(days.months) { month in
                    calendar(month)
                }
            }
            .padding(.top, 40)
        }
    }

    private func streak(_ count: Int, label: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(count) days", bundle: .module).font(UVVAFont.sans(22, .ultraLight))
            Text(label.uppercased()).font(UVVAFont.sans(9)).tracking(2.2).opacity(0.82)
        }
        .accessibilityElement(children: .combine)
    }

    private func calendar(_ month: StudyMonth) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PanelTitle(text: month.title)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    ForEach(Array(days.weekdays.enumerated()), id: \.offset) { _, weekday in
                        Text(weekday).font(UVVAFont.sans(9)).opacity(0.6).frame(maxWidth: .infinity)
                    }
                }
                // Blanks first, so day 1 falls under its weekday.
                let cells: [Int?] = Array(repeating: nil, count: month.leadingBlanks) + (1...month.dayCount).map(Optional.some)
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                        if let day {
                            cell(day, studied: month.studied.contains(day), isToday: month.today == day,
                                 isFuture: month.today.map { day > $0 } ?? false)
                        } else {
                            Color.clear.frame(height: 32)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(month.title + ", " + String(localized: "\(month.studied.count) days", bundle: .module))
    }

    private func cell(_ day: Int, studied: Bool, isToday: Bool, isFuture: Bool) -> some View {
        Text(verbatim: "\(day)")
            .font(UVVAFont.sans(12, studied ? .medium : .regular))
            .foregroundStyle(studied ? UVVAColor.ink : UVVAColor.creamFill)
            .opacity(studied ? 1 : (isFuture ? 0.3 : 0.6))
            .frame(width: 32, height: 32)
            .background {
                if studied { Circle().fill(UVVAColor.creamFill) }
            }
            .overlay {
                if isToday && !studied { Circle().strokeBorder(UVVAColor.cream60, lineWidth: 1) }
            }
            .frame(maxWidth: .infinity)
    }
}
