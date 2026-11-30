import Testing
@testable import Core

/// A real wine list, two columns, read by Vision as the app reads it (WINELIST-R04): each wine's title in bold, what
/// it is in two or three lines under it, then "Taça (150 ml) …… 33" and "Garrafa (750 ml) …… 120".
struct WineListMenuTests {
    @Test func WINELIST_R04_theTitle_isTheWineAsPrinted_andTheServings_areItsPrices() {
        let entries = WineListParser.entries(in: Self.lines)
        #expect(entries.map(\.name) == [
            "Casa Valduga Premium Brut", "Chandon Réserve Brut",
            "Tempos de Góes Reserva Sauvignon Blanc 2021", "Château Los Boldos Chardonnay Tradition Réserve 2021",
            "Faces do Brasil Pinot Noir 2021", "Le Jaja de Jau Rosé de Syrah 2020",
            "Guaspari Vale da Pedra Syrah 2020", "Las Perdices Reserva Cabernet Sauvignon 2018",
            "Bersaglio Rosso di Montalcino D.O.C. 2019",
            "Jerez Premium Cream", "Valdouro Ruby"
        ])
        // By the bottle when there is one; a dose of the sweet ones.
        #expect(entries.map(\.price) == [150, 165, 120, 150, 90, 180, 230, 180, 330, 55, 40])
        #expect(entries.map(\.sectionType) == ["Sparkling", "Sparkling", "White", "White", "Rosé", "Rosé",
                                               "Red", "Red", "Red", "Fortified", "Fortified"])
        #expect(entries.first?.details.first == "Espumante Brut | 70% Chardonnay e")
    }

    @Test func WINELIST_R04_servings_areNeverAWine() {
        #expect(WineListSection.isServing("Garrafa (750 ml)"))
        #expect(WineListSection.isServing("Taça (187 ml)"))
        #expect(WineListSection.isServing("Dose (50 ml)"))
        #expect(!WineListSection.isServing("Garrafeira Particular 2015"))
    }

    // MARK: WINELIST-R04a · Doces

    @Test func WINELIST_R04a_underSweets_onlyWhatSaysWine() {
        let line = { (text: String, row: Int) in WineListLine(text, minX: 0.08, minY: 0.05 + Double(row) * 0.03, width: 0.6) }
        let entries = WineListParser.entries(in: [
            line("Tintos", 0),
            line("Quinta do Crasto", 1),
            line("Douro 45", 2),
            line("Doces (Sweet)", 3),
            line("Valdouro Ruby", 4),
            line("Vinho do Porto | Touriga Nacional", 5),
            line("Dose (50 ml) 40", 6),
            line("Pudim de leite", 7),
            line("Fatia 12", 8)
        ])
        #expect(entries.map(\.name) == ["Quinta do Crasto", "Valdouro Ruby"])
        #expect(entries.last?.sectionType == "Fortified")
    }

    private static let lines: [WineListLine] = [
        .init("NOSSOS VINHOS", minX: 0.2340, minY: 0.0259, width: 0.5167, height: 0.0265),
        .init("(OUR WINES)", minX: 0.3435, minY: 0.0608, width: 0.2948, height: 0.0236),
        .init("ESPUMANTES (SPARKLING WINES)", minX: 0.0395, minY: 0.1119, width: 0.3951, height: 0.0131),
        .init("Casa Valduga Premium Brut", minX: 0.0426, minY: 0.1439, width: 0.3283, height: 0.0116),
        .init("Espumante Brut | 70% Chardonnay e", minX: 0.0393, minY: 0.1573, width: 0.4017, height: 0.0158),
        .init("30% Pinot Noir | Serra do Sudeste,", minX: 0.0393, minY: 0.1722, width: 0.3743, height: 0.0154),
        .init("Rio Grande do Sul, Brasil", minX: 0.0426, minY: 0.1890, width: 0.2553, height: 0.0104),
        .init("Taça (187 ml)", minX: 0.0394, minY: 0.2193, width: 0.1339, height: 0.0134),
        .init("Garrafa (750 ml)", minX: 0.0395, minY: 0.2340, width: 0.1733, height: 0.0132),
        .init(".45", minX: 0.4195, minY: 0.2195, width: 0.0334, height: 0.0116),
        .init("150", minX: 0.4103, minY: 0.2340, width: 0.0426, height: 0.0131),
        .init("Chandon Réserve Brut", minX: 0.0395, minY: 0.2645, width: 0.2675, height: 0.0131),
        .init("Espumante Brut | 30% Chardonnay,", minX: 0.0395, minY: 0.2804, width: 0.3860, height: 0.0132),
        .init("30% Riesling Itálico e 40% Pinot Noir", minX: 0.0395, minY: 0.2950, width: 0.3891, height: 0.0146),
        .init("| Serra Gaúcha, Brasil", minX: 0.0365, minY: 0.3108, width: 0.2280, height: 0.0135),
        .init("Taça (187 ml).", minX: 0.0363, minY: 0.3410, width: 0.1403, height: 0.0142),
        .init("Garrafa (750 ml)", minX: 0.0395, minY: 0.3559, width: 0.1702, height: 0.0135),
        .init(".50", minX: 0.4164, minY: 0.3416, width: 0.0365, height: 0.0116),
        .init("….165", minX: 0.4073, minY: 0.3561, width: 0.0456, height: 0.0131),
        .init("BRANCOS (WHITE)", minX: 0.0395, minY: 0.3866, width: 0.2219, height: 0.0131),
        .init("Tempos de Góes Reserva Sauvignon", minX: 0.0363, minY: 0.4158, width: 0.4017, height: 0.0162),
        .init("Blanc 2021", minX: 0.0395, minY: 0.4330, width: 0.1216, height: 0.0118),
        .init("Vinho branco seco | 100% Sauvignon", minX: 0.0393, minY: 0.4464, width: 0.4017, height: 0.0161),
        .init("Blanc | Vinicola Góes (São Roque,", minX: 0.0393, minY: 0.4622, width: 0.3622, height: 0.0148),
        .init("São Paulo, Brasil) | Teor alcoólico 12,5%", minX: 0.0395, minY: 0.4780, width: 0.4134, height: 0.0135),
        .init("Taça (150 ml)", minX: 0.0390, minY: 0.5082, width: 0.1379, height: 0.0145),
        .init("Garrafa (750 ml)", minX: 0.0395, minY: 0.5247, width: 0.1702, height: 0.0119),
        .init("33", minX: 0.4225, minY: 0.5087, width: 0.0334, height: 0.0116),
        .init("120", minX: 0.4103, minY: 0.5247, width: 0.0426, height: 0.0116),
        .init("Château Los Boldos Chardonnay", minX: 0.0422, minY: 0.5528, width: 0.3867, height: 0.0157),
        .init("Tradition Réserve 2021", minX: 0.0395, minY: 0.5698, width: 0.2705, height: 0.0131),
        .init("Vinho branco | 100% Chardonnay |", minX: 0.0395, minY: 0.5856, width: 0.3769, height: 0.0135),
        .init("Vinícola Château Los Boldos (Vale do", minX: 0.0395, minY: 0.6002, width: 0.3921, height: 0.0131),
        .init("Cachapoal, Chile) | Teor alcoólico 13%", minX: 0.0395, minY: 0.6163, width: 0.4073, height: 0.0132),
        .init("Taça (150 ml)....", minX: 0.0394, minY: 0.6465, width: 0.1613, height: 0.0151),
        .init("Garrafa (750 ml)", minX: 0.0395, minY: 0.6613, width: 0.1702, height: 0.0132),
        .init(".. 36", minX: 0.4134, minY: 0.6468, width: 0.0426, height: 0.0116),
        .init(". 150", minX: 0.4073, minY: 0.6613, width: 0.0456, height: 0.0116),
        .init("ROSÉS (ROSES)", minX: 0.0390, minY: 0.6888, width: 0.1834, height: 0.0166),
        .init("Faces do Brasil Pinot Noir 2021", minX: 0.0395, minY: 0.7224, width: 0.3617, height: 0.0131),
        .init("Vinho rosé | 80% Pinot Noir, 15% Merlot", minX: 0.0395, minY: 0.7382, width: 0.4164, height: 0.0118),
        .init("e 5% Touriga Nacional | Lidio Carraro", minX: 0.0395, minY: 0.7528, width: 0.3891, height: 0.0146),
        .init("(Encruzilhada do Sul, Serra do Sudeste,", minX: 0.0391, minY: 0.7662, width: 0.4142, height: 0.0174),
        .init("Rio Grande do Sul, Brasil)", minX: 0.0395, minY: 0.7832, width: 0.2644, height: 0.0135),
        .init("| Teor alcoólico 12%", minX: 0.0365, minY: 0.7994, width: 0.2158, height: 0.0116),
        .init("Garrafa (750 ml)", minX: 0.0395, minY: 0.8283, width: 0.1733, height: 0.0135),
        .init(".90", minX: 0.4195, minY: 0.8285, width: 0.0334, height: 0.0131),
        .init("Le Jaja de Jau Rosé de Syrah 2020", minX: 0.0363, minY: 0.8589, width: 0.4015, height: 0.0157),
        .init("Vinho rosé | 100% Syrah | Château de", minX: 0.0395, minY: 0.8750, width: 0.4043, height: 0.0146),
        .init("Jau (Roussillon, França)", minX: 0.0365, minY: 0.8908, width: 0.2432, height: 0.0135),
        .init("| Teor alcoólico 12%", minX: 0.0365, minY: 0.9054, width: 0.2158, height: 0.0132),
        .init("Taça (150 ml)...", minX: 0.0393, minY: 0.9356, width: 0.1523, height: 0.0154),
        .init("Garrafa (750 ml)", minX: 0.0395, minY: 0.9520, width: 0.1702, height: 0.0116),
        .init("40", minX: 0.4164, minY: 0.9360, width: 0.0365, height: 0.0116),
        .init("180", minX: 0.4103, minY: 0.9520, width: 0.0426, height: 0.0116),
        .init("TINTOS (RED)", minX: 0.5319, minY: 0.1119, width: 0.1581, height: 0.0131),
        .init("Guaspari Vale da Pedra Syrah 2020", minX: 0.5319, minY: 0.1424, width: 0.4164, height: 0.0147),
        .init("Vinho tinto | 100% Syrah | Guaspari", minX: 0.5319, minY: 0.1582, width: 0.3739, height: 0.0135),
        .init("(Serra da Mantiqueira, São Paulo, Brasil)", minX: 0.5319, minY: 0.1744, width: 0.4134, height: 0.0116),
        .init("Teor alcoólico 14,5%", minX: 0.5319, minY: 0.1890, width: 0.2310, height: 0.0116),
        .init("Taça (150 ml)", minX: 0.5319, minY: 0.2194, width: 0.1399, height: 0.0133),
        .init("Garrafa (750 ml)....", minX: 0.5319, minY: 0.2340, width: 0.2006, height: 0.0132),
        .init(".58", minX: 0.9210, minY: 0.2195, width: 0.0334, height: 0.0116),
        .init(".... 230", minX: 0.8875, minY: 0.2340, width: 0.0669, height: 0.0132),
        .init("Las Perdices Reserva Cabernet", minX: 0.5319, minY: 0.2658, width: 0.3708, height: 0.0119),
        .init("Sauvignon 2018", minX: 0.5319, minY: 0.2804, width: 0.1945, height: 0.0147),
        .init("Vinho tinto | 100% Cabernet Sauvignon", minX: 0.5317, minY: 0.2936, width: 0.4230, height: 0.0163),
        .init("| Vinícola Las Perdices (Mendoza,", minX: 0.5348, minY: 0.3099, width: 0.3499, height: 0.0128),
        .init("Argentina) | Teor alcoólico 14%", minX: 0.5317, minY: 0.3246, width: 0.3318, height: 0.0158),
        .init("Taça (150 ml)", minX: 0.5318, minY: 0.3559, width: 0.1370, height: 0.0150),
        .init("Garrafa (750 ml) ..", minX: 0.5319, minY: 0.3721, width: 0.1884, height: 0.0131),
        .init(",40", minX: 0.9149, minY: 0.3561, width: 0.0365, height: 0.0116),
        .init("…180", minX: 0.8997, minY: 0.3721, width: 0.0517, height: 0.0116),
        .init("Bersaglio Rosso di Montalcino", minX: 0.5319, minY: 0.4026, width: 0.3587, height: 0.0146),
        .init("D.O.C. 2019", minX: 0.5319, minY: 0.4172, width: 0.1520, height: 0.0147),
        .init("Vinho tinto | Sangiovese | Bersaglio", minX: 0.5350, minY: 0.4330, width: 0.3799, height: 0.0118),
        .init("(Martoccia, Toscana, Itália)", minX: 0.5319, minY: 0.4491, width: 0.2827, height: 0.0116),
        .init("Teor alcoólico 14%", minX: 0.5289, minY: 0.4634, width: 0.2188, height: 0.0135),
        .init("Taça (150 ml)", minX: 0.5319, minY: 0.4942, width: 0.1368, height: 0.0131),
        .init("Garrafa (750 ml)...", minX: 0.5319, minY: 0.5084, width: 0.1945, height: 0.0135),
        .init(".94", minX: 0.9179, minY: 0.4942, width: 0.0334, height: 0.0116),
        .init(".330", minX: 0.8997, minY: 0.5087, width: 0.0517, height: 0.0116),
        .init("DOCES (SWEET)", minX: 0.5319, minY: 0.5392, width: 0.1854, height: 0.0131),
        .init("Jerez Premium Cream", minX: 0.5289, minY: 0.5709, width: 0.2614, height: 0.0119),
        .init("Vinho Jerez | Uvas Palomino e Pedro", minX: 0.5317, minY: 0.5843, width: 0.3834, height: 0.0146),
        .init("Ximénez | Bodegas Rey Fernando de", minX: 0.5319, minY: 0.6002, width: 0.3982, height: 0.0146),
        .init("Castilla (Jerez de La Frontera, Espanha)", minX: 0.5319, minY: 0.6163, width: 0.4073, height: 0.0132),
        .init("| Teor alcoólico 17,5%", minX: 0.5289, minY: 0.6306, width: 0.2340, height: 0.0135),
        .init("Dose (50 ml).", minX: 0.5318, minY: 0.6610, width: 0.1492, height: 0.0137),
        .init("…55", minX: 0.9119, minY: 0.6613, width: 0.0395, height: 0.0131),
        .init("Valdouro Ruby", minX: 0.5312, minY: 0.6900, width: 0.1806, height: 0.0167),
        .init("Vinho do Porto | Uva Touriga Nacional |", minX: 0.5319, minY: 0.7078, width: 0.4134, height: 0.0132),
        .init("Wiese & Krohn, Familia Falcão (Portugal)", minX: 0.5319, minY: 0.7224, width: 0.4255, height: 0.0147),
        .init("| Teor alcoólico 19%", minX: 0.5289, minY: 0.7382, width: 0.2158, height: 0.0118),
        .init("Dose (50 ml)", minX: 0.5317, minY: 0.7682, width: 0.1403, height: 0.0144),
        .init(".40", minX: 0.9119, minY: 0.7674, width: 0.0365, height: 0.0131),
        .init("a abrahão", minX: 0.6380, minY: 0.8613, width: 0.1981, height: 0.0202)
    ]
}
