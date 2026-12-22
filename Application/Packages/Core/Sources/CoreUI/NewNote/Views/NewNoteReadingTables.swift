#if os(iOS)
import SwiftUI

/// At the end of the note of a wine just scanned (debug builds): "Dados lidos do OCR", the lines the OCR gave on each
/// side before any cleaning, and "Dados considerados para a tela após tratamentos", what the note shows of the wine
/// after the cleaning, the parser and the catalog.
struct NewNoteReadingTables: View {
    var ocr: [NewNoteReadingRow]
    var considered: [NewNoteReadingRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            table("Dados lidos do OCR", rows: ocr)
            table("Dados considerados para a tela após tratamentos", rows: considered)
        }
        .padding(.top, 40)
    }

    private func table(_ title: String, rows: [NewNoteReadingRow]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .padding(.bottom, 10)
            ForEach(rows) { row in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(row.label)
                        .font(.system(size: 11, weight: .medium))
                        .opacity(0.6)
                        .frame(width: 92, alignment: .leading)
                    Text(row.value)
                        .font(.system(size: 11, design: .monospaced))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 8)
                .overlay(alignment: .top) { Rectangle().fill(NotePalette.ink.opacity(0.12)).frame(height: 0.5) }
            }
        }
        .foregroundStyle(NotePalette.ink)
        .padding(14)
        .background(NotePalette.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}
#endif
