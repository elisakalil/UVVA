#if os(iOS)
import DesignSystem
import SwiftUI

/// The suggestions (WINELIST-R07), ink on parchment as the wine sheet: every wine on the list, best first. The one in
/// focus is a card with a thin dark border and no fill: its label ("Order this" on the first), its match in the top
/// right corner, its name in Red Grapes, why it is here and, at the foot, what the reading found of it in pills. The
/// others are rows: the name and what it is on the left, the match on the right. A light swipe up
/// brings the next one to the top, where it opens into the card and the one before closes into a row; a tap on a row
/// does the same. Once the scroll comes to rest the card is brought back flush under the header, since the row closing
/// above it moves it up. The sheet closes only by "Close" at the top right: a swipe down does not close it.
struct WineListResultsView: View {
    var model: WineListUIModel
    var onBack: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var resources: WineListResourcesUIModel { model.resources }
    private let ink = UVVAColor.mossDeep
    @State private var appeared = false
    /// Where the list is: the wine at its top is the one in focus; none before the first scroll is the first one.
    @State private var position = ScrollPosition(idType: String.self)
    @State private var isScrolling = false

    private var focusedID: String? { position.viewID(type: String.self) ?? model.wines.first?.id }

    var body: some View {
        ZStack {
            UVVAColor.parchment.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                header
                if model.wines.isEmpty {
                    empty.padding(.horizontal, 26)
                    Spacer(minLength: 0)
                } else {
                    list
                }
            }
        }
        .foregroundStyle(ink)
        .preferredColorScheme(.light)
        .onAppear { withAnimation(.easeOut(duration: 0.4)) { appeared = true } }
    }

    /// Fixed above the wines: "Back", and what to know about the budget when no wine fits it.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            WineListTopBar(caption: "", backText: resources.backText, onBack: onBack,
                           closeText: resources.closeText, onClose: { dismiss() })
            if let note = model.budgetNote {
                Text(note)
                    .font(UVVAFont.sans(13))
                    .foregroundStyle(ink.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 18)
        .padding(.bottom, 10)
    }

    private var list: some View {
        GeometryReader { geometry in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(model.wines) { pick in
                        Group {
                            if pick.id == focusedID {
                                card(pick).transition(.opacity)
                            } else {
                                row(pick).transition(.opacity)
                                    .contentShape(Rectangle())
                                    .onTapGesture { withAnimation(Self.spring) { position.scrollTo(id: pick.id, anchor: .top) } }
                            }
                        }
                        .id(pick.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20)
                .animation(Self.spring, value: focusedID)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 16)
            }
            .scrollIndicators(.visible)
            .scrollIndicatorsFlash(onAppear: true)
            // One wine per light swipe, its top under the header, where it opens.
            .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
            .scrollPosition($position, anchor: .top)
            .contentMargins(.top, 8, for: .scrollContent)
            // Room below for the last wine to come up into focus too.
            .contentMargins(.bottom, max(48, geometry.size.height - 280), for: .scrollContent)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 8)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28)
                }
            }
            .sensoryFeedback(.selection, trigger: focusedID)
            // The card opening and the row above closing shift the list: put the card back under the header.
            .onScrollPhaseChange { _, phase in
                isScrolling = phase != .idle
                if phase == .idle { align() }
            }
            .onChange(of: focusedID) { if !isScrolling { align() } }
        }
    }

    private static let spring = Animation.spring(duration: 0.4, bounce: 0.15)

    /// The wine in focus, its top flush with the top of the list.
    private func align() {
        guard let id = focusedID else { return }
        withAnimation(Self.spring) { position.scrollTo(id: id, anchor: .top) }
    }

    /// The wine in focus: its label and match on one line, its name, why it is here, and what the reading found of it.
    private func card(_ pick: WineListPickUIModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                if let label = pick.label {
                    Text(label.uppercased())
                        .font(UVVAFont.sans(11, .medium))
                        .tracking(2)
                        .foregroundStyle(ink.opacity(0.7))
                }
                Spacer(minLength: 0)
                Text(pick.match).font(UVVAFont.sans(15, .medium)).monospacedDigit()
            }
            // The title as the menu prints it, so it is what to say to the waiter.
            Text(pick.name)
                .font(UVVAFont.redGrapes(30))
                .lineSpacing(-3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .accessibilityAddTraits(.isHeader)
            if !pick.reason.isEmpty {
                Text(pick.reason)
                    .font(UVVAFont.sans(15))
                    .lineSpacing(3)
                    .foregroundStyle(ink.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            if pick.isOverBudget {
                tag(resources.overBudgetText).padding(.top, 14)
            }
            if !pick.facts.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(pick.facts, id: \.self) { Chip(text: $0, surface: .paper) }
                }
                .padding(.top, 18)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(UVVAColor.ink, lineWidth: 1) }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    /// A wine out of focus: the name and what it is on the left, the match on the right, as on the card. Its text
    /// lines up with the card's, so nothing jumps when it opens.
    private func row(_ pick: WineListPickUIModel) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(pick.name)
                    .font(UVVAFont.sans(17, .medium))
                    .fixedSize(horizontal: false, vertical: true)
                if !pick.detail.isEmpty, pick.detail != pick.name {
                    Text(pick.detail)
                        .font(UVVAFont.sans(14))
                        .foregroundStyle(ink.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if pick.label != nil || pick.isOverBudget {
                    HStack(spacing: 6) {
                        if let text = pick.label { tag(text, isStrong: true) }
                        if pick.isOverBudget { tag(resources.overBudgetText) }
                    }
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
            Text(pick.match)
                .font(UVVAFont.sans(14))
                .monospacedDigit()
                .foregroundStyle(ink.opacity(0.85))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// A short word in a capsule: filled for what makes a wine stand out, outlined for the budget.
    private func tag(_ text: String, isStrong: Bool = false) -> some View {
        Text(text.uppercased())
            .font(UVVAFont.sans(10, .medium))
            .tracking(1.2)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(isStrong ? UVVAColor.parchment : ink.opacity(0.75))
            .background { if isStrong { Capsule().fill(ink.opacity(0.85)) } }
            .overlay { if !isStrong { Capsule().strokeBorder(ink.opacity(0.35), lineWidth: 0.5) } }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(resources.emptyTitleText.uppercased()).font(UVVAFont.redGrapes(28))
            Text(resources.emptyBodyText).font(UVVAFont.sans(14)).foregroundStyle(ink.opacity(0.78))
        }
        .padding(.top, 100)
    }
}
#endif
