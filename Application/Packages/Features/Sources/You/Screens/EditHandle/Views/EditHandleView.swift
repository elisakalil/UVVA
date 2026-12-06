import DesignSystem
import SwiftUI

/// Change the handle (YOU-R14b), in the sheet of the account rows, like the name.
struct EditHandleView<ViewModel: EditHandleViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        let model = viewModel.uiModel
        YouSheet(title: model.yourHandleText, height: 340) {
            HStack(spacing: 2) {
                Text(verbatim: "@").font(UVVAFont.sans(26)).opacity(0.5).accessibilityHidden(true)
                TextField("", text: Binding(get: { viewModel.uiModel.handle }, set: { viewModel.updateHandle($0) }))
                    .font(UVVAFont.sans(26))
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .submitLabel(.done)
                    .focused($focused)
                    .accessibilityLabel(model.yourHandleText)
            }
            .padding(.bottom, 13)
            .overlay(alignment: .bottom) { Rectangle().opacity(0.3).frame(height: 0.5) }
            .padding(.top, 26)
            Text(model.validationMessage.uppercased())
                .font(UVVAFont.sans(9)).tracking(2.3).opacity(0.35).padding(.top, 16)
            if let notice = model.notice {
                Text(notice).font(UVVAFont.sans(12)).padding(.top, 12)
            }
            Spacer(minLength: 20)
            ActionButton(model.saveText, isEnabled: model.canSave) {
                Task { if await viewModel.saveHandle() { dismiss() } }
            }
        }
        .onAppear { viewModel.prepare(); focused = true }
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        EditHandleView(viewModel: EditHandlePreviewViewModel())
    }
}

@MainActor
private final class EditHandlePreviewViewModel: EditHandleViewModelProtocol {
    @Published var uiModel = EditHandleUIModel(handle: "elisa", savedHandle: "elisa")
    func prepare() {}
    func updateHandle(_ handle: String) { uiModel.handle = handle }
    func saveHandle() async -> Bool { true }
}
