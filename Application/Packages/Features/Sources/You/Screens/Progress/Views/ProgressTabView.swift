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

                if let week = model.weekGoal {
                    weekSection(week, model: model)
                        .padding(.top, Self.sectionGap)
                }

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
    }


    // MARK: Your level

    private func levelSection(_ level: ProgressLevel, title: String) -> some View {
        Button { if level.sheet.opens { selectedStat = level.sheet } } label: {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle(text: title)
                    .accessibilityAddTraits(.isHeader)
                HStack(alignment: .firstTextBaseline) {
                    Text(level.name).font(UVVAFont.sans(28, .ultraLight))
                    Spacer(minLength: 12)
                    if level.sheet.opens {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .medium))
                            .accessibilityHidden(true)
                    }
                }
                .padding(.top, 16)
                // The lesson's bar, in white tones: one dot per level, the current one breathing, its name under it.
                StepDots(current: level.index, total: level.levels.count, ink: UVVAColor.creamFill, style: .pulse,
                         accessibilityLabel: level.line)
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
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: model.weekGoalTitle)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(week.value).font(UVVAFont.sans(28, .ultraLight))
                Text(week.caption.uppercased()).font(UVVAFont.sans(9)).tracking(2.2).opacity(0.82)
            }
            .padding(.top, 16)
            .accessibilityElement(children: .combine)
            // This week, as a small calendar: the days studied filled, today ringed.
            HStack(spacing: 0) {
                ForEach(week.days) { day in
                    VStack(spacing: 8) {
                        Text(day.initial).font(UVVAFont.sans(9)).opacity(0.6)
                        weekDay(day)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 18)
            .accessibilityHidden(true)
            HStack(spacing: 0) {
                Text(week.goalLabel).font(UVVAFont.sans(12.5)).opacity(0.84)
                Spacer(minLength: 12)
                goalButton("minus", label: model.fewerDaysText, enabled: week.canDecrease) { viewModel.setWeeklyGoal(week.goal - 1) }
                goalButton("plus", label: model.moreDaysText, enabled: week.canIncrease) { viewModel.setWeeklyGoal(week.goal + 1) }
            }
            .padding(.top, 10)
        }
    }

    private func weekDay(_ day: WeekGoalDay) -> some View {
        Circle()
            .fill(UVVAColor.creamFill.opacity(day.studied ? 1 : 0))
            .overlay {
                if !day.studied {
                    Circle().strokeBorder(UVVAColor.creamFill.opacity(day.isToday ? 0.9 : (day.isFuture ? 0.14 : 0.3)),
                                          lineWidth: day.isToday ? 1.25 : 0.75)
                }
            }
            .frame(width: 28, height: 28)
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
