import DesignSystem
import SwiftUI

struct ProgressDetailSheet: View {
    let stat: ProgressStat
    /// Ongoing: a module was tapped.
    var onOpenCourse: (String) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: stat.label)
                .accessibilityAddTraits(.isHeader)

            ScrollView {
                Group {
                    if let days = stat.studyDays {
                        StudyDaysCalendar(days: days)
                            .padding(.bottom, 24)
                    } else if !stat.timeline.isEmpty {
                        XPTimeline(entries: stat.timeline)
                            .padding(.bottom, 24)
                    } else {
                        groups
                    }
                }
                // At rest the content starts below the fade; scrolled, it fades out under the title.
                .padding(.top, Self.headerFade)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeFade(Self.headerFade)
        }
        .padding(.horizontal, 26)
        .padding(.top, 28)
        .foregroundStyle(UVVAColor.creamFill)
    }

    /// The gap under the title, which the scrolled content fades through.
    private static let headerFade: CGFloat = 16

    private var groups: some View {
        VStack(alignment: .leading, spacing: 32) {
            if let note = stat.note {
                Text(note).font(UVVAFont.sans(12.5)).opacity(0.84)
            }
                LazyVStack(alignment: .leading, spacing: 40) {
                    ForEach(stat.groups) { group in
                        VStack(alignment: .leading, spacing: 16) {
                            PanelTitle(text: group.title)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(group.items) { item in
                                if let courseID = item.courseID {
                                    Button { onOpenCourse(courseID) } label: {
                                        HStack(spacing: 16) {
                                            row(item)
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 11, weight: .medium))
                                                .accessibilityHidden(true)
                                        }
                                        .frame(minHeight: 44)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    row(item)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.bottom, 24)
        }
    }

    private func row(_ item: ProgressStatItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title)
                .font(UVVAFont.sans(17))
            if !item.detail.isEmpty {
                Text(item.detail)
                    .font(UVVAFont.sans(12))
                    .opacity(0.84)
            }
            if !item.chips.isEmpty {
                FlowLayout {
                    ForEach(Array(item.chips.enumerated()), id: \.offset) { _, chip in
                        Text(chip)
                            .font(UVVAFont.sans(11))
                            .foregroundStyle(UVVAColor.cream84)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(.white.opacity(0.04), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.75))
                    }
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
