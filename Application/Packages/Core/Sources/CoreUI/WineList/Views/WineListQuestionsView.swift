#if os(iOS)
import DesignSystem
import SwiftUI
import UIKit

/// "What are you having?" (WINELIST-R06): the dish, the type of wine, the budget from the list's own prices, and who
/// is drinking. Ink on parchment, as the wine sheet: no title, each question in Red Grapes over its chips.
/// Everything can be skipped: with nothing chosen, the wines are ranked by the palate alone. It is in the scan's
/// sheet: swiping it down closes it, so there is no back. Each question ends in a "+" that opens the rest of its
/// options in a sheet: the dishes and friends in the note's chip sheet, with a search; the budget in a slider over
/// the list's prices. What is chosen there joins the question's chips. The friends take two lines at most. The types
/// are every kind of wine, all on the screen, so they need no "+": one at most is chosen, and those the list doesn't
/// have are faded and can't be tapped.
struct WineListQuestionsView: View {
    var model: WineListUIModel
    var onDish: (String) -> Void
    var onType: (String) -> Void
    var onBudget: (String) -> Void
    var onPerson: (String) -> Void
    var onOrder: () -> Void

    private var resources: WineListResourcesUIModel { model.resources }
    @State private var moreOf: Question?
    /// The width the chips have, to fit the friends in two lines.
    @State private var chipsWidth: CGFloat = 0

    /// The question whose "+" is open.
    private enum Question: Identifiable {
        case dish, type, budget, people
        var id: Self { self }
    }

    static let friendLines = 2
    private static let chipSpacing: CGFloat = 8
    private let ink = UVVAColor.mossDeep

    var body: some View {
        ZStack {
            UVVAColor.parchment.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    WineListTopBar(caption: model.wineCountText)
                    group(.dish)
                    if !model.types.isEmpty {
                        group(.type)
                    }
                    if !model.budgets.isEmpty {
                        group(.budget)
                    }
                    if !model.people.isEmpty {
                        group(.people)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 18)
                .padding(.bottom, 24)
                .onGeometryChange(for: CGFloat.self) { $0.size.width - 52 } action: { chipsWidth = $0 }
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                WineSheetButton(title: resources.orderButtonText, style: .filled, action: onOrder)
                    .padding(.horizontal, 26)
                    .padding(.bottom, 14)
                    .padding(.top, 12)
                    .background(alignment: .top) {
                        // The chips fade out under the button instead of being cut by it.
                        LinearGradient(colors: [UVVAColor.parchment.opacity(0), UVVAColor.parchment],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 28)
                            .offset(y: -28)
                            .allowsHitTesting(false)
                    }
                    .background(UVVAColor.parchment)
            }
        }
        .foregroundStyle(ink)
        .preferredColorScheme(.light)
        .sheet(item: $moreOf) { question in
            switch question {
            case .budget:
                if let range = model.priceRange {
                    WineListBudgetSheet(range: range, current: model.budget,
                                        valueText: { resources.budgetValueText(model.priceText($0)) },
                                        priceText: model.priceText, useText: resources.useBudgetText,
                                        accessibilityTitle: resources.budgetLabelText) { price in
                        withAnimation(.easeOut(duration: 0.18)) { onBudget(String(price)) }
                    }
                }
            case .type:
                EmptyView()
            case .dish, .people:
                let options = more(question)
                let names = Dictionary(options.map { ($0.id, $0.text) }, uniquingKeysWith: { first, _ in first })
                NewNoteChipSheet(title: title(question), resources: NewNoteResourcesUIModel(), existing: [],
                                 searchPrompt: question == .dish ? resources.searchDishesText
                                    : resources.searchFriendsText,
                                 display: { names[$0] ?? $0 }, loadOptions: { options.map(\.id) }) { ids in
                    withAnimation(.easeOut(duration: 0.18)) { ids.forEach(onTap(question)) }
                }
            }
        }
    }

    private func title(_ question: Question) -> String {
        switch question {
        case .dish: resources.dishLabelText
        case .type: resources.typeLabelText
        case .budget: resources.budgetLabelText
        case .people: resources.peopleLabelText
        }
    }

    /// The chips on the screen.
    private func chips(_ question: Question) -> [WineListChipUIModel] {
        switch question {
        case .dish: model.dishes
        case .type: model.types
        case .budget: model.budgets
        case .people: Array(model.people.prefix(friendsShown))
        }
    }

    /// What the "+" opens; for the budget, the "+" opens the slider whenever there are prices.
    private func more(_ question: Question) -> [WineListChipUIModel] {
        switch question {
        case .dish: model.moreDishes
        case .type: []
        case .budget: []
        case .people: model.people.dropFirst(friendsShown).filter { !$0.isSelected }
        }
    }

    private func moreText(_ question: Question) -> String {
        switch question {
        case .dish: resources.moreDishesText
        case .type: ""
        case .budget: resources.moreBudgetsText
        case .people: resources.morePeopleText
        }
    }

    private func onTap(_ question: Question) -> (String) -> Void {
        switch question {
        case .dish: onDish
        case .type: onType
        case .budget: onBudget
        case .people: onPerson
        }
    }

    private func hasMore(_ question: Question) -> Bool {
        question == .budget ? model.priceRange != nil : !more(question).isEmpty
    }

    /// How many of "You" and the friends fit in two lines, with room for the "+" when some are left out.
    private var friendsShown: Int {
        let people = model.people
        guard chipsWidth > 0 else { return people.count }
        let widths = people.map { Self.chipWidth($0.text) }
        let plus = Self.chipWidth(nil)
        for count in stride(from: people.count, through: 1, by: -1) {
            let row = Array(widths.prefix(count)) + (count < people.count ? [plus] : [])
            if Self.lines(row, width: chipsWidth) <= Self.friendLines { return count }
        }
        return 1
    }

    /// The lines chips of these widths take, laid out as `FlowLayout` lays them.
    private static func lines(_ widths: [CGFloat], width: CGFloat) -> Int {
        var lines = 1
        var used: CGFloat = 0
        for chip in widths {
            let extra = used == 0 ? chip : chip + chipSpacing
            if used > 0, used + extra > width {
                lines += 1
                used = chip
            } else {
                used += extra
            }
        }
        return lines
    }

    /// A chip's width as `Chip` draws it, at its heavier, chosen weight; nil is the "+".
    private static func chipWidth(_ text: String?) -> CGFloat {
        guard let text else { return 13 + 26 + 4 }
        let font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        let size = (text as NSString).size(withAttributes: [.font: font, .kern: 0.6])
        return ceil(size.width) + 26 + 2
    }

    private func group(_ question: Question) -> some View {
        let chips = chips(question)
        let onTap = onTap(question)
        return VStack(alignment: .leading, spacing: 14) {
            Text(title(question).uppercased())
                .font(UVVAFont.redGrapes(22))
                .tracking(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: Self.chipSpacing, lineSpacing: 8) {
                ForEach(chips) { chip in
                    Chip(text: chip.text, isSelected: chip.isSelected, surface: .paper,
                         action: chip.isFixed ? nil : { withAnimation(.easeOut(duration: 0.18)) { onTap(chip.id) } })
                        .disabled(!chip.isEnabled)
                        .opacity(chip.isEnabled ? 1 : 0.35)
                }
                if hasMore(question) {
                    Chip(text: moreText(question), surface: .paper, icon: resources.moreIcon) { moreOf = question }
                }
            }
        }
        .padding(.top, 34)
        .sensoryFeedback(.selection, trigger: chips.map(\.isSelected))
    }
}
#endif
