import Core
import DesignSystem
import Foundation
import Testing
@testable import Home

// MARK: HOME-R06 · Por onde sua taça passou

@MainActor
struct GlassMapTests {
    private func tasted(_ id: String, region: String?, country: String?, verdict: Verdict?) -> CellarEntry {
        CellarEntry(id: id, name: id, producer: "Quinta", vintage: 2019, type: "Red", region: region, country: country,
                    status: verdict == nil ? .wantToTry : .tasted, verdict: verdict, createdAt: .now)
    }

    @Test func HOME_R06_pinsFinishedRegionsAndTastedWines() {
        let douro = Course(id: "region-pt-douro", kind: .region, order: 1, title: "Douro", about: "", countries: ["Portugal"], lessons: [])
        let grape = Course(id: "grape-tannat", kind: .grape, order: 1, title: "Tannat", about: "", lessons: [])
        let certificates = [douro, grape].map { Certificate(courseID: $0.id, date: .now) }
        let wines = [tasted("a", region: "Douro", country: "Portugal", verdict: .yes),
                          tasted("b", region: "Douro", country: "Portugal", verdict: .maybe),
                          tasted("c", region: "Somewhere new", country: "Italy", verdict: .no),
                          tasted("d", region: nil, country: nil, verdict: .yes)]
        let map = GlassMapBuilder().build(certificates: certificates, courses: [douro.id: douro, grape.id: grape], tasted: wines)
        let regions = map.pins(.region)
        #expect(regions.map(\.id) == ["region-pt-douro"])
        #expect(regions.first.map { abs($0.lon - -7.55) < 0.01 && abs($0.lat - 41.15) < 0.01 } == true)
        // Two Douro wines share a pin; an unknown region falls back to its country; no place, no pin.
        let bottles = map.pins(.bottle)
        #expect(bottles.map(\.count).sorted() == [1, 2])
        let italy = bottles.first { $0.count == 1 }
        #expect(italy.map { abs($0.lon - 12.22) < 0.01 && abs($0.lat - 43.47) < 0.01 } == true)
    }

    /// HOME-R06a: a place keeps its wines, by name, each with the Cellar entry its note opens on.
    @Test func HOME_R06a_placeListsItsWines() {
        let wines = [tasted("z-douro", region: "Douro", country: "Portugal", verdict: .yes),
                          tasted("a-douro", region: "Douro", country: "Portugal", verdict: .maybe)]
        let place = GlassMapBuilder().build(certificates: [], courses: [:], tasted: wines).pins(.bottle).first
        #expect(place?.wines.map(\.id) == ["a-douro", "z-douro"])
        #expect(place?.wines.first?.detail == "Quinta · 2019")
    }

    @Test func worldAtlas_findsRegionsIgnoringAccentsAndCase() {
        let atlas = WorldAtlas.shared
        #expect(atlas.coordinate(region: "dao", country: "PORTUGAL").map { $0.lat } == 40.5)
        #expect(atlas.coordinate(region: "Hawkes Bay", country: "New Zealand") != nil)
        #expect(atlas.coordinate(region: nil, country: "United States").map { $0.lon < -90 } == true)
        #expect(atlas.coordinate(region: "Marlborough", country: nil).map { $0.lon } == 173.9)
        #expect(atlas.coordinate(region: nil, country: "Atlantis") == nil)
        #expect(atlas.coordinate(region: "Douro", country: "Portugal")?.region == "Douro")
        #expect(atlas.coordinate(region: "Somewhere new", country: "Italy")?.region == nil)
        #expect(!atlas.land.isEmpty)
    }

    @Test func worldAtlas_leavesThePolesOut_andFramesEveryCoastlineWhole() {
        let atlas = WorldAtlas.shared
        let points = atlas.land.flatMap { ring in stride(from: 0, to: ring.count - 1, by: 2).map { (ring[$0], ring[$0 + 1]) } }
        #expect(points.allSatisfy { $0.0 >= atlas.box[0] && $0.0 <= atlas.box[2] && $0.1 >= atlas.box[1] && $0.1 <= atlas.box[3] })
        // Greenland and Antarctica are gone; Taymyr, the north of the Eurasian mainland, stays.
        #expect(atlas.box[3] < 80 && atlas.box[1] > -60)
    }

    @Test func HOME_R06_bottlePinAtTheMiddleOfItsCountry_isNamedByTheCountry() {
        let wines = [tasted("c", region: "Somewhere new", country: "Italy", verdict: .no)]
        #expect(GlassMapBuilder().build(certificates: [], courses: [:], tasted: wines).pins(.bottle).map(\.name) == ["Italy"])
    }

    /// HOME-R06: on the Home card a place paints only its own continent; Africa, Europe and Asia are one piece of land
    /// in the atlas, so the continents are cut apart through the sea.
    @Test func HOME_R06_eachPlace_paintsOnlyItsContinent() {
        func continent(_ lon: Double, _ lat: Double) -> [Double]? {
            let area = WorldContinents.area(lon: lon, lat: lat)
            return area.evenOdd ? nil : area.rings.first
        }
        #expect(continent(-7.55, 41.15) == WorldContinents.europe)        // Douro
        #expect(continent(-5.8, 35.2) == WorldContinents.africa)          // Tangier, across Gibraltar
        #expect(continent(14.4, 35.9) == WorldContinents.europe)          // Malta
        #expect(continent(10.2, 36.8) == WorldContinents.africa)          // Tunis
        #expect(continent(-68.8, -32.9) == WorldContinents.southAmerica)  // Mendoza
        #expect(continent(-116.6, 32.0) == WorldContinents.northAmerica)  // Valle de Guadalupe
        #expect(continent(138.6, -34.9) == WorldContinents.oceania)       // Barossa
        #expect(continent(138.6, 35.7) == nil)                            // Yamanashi, Asia
        #expect(continent(35.8, 33.8) == nil)                             // Bekaa, Asia
    }

    // MARK: HOME-R06a · Zooming the world map

    @Test func mapZoom_pinch_keepsThePointUnderTheFingers() {
        let size = CGSize(width: 350, height: 160)
        let anchor = CGPoint(x: 200, y: 60)
        let zoom = MapZoom().zoomed(to: 3, at: anchor, frame: size, content: size)
        #expect(zoom.scale == 3)
        #expect(zoom.apply(anchor) == anchor)
    }

    @Test func mapZoom_neverShowsPastTheEdges_norZoomsOutPastTheWholeMap() {
        let size = CGSize(width: 350, height: 160)
        let zoomed = MapZoom().zoomed(to: 4, at: CGPoint(x: 10, y: 10), frame: size, content: size)
        #expect(zoomed.moved(by: CGSize(width: 900, height: 900), frame: size, content: size).offset == .zero)
        let farRight = zoomed.moved(by: CGSize(width: -9000, height: -9000), frame: size, content: size)
        #expect(farRight.offset == CGSize(width: -350 * 3, height: -160 * 3))
        #expect(zoomed.zoomed(to: 0.2, at: .zero, frame: size, content: size) == MapZoom())
        #expect(MapZoom().zoomed(to: 100, at: .zero, frame: size, content: size).scale == MapZoom.maxScale)
    }

    /// HOME-R06a: the map opens as far out as it goes, the whole world in the frame, in its middle; there is nothing
    /// to move until it is zoomed in.
    @Test func mapZoom_home_isTheWholeWorld_inTheMiddle() {
        let frame = CGSize(width: 310, height: 194)
        let world = CGSize(width: 427, height: 194)
        let home = MapZoom.home(frame: frame, content: world)
        #expect(abs(home.scale - 310.0 / 427.0) < 0.000_001)
        #expect(home.scale == MapZoom.minScale(frame: frame, content: world))
        #expect(abs(home.offset.width) < 0.001)
        #expect(abs(home.offset.height - (194.0 - 194.0 * 310.0 / 427.0) / 2) < 0.001)
        #expect(home.moved(by: CGSize(width: -500, height: 40), frame: frame, content: world) == home)
        // Zoomed in, sideways it goes as far as the world's edge.
        let zoomed = home.zoomed(to: 1, at: CGPoint(x: 155, y: 97), frame: frame, content: world)
        let dragged = zoomed.moved(by: CGSize(width: -500, height: 0), frame: frame, content: world)
        #expect(abs(dragged.offset.width - (310 - 427)) < 0.001)
    }
}
