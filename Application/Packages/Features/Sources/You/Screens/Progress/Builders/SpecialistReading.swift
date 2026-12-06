import Core
import Foundation

/// YOU-R06: one sentence on what the learner knows, from the grape and region courses done. It looks for what the
/// courses have in common in the glass and names the ones that share it:
/// - the wines of one grape: "Tempranillo wines: Ribera del Duero and Rioja";
/// - a classic and its grapes: "Champagne: Chardonnay, Pinot Noir and Pinot Meunier";
/// - one kind of wine from one place: "reds from the Iberian Peninsula: Douro, Ribera del Duero and Rioja";
/// - one kind of wine: "red-wine grapes: Malbec, Syrah and Tannat".
/// The group that covers the most courses wins; a narrower group wins over a broader one that covers a little more.
struct SpecialistReading {
    private static let shownNames = 3

    func text(completed: [Course], catalog: [Course]) -> String {
        let studied = completed.filter { $0.kind == .grape || $0.kind == .region }.sorted(by: Self.order)
        guard !studied.isEmpty else {
            if completed.contains(where: { $0.kind == .path }) {
                return String(localized: "Finish a grape or region course to see your expertise here.", bundle: .module)
            }
            return String(localized: "Finish your first course to see your expertise here.", bundle: .module)
        }
        let groups = Self.groups(for: studied, catalog: catalog)

        if let best = Self.best(groups.filter { $0.members.count >= 2 }) {
            return String(localized: "You’re a specialist in \(best.label): \(Self.names(best)).", bundle: .module)
        }
        if studied.count == 1 {
            if let best = Self.best(groups.filter(\.describesOne)) {
                return String(localized: "You’ve started with \(best.label): \(studied[0].title).", bundle: .module)
            }
            return String(localized: "Your starting point is \(studied[0].title).", bundle: .module)
        }
        let names = ListFormatter.localizedString(byJoining: studied.prefix(Self.shownNames).map(\.title))
        return String(localized: "You’re exploring wines from all over: \(names).", bundle: .module)
    }

    // MARK: Groups

    private struct Group {
        let label: String
        /// The courses in the group, with how strongly each belongs to it.
        let members: [(course: Course, weight: Double)]
        /// How telling the group is: a grape's wines or one country say more than "Europe" or "red wines".
        let weight: Double
        /// Courses the label already names, left out of the list after it ("Tempranillo wines: Rioja").
        var named: Set<String> = []
        /// Whether the label also reads well for a single course ("reds from Argentina", not "Champagne").
        var describesOne = false

        var score: Double { members.reduce(0) { $0 + $1.weight } * weight }
    }

    /// The highest score; on a tie, the group listed first, so the narrower one.
    private static func best(_ groups: [Group]) -> Group? {
        groups.reduce(nil) { best, group in
            guard let best else { return group }
            return group.score > best.score + 0.0001 ? group : best
        }
    }

    private static func names(_ group: Group) -> String {
        let courses = group.members.map(\.course)
        let unnamed = courses.filter { !group.named.contains($0.id) }
        let shown = (unnamed.isEmpty ? courses : unnamed).sorted(by: order).prefix(shownNames)
        return ListFormatter.localizedString(byJoining: shown.map(\.title))
    }

    private static func groups(for studied: [Course], catalog: [Course]) -> [Group] {
        classics(studied) + grapeWines(studied, catalog: catalog) + stylesByPlace(studied) + styles(studied)
    }

    /// Famous wines and the grapes behind them, matched by course ID.
    private static func classics(_ studied: [Course]) -> [Group] {
        let classics: [(label: String, ids: Set<String>, named: Set<String>)] = [
            (String(localized: "French classics", bundle: .module),
             ["region-fr-bordeaux", "region-fr-burgundy", "region-fr-champagne"], []),
            (String(localized: "Bordeaux reds", bundle: .module),
             ["region-fr-bordeaux", "grape-cabernet-sauvignon", "grape-merlot", "grape-cabernet-franc", "grape-petit-verdot",
              "grape-malbec", "grape-carmenere"], ["region-fr-bordeaux"]),
            (String(localized: "Burgundy wines", bundle: .module),
             ["region-fr-burgundy", "region-fr-beaujolais", "grape-pinot-noir", "grape-chardonnay", "grape-gamay"],
             ["region-fr-burgundy"]),
            (String(localized: "Champagne", bundle: .module),
             ["region-fr-champagne", "grape-chardonnay", "grape-pinot-noir", "grape-pinot-meunier"], ["region-fr-champagne"]),
            (String(localized: "Rhône wines", bundle: .module),
             ["region-fr-northern-rhone", "region-fr-southern-rhone", "grape-syrah", "grape-grenache", "grape-mourvedre",
              "grape-cinsault", "grape-carignan", "grape-viognier", "grape-marsanne"], [])
        ]
        return classics.map { classic in
            Group(label: classic.label, members: studied.filter { classic.ids.contains($0.id) }.map { ($0, 1) },
                  weight: 1, named: classic.named)
        }
    }

    /// The wines of one grape: the grape, if studied, and the regions it leads. A region's first grape counts in full,
    /// its second a little less, so Rioja reads as Tempranillo before Garnacha.
    private static func grapeWines(_ studied: [Course], catalog: [Course]) -> [Group] {
        let grapes = studied.filter { $0.kind == .grape }
        let regions = studied.filter { $0.kind == .region }
        let known = grapes + catalog.filter { $0.kind == .grape }
        let leads = regions.map { region in (region, region.grapes.prefix(2).map { grapeName($0, known: known) }) }
        var candidates: [String] = []
        for name in leads.flatMap(\.1) + grapes.map(\.title) where !candidates.contains(name) {
            candidates.append(name)
        }
        return candidates.compactMap { name in
            let led = leads.compactMap { region, names in
                names.firstIndex(of: name).map { (course: region, weight: $0 == 0 ? 1.0 : 0.75) }
            }
            guard !led.isEmpty else { return nil }
            let grape = grapes.filter { $0.title == name }
            return Group(label: String(localized: "\(name) wines", bundle: .module), members: grape.map { ($0, 1) } + led,
                         weight: 1, named: Set(grape.map(\.id)))
        }
    }

    /// The catalog's name for a grape a region lists, so "Tinta Roriz" and "Tinto Fino (Tempranillo)" are Tempranillo.
    private static func grapeName(_ listed: String, known: [Course]) -> String {
        let parts = listed.split(whereSeparator: { "()".contains($0) })
            .map { fold($0.trimmingCharacters(in: .whitespaces)) }.filter { !$0.isEmpty }
        let grape = known.first { grape in ([grape.title] + grape.aliases).contains { parts.contains(fold($0)) } }
        return grape?.title ?? listed
    }

    /// One kind of wine from one place, then the place alone, from a country out to Europe or the New World.
    private static func stylesByPlace(_ studied: [Course]) -> [Group] {
        areas.flatMap { area in
            let inArea = studied.filter { home($0).map(area.countries.contains) ?? false }
            let byStyle = Style.allCases.map { style in
                Group(label: style.short + " " + area.from, members: inArea.filter { styles(of: $0).contains(style) }.map { ($0, 1) },
                      weight: area.weight, describesOne: true)
            }
            let all = Group(label: String(localized: "wines \(area.from)", bundle: .module), members: inArea.map { ($0, 1) },
                            weight: area.weight * 0.9, describesOne: true)
            return byStyle + [all]
        }
    }

    /// One kind of wine, anywhere: "red-wine grapes" when they are all grapes, "red wines" otherwise.
    private static func styles(_ studied: [Course]) -> [Group] {
        Style.allCases.map { style in
            let members = studied.filter { styles(of: $0).contains(style) }
            let label = members.allSatisfy { $0.kind == .grape } ? style.grapes : style.wines
            return Group(label: label, members: members.map { ($0, 1) }, weight: 0.6, describesOne: true)
        }
    }

    // MARK: Places

    private struct Area {
        let countries: Set<String>
        /// "from France", to follow a kind of wine: "reds from France".
        let from: String
        let weight: Double
    }

    /// Where a course is from: a region's country, a grape's main country (the first the catalog lists).
    private static func home(_ course: Course) -> String? { course.countries.first }

    private static let europe: Set = ["France", "Italy", "Spain", "Portugal", "Germany", "Austria", "Hungary", "Greece", "Georgia"]
    private static let southAmerica: Set = ["Argentina", "Chile", "Uruguay"]

    /// Each country first, then the parts of the world that make wines alike.
    private static var areas: [Area] {
        let countries: [(String, String)] = [
            ("France", String(localized: "from France", bundle: .module)),
            ("Italy", String(localized: "from Italy", bundle: .module)),
            ("Spain", String(localized: "from Spain", bundle: .module)),
            ("Portugal", String(localized: "from Portugal", bundle: .module)),
            ("Germany", String(localized: "from Germany", bundle: .module)),
            ("Austria", String(localized: "from Austria", bundle: .module)),
            ("Hungary", String(localized: "from Hungary", bundle: .module)),
            ("Greece", String(localized: "from Greece", bundle: .module)),
            ("Georgia", String(localized: "from Georgia", bundle: .module)),
            ("United States", String(localized: "from the United States", bundle: .module)),
            ("Argentina", String(localized: "from Argentina", bundle: .module)),
            ("Chile", String(localized: "from Chile", bundle: .module)),
            ("Uruguay", String(localized: "from Uruguay", bundle: .module)),
            ("Australia", String(localized: "from Australia", bundle: .module)),
            ("New Zealand", String(localized: "from New Zealand", bundle: .module)),
            ("South Africa", String(localized: "from South Africa", bundle: .module))
        ]
        return countries.map { Area(countries: [$0.0], from: $0.1, weight: 1) } + [
            Area(countries: ["Spain", "Portugal"], from: String(localized: "from the Iberian Peninsula", bundle: .module), weight: 0.85),
            Area(countries: southAmerica, from: String(localized: "from South America", bundle: .module), weight: 0.85),
            Area(countries: ["Germany", "Austria", "Hungary"], from: String(localized: "from Central Europe", bundle: .module), weight: 0.85),
            Area(countries: southAmerica.union(["United States", "Australia", "New Zealand", "South Africa"]),
                 from: String(localized: "from the New World", bundle: .module), weight: 0.65),
            Area(countries: europe, from: String(localized: "from Europe", bundle: .module), weight: 0.6)
        ]
    }

    // MARK: Kinds of wine

    private enum Style: CaseIterable {
        case red, white, sparkling, fortified, sweet

        /// Before a place: "reds from France".
        var short: String {
            switch self {
            case .red: String(localized: "reds", bundle: .module)
            case .white: String(localized: "whites", bundle: .module)
            case .sparkling: String(localized: "sparkling wines", bundle: .module)
            case .fortified: String(localized: "fortified wines", bundle: .module)
            case .sweet: String(localized: "sweet wines", bundle: .module)
            }
        }

        /// On its own: "red wines".
        var wines: String {
            switch self {
            case .red: String(localized: "red wines", bundle: .module)
            case .white: String(localized: "white wines", bundle: .module)
            case .sparkling: String(localized: "sparkling wines", bundle: .module)
            case .fortified: String(localized: "fortified wines", bundle: .module)
            case .sweet: String(localized: "sweet wines", bundle: .module)
            }
        }

        /// Grapes alone: "red-wine grapes".
        var grapes: String {
            switch self {
            case .red: String(localized: "red-wine grapes", bundle: .module)
            case .white: String(localized: "white-wine grapes", bundle: .module)
            case .sparkling: String(localized: "sparkling-wine grapes", bundle: .module)
            case .fortified: String(localized: "fortified-wine grapes", bundle: .module)
            case .sweet: String(localized: "sweet-wine grapes", bundle: .module)
            }
        }
    }

    /// What a course makes: a region what it is known for, a grape its color and the wines it is famous in.
    private static func styles(of course: Course) -> Set<Style> {
        switch course.kind {
        case .region:
            return Set(regionStyles[course.id] ?? [])
        case .grape:
            var styles = Set(grapeStyles[course.id] ?? [])
            switch course.color {
            case "red": styles.insert(.red)
            case "white": styles.insert(.white)
            default: break
            }
            return styles
        case .path:
            return []
        }
    }

    /// Grapes behind a wine their color does not say: Port, Sherry, Champagne, Prosecco, Tokaji, Sauternes.
    private static let grapeStyles: [String: [Style]] = [
        "grape-touriga-nacional": [.fortified], "grape-palomino": [.fortified],
        "grape-pinot-meunier": [.sparkling], "grape-glera": [.sparkling],
        "grape-furmint": [.sweet], "grape-muscat": [.sweet], "grape-semillon": [.sweet]
    ]

    /// What each region of the catalog is known for. A region missing here is placed by its country alone.
    private static let regionStyles: [String: [Style]] = [
        "region-fr-bordeaux": [.red, .white], "region-fr-burgundy": [.red, .white], "region-fr-champagne": [.sparkling],
        "region-fr-loire-valley": [.white, .red], "region-fr-southern-rhone": [.red], "region-fr-alsace": [.white],
        "region-fr-northern-rhone": [.red, .white], "region-fr-beaujolais": [.red],
        "region-it-piedmont": [.red], "region-it-tuscany": [.red], "region-it-veneto": [.red, .white, .sparkling],
        "region-it-sicily": [.red, .white], "region-it-trentino-alto-adige": [.white, .red],
        "region-it-friuli-venezia-giulia": [.white], "region-it-campania": [.red, .white],
        "region-es-rioja": [.red], "region-es-jerez": [.fortified], "region-es-ribera-del-duero": [.red],
        "region-es-priorat": [.red], "region-es-rias-baixas": [.white],
        "region-pt-douro": [.red, .fortified], "region-pt-madeira": [.fortified], "region-pt-vinho-verde": [.white],
        "region-pt-alentejo": [.red, .white], "region-pt-dao": [.red, .white],
        "region-de-mosel": [.white], "region-de-rheingau": [.white], "region-de-pfalz": [.white, .red],
        "region-at-burgenland": [.red, .sweet], "region-at-wachau": [.white], "region-hu-tokaj": [.sweet, .white],
        "region-gr-santorini": [.white], "region-ge-kakheti": [.white, .red],
        "region-us-napa-valley": [.red, .white], "region-us-sonoma-county": [.red, .white],
        "region-us-willamette-valley": [.red, .white], "region-us-washington-state": [.red, .white],
        "region-ar-mendoza": [.red], "region-ar-salta": [.white, .red], "region-ar-patagonia": [.red],
        "region-cl-maipo-valley": [.red], "region-cl-casablanca-valley": [.white],
        "region-au-barossa-valley": [.red], "region-au-margaret-river": [.red, .white], "region-au-hunter-valley": [.white, .red],
        "region-nz-marlborough": [.white], "region-nz-hawkes-bay": [.red, .white], "region-nz-central-otago": [.red],
        "region-za-stellenbosch": [.red, .white], "region-za-swartland": [.red, .white]
    ]

    // MARK: Helpers

    /// Regions before grapes, then by title, so the same courses always read the same.
    private static func order(_ lhs: Course, _ rhs: Course) -> Bool {
        if lhs.kind != rhs.kind { return lhs.kind == .region }
        let order = lhs.title.localizedStandardCompare(rhs.title)
        return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
    }

    private static func fold(_ name: some StringProtocol) -> String {
        name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}
