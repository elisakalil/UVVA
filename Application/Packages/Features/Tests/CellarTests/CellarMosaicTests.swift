import Testing
@testable import Cellar

struct CellarMosaicTests {
    private func item(_ id: String, _ percent: Int?) -> CellarItemUIModel {
        CellarItemUIModel(id: id, name: id, vintage: "", match: "", matchPercent: percent, place: "", tag: "",
                          accessibilityLabel: id)
    }

    private func shape(_ items: [CellarItemUIModel]) -> [String] {
        CellarMosaic.rows(CellarMosaic.arrange(items), isComplete: true).map { row in
            switch row {
            case let .full(item): item.id
            case let .last(item): "\(item.id)."
            case let .pair(first, second): "\(first.id)+\(second.id)"
            }
        }
    }

    // MARK: CELLAR-R06 · Grade por match

    @Test(arguments: [(0, 30), (29, 30), (30, 40), (44, 40), (45, 50), (59, 50), (60, 60), (69, 60), (70, 70), (77, 70),
                      (78, 100), (100, 100)])
    func CELLAR_R06_size_eachMatchHasItsWidth(percent: Int, share: Int) {
        #expect(CellarMosaic.Size(percent: percent).rawValue == share)
    }

    @Test func CELLAR_R06_size_noMatchTakesHalf() {
        #expect(CellarMosaic.Size(percent: nil) == .half)
    }

    @Test func CELLAR_R06_arrange_putsTheExactFitBeforeTheDate() {
        // 70 waits for the 30, 60 for the 40, though others are more recent.
        #expect(shape([item("a", 75), item("b", 65), item("c", 90), item("d", 35), item("e", 20)]) == ["a+e", "b+d", "c"])
    }

    @Test func CELLAR_R06_arrange_keepsTheDateBetweenEqualFits() {
        #expect(shape([item("a", nil), item("b", nil), item("c", nil), item("d", nil)]) == ["a+b", "c+d"])
        #expect(shape([item("a", 75), item("b", 20), item("c", 10)]) == ["a+b", "c."])
    }

    @Test func CELLAR_R06_arrange_leavesTheOddCardForTheLastRow() {
        #expect(shape([item("a", 57), item("b", 90), item("c", 85)]) == ["b", "c", "a."])
    }

    @Test func CELLAR_R06_rows_waitForAPartnerStillLoading() {
        let arranged = CellarMosaic.arrange([item("a", 75), item("b", 20), item("c", 50), item("d", 55)])
        let partial = CellarMosaic.rows(Array(arranged.prefix(3)), isComplete: false)
        #expect(partial.map(\.id) == ["a|b"])
    }

    @Test func CELLAR_R06_arrange_keepsEveryWineOnce() {
        let items = (0..<41).map { item("\($0)", ($0 * 37) % 100) }
        #expect(CellarMosaic.arrange(items).map(\.id).sorted() == items.map(\.id).sorted())
    }

    @Test func CELLAR_R06_widths_areExactWhenTheyFitAndFillTheRowOtherwise() {
        #expect(CellarMosaic.widths(.wide, .third, width: 368, spacing: 8) == (252, 108))
        #expect(CellarMosaic.widths(.wide, .wide, width: 368, spacing: 8) == (180, 180))
        #expect(CellarMosaic.width(.small, width: 368, spacing: 8) == 144)
    }
}
