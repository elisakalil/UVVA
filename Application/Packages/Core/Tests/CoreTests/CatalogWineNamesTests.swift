import Testing
@testable import Core

/// CELLAR-R16e: the very name of a catalog wine proves a front that shows little else.
struct CatalogWineNamesTests {
    private func wine(_ name: String) -> Wine {
        Wine(id: name, name: name, producer: "Producer", origin: "Alentejo, Portugal", profile: PalateMap([:]))
    }

    private var names: CatalogWineNames {
        CatalogWineNames(wines: [wine("Pouca Roupa Tinto"), wine("Reserva"), wine("Mouchão"), wine("Lua 2020")])
    }

    @Test func CELLAR_R16e_aFrontWithOnlyItsName_isALabelOfACatalogWine() {
        #expect(names.isNamed(in: [LabelLine("POUCA"), LabelLine("ROUPA")]))
        #expect(names.isNamed(in: [LabelLine("MOUCHÃO")]))
    }

    @Test func CELLAR_R16e_wordsEveryWineShares_orAShortWord_proveNothing() {
        #expect(!names.isNamed(in: [LabelLine("Reserva 2019")]))
        #expect(!names.isNamed(in: [LabelLine("Lua cheia")]))
        #expect(!names.isNamed(in: [LabelLine("Roupa nova"), LabelLine("pouca coisa")]))
    }

    @Test func CELLAR_R16e_theCoreName_dropsColorAndYear() {
        #expect(CatalogWineNames.core("Pouca Roupa Tinto") == "pouca roupa")
        #expect(CatalogWineNames.core("Reserva Tinto 2018") == nil)
        #expect(CatalogWineNames.core("Lua") == nil)
    }
}
