#if os(iOS)
import DesignSystem
import SwiftUI

private struct GrapeInfoSheet: View {
    @Environment(GrapeCatalogStore.self) private var catalog: GrapeCatalogStore?
    private let name: String

    init(name: String) {
        self.name = name
    }

    var body: some View {
        let profile = catalog?.profile(named: name)
        let paragraphs = profile?.paragraphs
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(paragraphs == nil ? name : profile?.title ?? name)
                    .font(UVVAFont.redGrapes(24))
                    .accessibilityAddTraits(.isHeader)
                if let paragraphs {
                    NotePaperInsights(insights: insights(for: paragraphs), ink: UVVAColor.creamFill)
                } else if catalog?.isLoaded == false {
                    // Opened before the catalog arrived: the sheet fills in by itself when it does.
                    GrapeLoop()
                        .frame(width: 60, height: 84)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                } else {
                    Text("We don’t know this grape yet", bundle: .module)
                }
            }
            .font(.body)
            .lineSpacing(5)
            .foregroundStyle(UVVAColor.creamFill)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 30)
            .padding(.vertical, 36)
        }
        .task { await catalog?.load() }
        .presentationBackground { PageBackground(photo: UVVAPhoto.hills, veiled: true) }
        .presentationDetents(paragraphs == nil ? [.medium] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
    }

    private func insights(for paragraphs: [String]) -> [NoteInsightUIModel] {
        let sections: [(icon: NoteInsightUIModel.Icon, title: String)] = [
            (.palate, String(localized: "Wine", bundle: .module)),
            (.region, String(localized: "Origin", bundle: .module)),
            (.history, String(localized: "Trivia / History", bundle: .module))
        ]
        let history = paragraphs.dropFirst(2)
        var texts = Array(paragraphs.prefix(2))
        if !history.isEmpty {
            texts.append(history.joined(separator: "\n\n"))
        }
        return zip(sections, texts).map { section, text in
            NoteInsightUIModel(icon: section.icon, tone: .known, category: section.title, text: text)
        }
    }
}
/// The same chip actions and presentation on the personal and friend maps.
public struct GrapeChips: View {
    private struct Selection: Identifiable {
        let id: String
    }

    private let names: [String]
    @State private var selection: Selection?

    public init(names: [String]) {
        self.names = names
    }

    public var body: some View {
        FlowLayout(spacing: 6, lineSpacing: 8) {
            ForEach(names, id: \.self) { name in
                Chip(text: name) { selection = Selection(id: name) }
            }
        }
        .sheet(item: $selection) { GrapeInfoSheet(name: $0.id) }
    }
}
#endif
