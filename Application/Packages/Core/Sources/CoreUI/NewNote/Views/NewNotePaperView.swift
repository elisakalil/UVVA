#if os(iOS)
import Core
import DesignSystem
import SwiftUI

/// The wine and the user's additions, shared by the label reading and the Home's wine sheet.
struct NewNotePaperView: View {
    var model: NewNoteUIModel
    var onAnswer: (Bool) -> Void
    var onRate: (Verdict, Int?) -> Void
    var onNote: (String) -> Void
    var onAddChip: (String, NewNoteChipField) -> Void
    var loadChipOptions: (NewNoteChipField) async -> [String]
    /// A word typed for grapes, notes or pairings, checked by "Add" (CELLAR-R18a).
    var validateChip: (String, NewNoteChipField) async -> ChipWordResult
    var onIntensity: (Double, PalateAxis) -> Void
    var onReplacePhoto: (Data, NewNotePhotoSide) -> Void
    /// CELLAR-R13d: the answer to "Is it the same wine?".
    var onSameWine: (Bool) -> Void
    /// CELLAR-R17c: the producer guessed, confirmed or put right.
    var onProducer: (String) -> Void
    /// CELLAR-R17d: the same for the name.
    var onName: (String) -> Void
    var onSave: () -> Void

    @State private var isCorrectingReading = false
    @State private var readingDraft = ""
    @State private var chipField: NewNoteChipField?
    @State private var isExplainingIntensity = false
    @State private var photoSide: NewNotePhotoSide?
    @State private var isRating = false

    private let ink = UVVAColor.mossDeep

    private var resources: NewNoteResourcesUIModel { model.resources }

    var body: some View {
        ScrollView {
            if let content = model.content {
                // From what the wine is to what the user adds: the name and photos, the certificate, the match and
                // the maps with what they show, the facts, the chips and the intensity. The rating is at the foot.
                VStack(alignment: .leading, spacing: NotePaper.sectionSpacing) {
                    VStack(alignment: .leading, spacing: 28) {
                        VStack(alignment: .leading, spacing: 2) {
                            NotePaperTitle(title: content.title, producer: content.producer)
                            if let doubt = model.doubt { question(doubt, content) }
                        }
                        // Always two photos: without the back label's (a wine already known), the front twice, the
                        // first close on the label, the second as taken.
                        let frontOnly = model.photoBack == nil && model.photoFront != nil
                        NotePhotoPair {
                            photo(model.photoFront, side: .front, label: resources.frontStepText, zoomed: frontOnly)
                        } back: {
                            photo(frontOnly ? model.photoFront : model.photoBack, side: .back,
                                  label: resources.backStepText, isStandIn: frontOnly)
                        }
                    }
                    if let certificate = content.certificate {
                        WineCertificateCard(certificate: certificate)
                    }
                    NotePaperPersonal(match: content.match, insights: content.insights, profile: content.profile,
                                      palate: content.palate, shared: content.matchShared,
                                      apart: content.matchApart, resources: resources.paper)
                    NotePaperFacts(content: content, resources: resources.paper)
                    VStack(alignment: .leading, spacing: 20) {
                        ForEach([NewNoteChipField.grapes, .notes, .pairings]) { field in
                            NotePaperChips(label: chipTitle(field), chips: content.chips(field),
                                           addLabel: resources.paper.addText(chipTitle(field))) {
                                chipField = field
                            }
                        }
                    }
                    // The model's dishes join the pairings after the note opens (CELLAR-R17).
                    .animation(.easeOut(duration: 0.3), value: content.chips(.pairings))
                    NotePaperIntensity(title: resources.paper.intensityText, profile: content.profile,
                                       infoLabel: TastingGuideCopy.title,
                                       onInfo: { isExplainingIntensity = true }, onPick: onIntensity)
                    #if DEBUG
                    if let text = model.readingDebugText {
                        NewNoteReadingDebugView(text: text, export: model.readingExport)
                    }
                    if !model.readingOCRRows.isEmpty {
                        NewNoteReadingTables(ocr: model.readingOCRRows, considered: model.readingConsideredRows)
                    }
                    #endif
                }
                .padding(.horizontal, 26)
                .padding(.top, 42)
                .padding(.bottom, 24)
            }
        }
        .scrollIndicators(.hidden)
        // "Save note" stays at the foot while the paper scrolls under it.
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .disabled(model.isWorking)
        .foregroundStyle(ink)
        .background(UVVAColor.parchment.ignoresSafeArea())
        .preferredColorScheme(.light)
        .sheet(item: $photoSide) { side in
            NewNotePhotoSheet(resources: resources) { data in
                onReplacePhoto(data, side)
            }
        }
        .sheet(isPresented: $isRating) {
            NoteRatingSheet(resources: resources.rating, verdict: model.currentVerdict, score: model.currentScore,
                            note: model.draftNote,
                            onSave: { verdict, score, note in
                                onRate(verdict, score)
                                onNote(note)
                                return true
                            },
                            onNotTasted: model.isRatedBefore || model.currentVerdict == nil ? nil : { onAnswer(false) })
        }
        .sheet(isPresented: $isExplainingIntensity) {
            NewNoteTastingGuide()
        }
        .sheet(item: $chipField) { field in
            NewNoteChipSheet(title: chipTitle(field), resources: resources,
                             existing: model.wine.map { field.values(in: $0) } ?? [],
                             writing: NewNoteChipWriting(kind: field.wordKind) { await validateChip($0, field) },
                             display: field == .notes ? { WineCatalogText.notes($0) } : { $0 },
                             loadOptions: { await loadChipOptions(field) }) { values in
                for value in values { onAddChip(value, field) }
            }
        }
    }

    /// The rating, outlined, over "Add to cellar" ("Save to cellar" on a saved note being edited), both always there:
    /// unrated, the wine goes in as Not yet.
    private var footer: some View {
        VStack(spacing: 10) {
            if let question = model.vintageQuestion {
                WineTastingActions(question: .init(text: question.text, choices: [
                    .init(title: question.sameText) { onSameWine(true) },
                    .init(title: question.otherText) { onSameWine(false) }
                ]), primaryTitle: nil)
                .padding(.bottom, 8)
            }
            if let error = model.errorText {
                Text(error).font(UVVAFont.sans(12)).opacity(0.74)
            }
            WineSheetButton(title: resources.rating.linkText(model.currentVerdict, score: model.currentScore),
                            style: .choice) {
                isRating = true
            }
            WineTastingActions(question: nil, primaryTitle: model.isEditing ? resources.saveToCellarText : resources.addToCellarText,
                               isPrimaryEnabled: !model.isWorking) {
                onSave()
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background {
            UVVAColor.parchment.ignoresSafeArea(edges: .bottom)
                // The paper fades into the foot instead of being cut by it.
                .overlay(alignment: .top) {
                    LinearGradient(colors: [UVVAColor.parchment.opacity(0), UVVAColor.parchment],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 24)
                        .offset(y: -24)
                        .allowsHitTesting(false)
                }
        }
    }

    /// The photo or vineyard placeholder. The front placeholder shows the add prompt.
    /// `zoomed`: closer on the middle of the photo, where the label is. `isStandIn`: the front shown in the back's
    /// place, which still asks for the back photo when tapped.
    private func photo(_ data: Data?, side: NewNotePhotoSide, label: String, zoomed: Bool = false,
                       isStandIn: Bool = false) -> some View {
        Button {
            photoSide = side
        } label: {
            Color.clear
                .frame(height: 220)
                .overlay {
                    if let data, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .scaleEffect(zoomed ? 1.8 : 1)
                    } else {
                        UVVAPhoto.background.resizable().scaledToFill()
                            .overlay {
                                if side == .front {
                                    NotePalette.veil.opacity(0.5)
                                    HStack(spacing: 8) {
                                        Text(resources.addPhotoText.uppercased())
                                            .font(UVVAFont.sans(10, .medium))
                                            .tracking(2.6)
                                        Image(systemName: resources.addPhotoIcon)
                                            .font(.system(size: 12, weight: .regular))
                                    }
                                    .foregroundStyle(UVVAColor.creamFill)
                                    .padding(.horizontal, 8)
                                }
                            }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(data == nil || isStandIn ? resources.addPhotoText : resources.changePhotoText)
        .accessibilityHint(label)
    }

    /// "Is this the name?  Yes · Correct it", under what was only guessed from the label (CELLAR-R17c, R17d).
    private func question(_ doubt: LabelDoubt, _ content: NotePaperContent) -> some View {
        let isName = doubt == .name
        let value = isName ? content.title : content.producer
        let field = isName ? resources.nameFieldText : resources.producerFieldText
        let answer = isName ? onName : onProducer
        return HStack(spacing: 18) {
            Text(isName ? resources.nameQuestionText : resources.producerQuestionText).opacity(0.62)
            Button(resources.yesText) { answer(value) }.underline()
            Button(resources.correctReadingText) {
                readingDraft = value
                isCorrectingReading = true
            }
            .underline()
        }
        .buttonStyle(.plain)
        .font(UVVAFont.sans(12))
        .frame(minHeight: 44)
        .alert(field, isPresented: $isCorrectingReading) {
            TextField(field, text: $readingDraft)
            Button(resources.cancelText, role: .cancel) {}
            Button(resources.saveReadingText) { answer(readingDraft) }
        }
    }

    private func chipTitle(_ field: NewNoteChipField) -> String {
        switch field {
        case .grapes: resources.paper.grapesText
        case .notes: resources.paper.notesText
        case .pairings: resources.paper.pairingsText
        }
    }
}
#endif
