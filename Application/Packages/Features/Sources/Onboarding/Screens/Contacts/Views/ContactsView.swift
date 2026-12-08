import DesignSystem
import SwiftUI
import UIKit

/// Contacts (ONB-R37): who is on UVVA, who to invite, an A–Z bar, a search bar once scrolled and "Next".
struct ContactsView<ViewModel: ContactsViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel
    /// The invite going out by the share sheet, when Messages cannot send it.
    @State private var sharing: SharedInvite?
    /// The invite open in Messages (ONB-R37a).
    @State private var messaging: InviteMessage?
    /// How far the search bar has come down with the scroll. Read only by the bar and the shade under it, so
    /// scrolling redraws those two and never this screen.
    @State private var searchReveal = ScrollReveal()
    /// The whole page, in global coordinates, for the pieces of background laid over the list's edges.
    @State private var pageFrame: CGRect?
    @FocusState private var searching: Bool

    /// How far the list scrolls before the search bar starts coming down.
    static var searchReveal: CGFloat { 40 }
    /// Room between the top of the screen and the search bar.
    static var searchTop: CGFloat { 32 }
    /// The list is hidden down to the foot of the bar, then fades back in below it.
    static var searchClear: CGFloat { searchTop + 44 }
    static var searchFade: CGFloat { 40 }
    /// The list fades out at its top…
    static var topFade: CGFloat { 24 }
    /// …and at its foot, just above "Next".
    static var footFade: CGFloat { 48 }

    /// The search bar stays down while it is in use, wherever the list is.
    private var isSearchInUse: Bool { searching || !viewModel.uiModel.query.isEmpty }

    var body: some View {
        let model = viewModel.uiModel
        ZStack(alignment: .bottom) {
            if model.isLoading {
                GrapeLoop(.screen)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    // Lazy: only the rows on screen exist, however long the address book.
                    LazyVStack(spacing: 0) {
                        // While loading only the grapes show: no title, back, "Next" or A–Z bar.
                        ZStack {
                            HStack { BackPillButton { viewModel.back() }; Spacer() }
                            if let title = model.title {
                                Text(title.uppercased())
                                    .font(UVVAFont.sans(10)).tracking(3).opacity(0.8)
                            }
                        }
                        .padding(.horizontal, 24)
                        .opacity(model.isLoading ? 0 : 1)
                        .allowsHitTesting(!model.isLoading)
                        .accessibilityHidden(model.isLoading)

                        if model.noResults {
                            Text(viewModel.uiModel.noResultsMessage)
                                .font(UVVAFont.sans(13))
                                .opacity(0.6)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 40)
                                .padding(.top, 80)
                        } else if !model.isLoading {
                            if model.isApproximate {
                                Text(viewModel.uiModel.closestMessage)
                                    .font(UVVAFont.sans(13))
                                    .opacity(0.6)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 40)
                                    .padding(.top, 30)
                            }
                            if !model.onUVVA.isEmpty {
                                sectionHeader(image: model.accountsIllustration, title: model.onUVVATitle)
                                    .padding(.top, 30)
                                rows(model.onUVVA)
                            }
                            if !model.toInvite.isEmpty {
                                sectionHeader(image: model.inviteIllustration,
                                              title: viewModel.uiModel.inviteContactsWhoArenTOnText)
                                    .padding(.top, model.onUVVA.isEmpty ? 30 : 48)
                                rows(model.toInvite)
                            }
                        }
                    }
                    // Room for the last row to clear the fade at the foot.
                    .padding(.bottom, Self.footFade)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.immediately)
                // The rows end at the list's own edges, not under "Next" or the status bar: a plain rectangle,
                // which costs nothing to compose.
                .clipped()
                // Only the bar's opacity, already clamped: once whole it stops changing and this stops reporting.
                .onScrollGeometryChange(for: Double.self) { geometry in
                    ScrollReveal.opacity(scrolled: geometry.contentOffset.y + geometry.contentInsets.top,
                                         start: Self.searchReveal)
                } action: { _, opacity in
                    searchReveal.opacity = opacity
                }
                // The list fades out into the photo itself: pieces of the same background laid over its edges,
                // instead of a mask that would redraw the whole list off screen on every frame of the scroll.
                .overlay(alignment: .top) {
                    ZStack(alignment: .top) {
                        edge(height: Self.topFade, fadesDown: true)
                        ScrollRevealed(searchReveal, isShown: isSearchInUse) {
                            edge(height: Self.searchClear + Self.searchFade, fadesDown: true,
                                 solid: Self.searchClear)
                        }
                    }
                }
                .overlay(alignment: .bottom) { edge(height: Self.footFade, fadesDown: false) }
                .overlay(alignment: .top) {
                    if !model.isLoading {
                        ScrollRevealed(searchReveal, isShown: isSearchInUse) {
                            SearchField(text: Binding(get: { viewModel.uiModel.query },
                                                      set: { viewModel.updateQuery($0) }),
                                        prompt: viewModel.uiModel.searchContactsText,
                                        isFocused: $searching, onCancel: {})
                                // The glass shows the page photo already blurred, not a live blur and shine: those are
                                // only drawn once the bar shows, and the first scroll stopped while they were.
                                .environment(\.backdropFrame, pageFrame)
                                .environment(\.glassShine, false)
                                .padding(.horizontal, 24)
                                .padding(.top, Self.searchTop)
                        }
                    }
                }
                .overlay(alignment: .trailing) {
                    if !model.isLoading {
                        AlphabetIndex(letters: model.letters) { letter in
                            withAnimation {
                                proxy.scrollTo(ContactsPresentationBuilder.anchor(for: letter), anchor: .top)
                            }
                        }
                        .padding(.trailing, 6)
                    }
                }
                // Fixed at the foot of the screen; the list ends just above it.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    ActionButton(viewModel.uiModel.nextText, action: viewModel.finishContacts)
                        .background { NextButtonShadow() }
                        .padding(.horizontal, 30)
                        .padding(.bottom, 12)
                        .opacity(model.isLoading ? 0 : 1)
                        .allowsHitTesting(!model.isLoading)
                        .accessibilityHidden(model.isLoading)
                }
            }
        }
        .background {
            // The page's place on screen, once per layout (never per scroll), for the edges' background: this
            // screen's frame grown by its safe area, as the background fills the whole page.
            Color.clear
                .onGeometryChange(for: CGRect.self) { proxy in
                    let frame = proxy.frame(in: .global), insets = proxy.safeAreaInsets
                    return CGRect(x: frame.minX - insets.leading, y: frame.minY - insets.top,
                                  width: frame.width + insets.leading + insets.trailing,
                                  height: frame.height + insets.top + insets.bottom)
                } action: { pageFrame = $0 }
        }
        .animation(.easeOut(duration: 0.3), value: model.isLoading)
        .task { await viewModel.loadContacts() }
        .sheet(item: $sharing) { invite in
            Group {
                if let image = invite.image {
                    ActivityShareSheet(image: image, message: viewModel.uiModel.inviteText) { sharing = nil }
                } else if let link = viewModel.uiModel.inviteLink {
                    ActivityShareSheet(message: viewModel.uiModel.inviteMessage, link: link) { sharing = nil }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $messaging) { message in
            MessageComposer(message: message) { sent in
                if sent { viewModel.markInvited(message.rowID) }
                messaging = nil
            }
            .ignoresSafeArea()
        }
    }

    private func sectionHeader(image: Image, title: String) -> some View {
        VStack(spacing: 0) {
            image.resizable().scaledToFit().frame(width: 60, height: 84)
            Text(title)
                .font(UVVAFont.sans(18, .ultraLight))
                .tracking(-0.2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .padding(.top, 22)
        }
        .padding(.bottom, 14)
    }

    /// Straight in the lazy stack, so each row is made only when it comes on screen. Identified by `scrollID`:
    /// the first row of each letter carries its anchor, for the A–Z bar.
    private func rows(_ rows: [ContactRowUIModel]) -> some View {
        ForEach(rows, id: \.scrollID) { row in
            ContactRow(row: row) { tap(row) }
                .padding(.leading, 20)
                .padding(.trailing, 34)
        }
    }

    /// A strip of the page's own background over an edge of the list, `solid` points whole and then fading out
    /// (downwards from the top edge, upwards from the foot). Flattened into one picture that only changes with the
    /// layout, so the list scrolls under it without a mask or a live effect.
    @ViewBuilder
    private func edge(height: CGFloat, fadesDown: Bool, solid: CGFloat = 0) -> some View {
        if let pageFrame {
            let solidEnd = solid / height
            PageBackgroundPiece(photo: SoftPageBackground.photo, pageFrame: pageFrame)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: solidEnd),
                                           .init(color: .clear, location: 1)],
                                   startPoint: fadesDown ? .top : .bottom, endPoint: fadesDown ? .bottom : .top)
                }
                .drawingGroup()
                .frame(height: height)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func tap(_ row: ContactRowUIModel) {
        switch row.state {
        case .add: Task { await viewModel.add(row.id) }
        case .invite, .invited:
            invite(row)
        case .requested: break
        }
    }

    /// ONB-R37a: by SMS to the contact's number, with the text, the link and the picture; without Messages,
    /// through the share sheet.
    private func invite(_ row: ContactRowUIModel) {
        let model = viewModel.uiModel
        let art = InviteArt(name: model.inviteName, map: model.inviteMap).jpeg()
        if MessageComposer.canSend, let phone = row.phone {
            messaging = InviteMessage(rowID: row.id, phone: phone, text: model.inviteText, image: art)
        } else {
            viewModel.markInvited(row.id)
            sharing = SharedInvite(image: art.flatMap(UIImage.init(data:)))
        }
    }
}

/// The shadow under "Next", drawn once into a picture of its own: a shadow on the button itself is worked out again
/// on every frame while the list scrolls under it, around both the capsule and its title.
private struct NextButtonShadow: View {
    /// Room around the capsule for the blur, inside the picture.
    private static let room: CGFloat = 40

    var body: some View {
        Capsule()
            .fill(Color(hex: 0x12180E).opacity(0.45))
            .offset(y: 10)
            .blur(radius: 15)
            .padding(Self.room)
            .drawingGroup()
            .padding(-Self.room)
            .allowsHitTesting(false)
    }
}

/// An invite going out by the share sheet.
private struct SharedInvite: Identifiable {
    let id = UUID()
    var image: UIImage?
}
