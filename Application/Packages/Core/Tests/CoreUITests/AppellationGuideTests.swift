import Core
import Foundation
import Match
import Testing
@testable import CoreUI

/// What the certificate card says of an appellation (CELLAR-R30): the place and why it earned its seal, its grapes,
/// and what its seal asks of the wine.
struct AppellationGuideTests {
    private func wine(_ classification: String, country: String) -> Wine {
        Wine(id: "w", name: "Retrato", origin: "", country: country, classification: classification,
             profile: PalateMap([:]), appellationInsight: "The catalog's line.")
    }

    private func lines(_ classification: String, country: String,
                       guide: AppellationGuide = .bundled(language: "en")) throws -> [String] {
        let certificate = try #require(Certification.make(for: wine(classification, country: country)))
        return WineCertificateUIModel.explanation(of: certificate, guide: guide)
    }

    // MARK: The bundled texts

    @Test func CELLAR_R30_everyRecord_speaksEveryLanguage() {
        let records = AppellationGuide.bundledRecords.records
        #expect(records.count > 600)
        for (name, texts) in records {
            let english = texts["en"]
            let portuguese = texts["pt-BR"]
            #expect(english != nil && portuguese != nil, "\(name) misses a language")
            // The same lines in both: a field written in one language only would leave the other card shorter.
            #expect((english?.region == nil) == (portuguese?.region == nil), "\(name): region")
            #expect((english?.grapes == nil) == (portuguese?.grapes == nil), "\(name): grapes")
            #expect((english?.method == nil) == (portuguese?.method == nil), "\(name): method")
        }
    }

    @Test func CELLAR_R30_aName_isFoundWhateverItsAccentsOrAliases() {
        let guide = AppellationGuide.bundled(language: "pt-BR")
        #expect(guide.entry(for: "Douro")?.region?.contains("1756") == true)
        #expect(guide.entry(for: "DOURO")?.region == guide.entry(for: "Douro")?.region)
        #expect(guide.entry(for: "Rias Baixas") != nil)
        #expect(guide.entry(for: "Port")?.region == guide.entry(for: "Porto")?.region)
        #expect(guide.entry(for: "Nowhere Valley") == nil)
    }

    // MARK: The card

    @Test func CELLAR_R30_aKnownPlace_saysRegionGrapesAndMethod() throws {
        let lines = try lines("Douro DOP", country: "Portugal")
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("**Region:**") && lines[0].contains("1756"))
        #expect(lines[1].hasPrefix("**Grapes:**") && lines[1].contains("Touriga Nacional"))
        #expect(lines[2].hasPrefix("**Method:**") && lines[2].contains("Portugal's highest"))
    }

    @Test func CELLAR_R30_aDoc_meansOneThingInPortugalAndAnotherInItaly() throws {
        let portugal = try lines("Douro DOC", country: "Portugal").last
        let italy = try lines("Sicilia DOC", country: "Italy").last
        #expect(portugal != italy)
        #expect(italy?.contains("four levels") == true)
    }

    @Test func CELLAR_R30_aPlaceWithItsOwnRules_saysThemInsteadOfTheCategorys() throws {
        let method = try lines("Barolo DOCG", country: "Italy").last
        #expect(method?.contains("3 years") == true)
    }

    @Test func CELLAR_R30_aSpanishDo_isReadAsOne() throws {
        let lines = try lines("Ribera del Duero DO", country: "Spain")
        #expect(lines.first?.contains("Vega Sicilia") == true)
        #expect(lines.last?.contains("Above DO") == true)
    }

    @Test func CELLAR_R30_aPlaceTheGuideDoesNotKnow_saysOnlyTheCategorysRules() throws {
        let lines = try lines("Nowhere Valley AOC", country: "France")
        #expect(lines.count == 1)
        #expect(lines.first?.hasPrefix("**Method:**") == true)
    }

    @Test func CELLAR_R30_nothingToSay_fallsBackOnTheCatalog() throws {
        let model = try #require(WineCertificateUIModel(wine: wine("Nowhere Valley", country: "Atlantis")))
        #expect(model.sections.first?.lines == ["The catalog's line."])
    }

    // MARK: The title of a regional wine

    private func card(_ classification: String, country: String, designation: String? = nil) throws
        -> WineCertificateUIModel {
        var wine = wine(classification, country: country)
        wine.designation = designation
        let certificate = try #require(Certification.make(for: wine, prevalence: nil))
        return WineCertificateUIModel(certificate, prevalence: nil, guide: .bundled(language: "en"))
    }

    @Test func CELLAR_R30_aRegionalWine_saysWhereItIsFrom() throws {
        #expect(try card("Vinho Regional Lisboa", country: "Portugal").headline == "Regional wine from Lisboa")
        #expect(try card("Toscana IGT", country: "Italy").headline == "Regional wine from Tuscany")
        // Named as the guide writes it, not "from de Castilla y León".
        #expect(try card("Vino de la Tierra de Castilla y León", country: "Spain").headline
            == "Regional wine from Castilla y León")
    }

    @Test func CELLAR_R30_aRegionalPlaceTheGuideDoesNotKnow_losesItsCategoryWords() throws {
        #expect(try card("Vin de Pays des Collines IGP", country: "France").headline
            == "Regional wine from Collines")
    }

    @Test func CELLAR_R30_aRegionalWine_doesNotRepeatItsSealUnderTheTitle() throws {
        #expect(try card("Vinho Regional Lisboa", country: "Portugal").subline == nil)
        #expect(try card("Vinho Regional Lisboa", country: "Portugal", designation: "Reserva").subline == "Reserva")
    }

    @Test func CELLAR_R30_aRegionalWine_saysOnlyItsPlace_endingOnWhatTheSealIsFor() throws {
        let lines = try lines("Toscana IGT", country: "Italy")
        #expect(lines.count == 1)
        #expect(lines[0].hasPrefix("**Region:**") && lines[0].contains("Super Tuscans"))
        #expect(lines[0].hasSuffix("under fewer rules than the country's highest seal."))
    }

    @Test func CELLAR_R30_aRegionalPlaceTheGuideDoesNotKnow_saysWhatTheSealIsFor() throws {
        let lines = try lines("Vin de Pays des Collines IGP", country: "France")
        #expect(lines.count == 1)
        #expect(lines[0].hasPrefix("The regional seal is for"))
    }

    @Test func CELLAR_R30_portuguese_contractsThePreposition() {
        let guide = AppellationGuide.bundled(language: "pt-BR")
        #expect(guide.entry(for: "Toscana")?.from == "da Toscana")
        #expect(guide.entry(for: "Tejo")?.from == "do Tejo")
        #expect(guide.entry(for: "Lisboa")?.from == "de Lisboa")
    }

    @Test func CELLAR_R30_theAppellation_isNamedWithoutALegalLead() throws {
        let model = try #require(WineCertificateUIModel(wine: wine("Douro DOP", country: "Portugal")))
        #expect(model.sections.first?.value == "Douro DOP")
    }
}
