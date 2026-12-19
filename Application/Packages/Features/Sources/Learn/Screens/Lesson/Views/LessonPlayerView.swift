import Core
import DesignSystem
import SwiftUI

/// The lesson player, in a sheet over the app: the cover, then one step at a time (LEARN.md §4).
struct LessonPlayerView<ViewModel: LessonPlayerViewModelProtocol>: View {
    private var resources: LearnResourcesUIModel { viewModel.uiModel.resources }
    @ObservedObject var viewModel: ViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The concept steps whose text has all arrived, in this opening.
    @State private var readConcepts: Set<Int> = []

    var body: some View {
        screen.analyticsScreen("lesson")
    }

    @ViewBuilder private var screen: some View {
        let ink = viewModel.uiModel.isTip ? LessonPalette.wine : LessonPalette.ink
        ZStack {
            if viewModel.uiModel.isTip {
                LessonPalette.ink.ignoresSafeArea()
            } else {
                LessonBackground()
            }
            VStack(spacing: 0) {
                if !viewModel.uiModel.isCover {
                    LessonTopBar(resources: resources, model: viewModel.uiModel.header, ink: ink, onBack: viewModel.back)
                        .padding(.horizontal, 22)
                        .padding(.top, 24)
                }
                ScrollView {
                    content
                        // The intro starts lower; step and Summary spacing stays independent.
                        .padding(.top, viewModel.uiModel.isCover ? 56 : (viewModel.uiModel.header.current == nil ? 24 : 44))
                        .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                // A step that fits does not stretch under the drag that lowers the sheet.
                .scrollBounceBehavior(.basedOnSize)
                .scrollEdgeFade(16)
                // Each step opens at its top, coming in from the right as the last one leaves to the left.
                .id(viewModel.uiModel.stepIndex ?? -1)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)))
                footer
            }
            if let certificate = viewModel.uiModel.certificate {
                ShareScreen(title: resources.shareWhatYouLearnedText, message: certificate.message,
                            background: { AnyView(LessonBackground()) }) { format in
                    CertificateCard(model: certificate, format: format)
                } onFinish: {
                    viewModel.closeCertificate()
                }
                .environment(\.shareContent, "certificate")
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.25) : .spring(duration: 0.45, bounce: 0.15),
                   value: viewModel.uiModel.stepIndex)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.2), value: isShowingFeedback)
        .animation(.easeOut(duration: 0.3), value: viewModel.uiModel.certificate != nil)
        .lessonSensory(viewModel.uiModel.sensory)
        .accessibilityAction(.escape, viewModel.close)
        // The certificate ends with its own button.
        .interactiveDismissDisabled(viewModel.uiModel.certificate != nil)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var content: some View {
        switch viewModel.uiModel.stepModel {
        case nil:
            LessonCoverView(resources: resources, model: viewModel.uiModel.cover)
        case let .concept(title, body, highlight)?:
            let step = viewModel.uiModel.stepIndex
            ConceptStepView(title: title, bodyText: body, highlight: highlight,
                            startsRead: step.map(readConcepts.contains) ?? false,
                            onRead: { if let step { readConcepts.insert(step) } })
                .id(step)
        case let .tip(body)?:
            TipStepView(bodyText: body)
        case let .choice(model)?:
            ChoiceStepView(resources: resources, model: model, onTap: viewModel.tapOption)
        case let .fillBlank(model)?:
            FillBlankStepView(model: model, onTap: viewModel.tapWord)
        case let .ordering(model)?:
            OrderingStepView(model: model, onTap: viewModel.tapOrderItem)
        case let .matchPairs(model)?:
            MatchPairsStepView(resources: resources, model: model, onTapLeft: viewModel.tapLeft, onTapRight: viewModel.tapRight)
        case let .summary(model)?:
            // The celebration plays, then the player moves on by itself.
            SummaryStepView(resources: resources, model: model, onCelebrated: viewModel.autoContinue)
        }
    }

    private var isShowingFeedback: Bool {
        if case .feedback = viewModel.uiModel.footer { true } else { false }
    }

    /// A concept's "Continue" waits for its last part to arrive; a tap on the text brings it sooner.
    private var conceptIsRead: Bool {
        guard case .concept? = viewModel.uiModel.stepModel, let step = viewModel.uiModel.stepIndex else { return true }
        return readConcepts.contains(step)
    }

    @ViewBuilder private var footer: some View {
        switch viewModel.uiModel.footer {
        case let .feedback(model):
            FeedbackPanel(resources: resources, model: model, onContinue: viewModel.primary)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        case .hidden:
            EmptyView()
        case let .button(title, isEnabled):
            LessonButton(title: title, style: viewModel.uiModel.isTip ? .onTip : .filled,
                         isEnabled: isEnabled && conceptIsRead) {
                if viewModel.uiModel.isCover { viewModel.begin() } else { viewModel.primary() }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
    }
}
