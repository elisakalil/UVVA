import DesignSystem
import SwiftUI

/// Progress (YOU-R04 to R07): the level, the counts, the weekly goal, Your expertise and a course.
/// The world map of tasted wines lives on the Home (HOME-R06), so the counts stay on what the learner studied.
struct ProgressTabView<ViewModel: ProgressViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel

    @Binding var selectedStat: ProgressStat?

    /// The room between sections, so each reads as its own block.
    static var sectionGap: CGFloat { 64 }

    var body: some View {
        let model = viewModel.uiModel
        VStack(spacing: 14) {
            YouPanel {
                VStack(alignment: .leading, spacing: 0) {
                    if let level = model.level {
                        levelSection(level, title: model.levelTitle)
                            .padding(.bottom, Self.sectionGap)
                    }
                    SectionTitle(text: model.learnedTitle)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .leading), count: 3),
                              alignment: .leading, spacing: 34) {
                        ForEach(model.stats) { stat in
                            Button { selectedStat = stat } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(stat.value).font(UVVAFont.sans(28, .ultraLight))
                                Text(stat.label.uppercased()).font(UVVAFont.sans(9)).tracking(2.2).opacity(0.82)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!stat.opens)
                        }
                    }
                    .padding(.top, 22)

                    SectionTitle(text: viewModel.uiModel.specialistInText)
                        .padding(.top, Self.sectionGap)
                    Text(model.specialist)
                        .font(UVVAFont.sans(15)).lineSpacing(7)
                        .padding(.top, 16)

                    SectionTitle(text: model.suggestionEyebrow)
                        .padding(.top, Self.sectionGap)

                    if let cta = model.cta {
                        Button(action: viewModel.startCourse) {
                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(model.suggestionTitle.isEmpty ? cta : model.suggestionTitle)
                                        .font(UVVAFont.sans(14))
                                    Text(model.suggestionStatusMessage ?? model.suggestionNote)
                                        .font(UVVAFont.sans(12.5)).opacity(0.84)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .medium))
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 6)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 10)
                    } else if let message = model.suggestionStatusMessage {
                        Text(message)
                            .font(UVVAFont.sans(12.5)).opacity(0.84)
                            .padding(.top, 16)
                    }
                }
            }

            // The weekly goal, in its own card under the first.
            if let week = model.weekGoal {
                YouPanel {
                    weekSection(week, model: model)
                }
            }
        }
    }


    // MARK: Your level

    private func levelSection(_ level: ProgressLevel, title: String) -> some View {
        Button { if level.sheet.opens { selectedStat = level.sheet } } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    SectionTitle(text: title)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 12)
                    if level.sheet.opens { InfoMark() }
                }
                Text(level.name).font(UVVAFont.sans(28, .ultraLight))
                    .padding(.top, 16)
                // How far the level is, in lessons: the bar alone does not say how close the next one is.
                if !level.lessonsLine.isEmpty {
                    Text(level.lessonsLine).font(UVVAFont.sans(12.5)).opacity(0.84)
                        .padding(.top, 6)
                }
                // The lesson's bar, in white tones: one dot per level, the current one breathing, its name under it.
                // The line toward the next level fills a little with each lesson of the current one.
                StepDots(current: level.index, total: level.levels.count, ink: UVVAColor.creamFill, style: .pulse,
                         fraction: level.index + 1 < level.levels.count ? level.fraction : 0,
                         accessibilityLabel: level.lessonsLine.isEmpty ? level.line : level.lessonsLine + ". " + level.line)
                    .padding(.top, 16)
                LevelNames(names: level.levels, current: level.index)
                    .padding(.top, 10)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Weekly goal

    private func weekSection(_ week: WeekGoalUIModel, model: ProgressUIModel) -> some View {
        // The Days sheet: the streaks and every month, behind the calendar.
        let history = model.stats.first { $0.studyDays != nil && $0.opens }
        return VStack(alignment: .leading, spacing: 0) {
            // The title row opens the history, every month and the streaks, as the other sections with an info mark.
            if let history {
                Button { selectedStat = history } label: {
                    HStack(spacing: 10) {
                        SectionTitle(text: model.weekGoalTitle)
                        Spacer(minLength: 12)
                        InfoMark()
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -12)
                .accessibilityLabel(Text(model.allMonthsText))
            } else {
                SectionTitle(text: model.weekGoalTitle)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(week.value).font(UVVAFont.sans(28, .ultraLight))
                Text(week.caption.uppercased()).font(UVVAFont.sans(9)).tracking(2.2).opacity(0.82)
                if week.reached {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .medium))
                        .accessibilityHidden(true)
                }
            }
            .padding(.top, 16)
            .accessibilityElement(children: .combine)

            // This month, as a photo recap: the days studied filled with the day's wine or a grape, this week's row
            // outlined, as the days the goal counts. Tapping it opens every month and the streaks.
            Button { if let history { selectedStat = history } } label: {
                monthRecap(week)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(history == nil)
            .padding(.top, 26)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(week.monthTitle + ", " + String(localized: "\(week.cells.compactMap { $0 }.filter { $0.studied && !$0.otherMonth }.count) days", bundle: .module))
            .accessibilityHint(history == nil ? "" : model.allMonthsText)

            HStack(spacing: 0) {
                Text(week.goalLabel).font(UVVAFont.sans(12.5)).opacity(0.84)
                Spacer(minLength: 12)
                goalButton("minus", label: model.fewerDaysText, enabled: week.canDecrease) { viewModel.setWeeklyGoal(week.goal - 1) }
                goalButton("plus", label: model.moreDaysText, enabled: week.canIncrease) { viewModel.setWeeklyGoal(week.goal + 1) }
            }
            .padding(.top, 14)
        }
    }

    /// The grid's fine lines, as in a photo recap.
    private var recapLine: Color { UVVAColor.creamFill.opacity(0.4) }

    private func monthRecap(_ week: WeekGoalUIModel) -> some View {
        let rows = stride(from: 0, to: week.cells.count, by: 7).map { Array(week.cells[$0..<min($0 + 7, week.cells.count)]) }
        return VStack(spacing: 0) {
            Text(week.monthTitle)
                .font(UVVAFont.sans(17))
                .frame(maxWidth: .infinity)
            HStack(spacing: 0) {
                ForEach(Array(week.weekdays.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(UVVAFont.sans(10.5)).opacity(0.72)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 8)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 { Rectangle().fill(recapLine).frame(height: 0.75) }
                    let isThisWeek = row.contains { $0?.inThisWeek == true }
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { column, day in
                            if column > 0 { Rectangle().fill(recapLine).frame(width: 0.75) }
                            recapTile(day)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    // The days the goal counts.
                    .overlay {
                        if isThisWeek { Rectangle().strokeBorder(UVVAColor.creamFill.opacity(0.95), lineWidth: 1.25) }
                    }
                    .zIndex(isThisWeek ? 1 : 0)
                }
            }
            .overlay(Rectangle().strokeBorder(recapLine, lineWidth: 0.75))
        }
    }

    private func recapTile(_ day: WeekGoalDay?) -> some View {
        Color.clear
            .aspectRatio(0.92, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background { if let day { recapFill(day) } }
            .overlay(alignment: .topLeading) {
                if let day { tileNumber(day).padding(.leading, 4).padding(.top, 3) }
            }
            .clipped()
    }

    /// The day's number in the corner; today's sits on a small cream disc, so it reads on a photo too.
    private func tileNumber(_ day: WeekGoalDay) -> some View {
        Text(day.number)
            .font(UVVAFont.sans(11, day.isToday ? .medium : .light))
            .foregroundStyle(day.isToday || (day.studied && day.photo == nil) ? UVVAColor.ink : UVVAColor.creamFill)
            .opacity(day.studied || day.isToday ? 1 : (day.isFuture || day.otherMonth ? 0.35 : 0.8))
            .shadow(color: .black.opacity(day.photo != nil && !day.isToday ? 0.5 : 0), radius: 2)
            .frame(minWidth: 18, minHeight: 18)
            .background { if day.isToday { Circle().fill(UVVAColor.creamFill) } }
    }

    @ViewBuilder
    private func recapFill(_ day: WeekGoalDay) -> some View {
        if day.studied {
            if let photo = day.photo {
                PhotoThumbnail(data: photo, size: 56)
                    .overlay(LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .center))
            } else {
                UVVAColor.creamFill
                    .overlay(alignment: .bottom) {
                        UVVAIllustration.grape(day.grape)
                            .resizable().scaledToFit()
                            .foregroundStyle(UVVAColor.ink)
                            .padding(.horizontal, 7).padding(.top, 16).padding(.bottom, 3)
                    }
            }
        }
    }

    private func goalButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(UVVAColor.creamFill.opacity(0.4), lineWidth: 0.75))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.3)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}
