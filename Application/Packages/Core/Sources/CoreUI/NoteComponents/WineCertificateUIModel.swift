import Core
import Foundation
import Match

/// The certificate card of a wine (CELLAR-R30), in WineDetail, the new note and a saved note. Closed, the UVVA seal,
/// "UVVA seal of quality" and two lines: "Among the top X% of the world's wines" when the wine is in the top 20 %, or
/// else a title on its appellation, and under it what it rests on. Open, one section per criterion: the appellation, the
/// legal term and the awards.
public struct WineCertificateUIModel: Equatable {
    public struct Section: Equatable, Identifiable {
        /// "Appellation", in small capitals.
        public var title: String
        /// "Vinho Regional Lisboa · Regional, free to experiment".
        public var value: String?
        /// What it means, one paragraph each.
        public var lines: [String]
        public var id: String { title }

        public init(title: String, value: String? = nil, lines: [String] = []) {
            self.title = title
            self.value = value
            self.lines = lines
        }
    }

    /// "Top 2% of the world's wines", or "Regional, free to experiment".
    public var headline: String
    /// "Regional, free to experiment · Lisboa · Grande Reserva".
    public var subline: String?
    public var sections: [Section]
    /// Over the headline, in small capitals, beside the seal every card shows: what the card is, UVVA's own rating.
    public var sealTitle = String(localized: "UVVA seal of quality", bundle: .module)
    public var moreText = String(localized: "More", bundle: .module)
    public var lessText = String(localized: "Less", bundle: .module)

    public init(headline: String, subline: String? = nil, sections: [Section] = []) {
        self.headline = headline
        self.subline = subline
        self.sections = sections
    }

    /// Nil for a wine with nothing that certifies it: the card is not shown.
    public init?(wine: Wine, prevalence: QualityPrevalence? = .current) {
        guard let certificate = Certification.make(for: wine, prevalence: prevalence) else { return nil }
        self.init(certificate, prevalence: prevalence)
    }

    /// A saved note's card: the "Top X%" it was saved with (`CellarEntry.certificateTop`), not one worked out again.
    /// It is worked out again from what the wine shows now when none was kept (0: saved while only the top 10 % had
    /// one, or outside the top) or when the kept one may rest on camera noise (an award that is no award).
    public init?(wine: Wine, keptTop: Int) {
        guard var certificate = Certification.make(for: wine) else { return nil }
        let restedOnNoise = wine.awards.contains { !AwardEvidence.isPlausible($0) }
        if keptTop > 0, certificate.topPercent != nil, !restedOnNoise {
            certificate.topPercent = keptTop
        }
        self.init(certificate)
    }

    /// A wine in the top 20 % shows "Among the top 2% of the world's wines" and what puts it there; open, each reason
    /// in a line and how rare it is. Any other wine gets a title on its appellation and, open, what its seal requires
    /// (CELLAR-R30). Every card shows the UVVA seal.
    init(_ certificate: WineCertificate, prevalence: QualityPrevalence? = .current, guide: AppellationGuide = .shared) {
        let isTop = certificate.topPercent != nil
        let count = certificate.awards.count
        let awards = count == 0 ? nil : count == 1
            ? String(localized: "1 award", bundle: .module)
            : String(localized: "\(count) awards", bundle: .module)
        if let top = certificate.topPercent {
            headline = String(localized: "Among the top \(top)% of the world's wines", bundle: .module)
            subline = Self.joined(certificate.basis) ?? Self.joined([certificate.printed, certificate.designation])
        } else if let tier = certificate.tier {
            headline = Self.headline(tier, place: certificate.appellation,
                                     from: guide.entry(for: certificate.appellation)?.from)
            // "Regional wine from Lisboa" already says what "Vinho Regional Lisboa" would.
            let seal = tier == .regional ? nil : certificate.printed ?? certificate.category
            subline = Self.joined([seal, certificate.designation, awards])
        } else if let designation = certificate.designation {
            headline = designation
            subline = awards
        } else {
            headline = certificate.awards.first?.text ?? ""
            subline = count > 1 ? awards : nil
        }

        var sections: [Section] = []
        if let name = certificate.printed ?? certificate.category {
            var lines = Self.explanation(of: certificate, guide: guide)
            if lines.isEmpty, let insight = certificate.insight { lines = [insight] }
            if isTop, certificate.tier == .top, let share = prevalence?.share(.top), share > 0 {
                lines.append(String(localized: "Only 1 in \(Int((1 / share).rounded())) wines.", bundle: .module))
            }
            sections.append(Section(title: String(localized: "Appellation", bundle: .module), value: name, lines: lines))
        }
        if let designation = certificate.designation {
            var lines = [certificate.designationNote].compactMap { $0 }
            if isTop, let strength = certificate.designationStrength, strength >= .aged,
               let share = prevalence?.share(strength) {
                let percent = max(1, Int((share * 100).rounded()))
                lines.append(String(localized: "Only \(percent)% of wines.", bundle: .module))
            }
            sections.append(Section(title: String(localized: "Legal term", bundle: .module), value: designation,
                                    lines: lines))
        }
        if !certificate.awards.isEmpty {
            sections.append(Section(title: String(localized: "Awards", bundle: .module),
                                    lines: certificate.awards.map(\.text)))
        }
        self.sections = sections
    }

    /// The title of a wine outside the top: "Authentic Bordeaux Supérieur", "Regional wine from Lisboa". A regional
    /// place is named as the guide writes it ("da Toscana"), or else as printed, without its "de" or "IGP".
    static func headline(_ tier: AppellationTier, place: String?, from: String? = nil) -> String {
        switch (tier, place) {
        case (.top, _): String(localized: "Among its country's finest", bundle: .module)
        case let (.protected, place?): String(localized: "Authentic \(place)", bundle: .module)
        case (.protected, nil): String(localized: "A wine with a seal of origin", bundle: .module)
        case (.regional, _):
            if let from {
                String(localized: "Regional wine \(from)", bundle: .module)
            } else if let place = place.flatMap(regionalPlace) {
                String(localized: "Regional wine from \(place)", bundle: .module)
            } else {
                String(localized: "Regional wine", bundle: .module)
            }
        }
    }

    /// "de Castilla y León" → "Castilla y León", "des Cévennes IGP" → "Cévennes": the place a regional name leaves
    /// once the words of its category are gone.
    private static func regionalPlace(_ name: String) -> String? {
        var place = name.replacingOccurrences(of: #"\s+(IGP|IGT|IG)$"#, with: "", options: .regularExpression)
        place = place.replacingOccurrences(of: #"^(de la |de |des |du |d['’])"#, with: "",
                                           options: [.regularExpression, .caseInsensitive])
        place = place.trimmingCharacters(in: .whitespaces)
        return place.isEmpty ? nil : place
    }

    /// What the appellation means, one bold-led line each (CELLAR-R30): the place and why it earned its seal, its
    /// grapes, and how the wine must be made, from the guide; the category's rules where the place has none of its own.
    static func explanation(of certificate: WineCertificate, guide: AppellationGuide) -> [String] {
        let entry = guide.entry(for: certificate.appellation)
        // A regional wine is about its place: its grapes and rules are free, which the closing sentence says.
        if certificate.tier == .regional {
            let seal = String(localized: "The regional seal is for those who want to blend the region's grapes freely with others, under fewer rules than the country's highest seal.", bundle: .module)
            guard let region = entry?.region else { return [seal] }
            return [String(localized: "**Region:** \(region)", bundle: .module) + " " + seal]
        }
        var lines: [String] = []
        if let region = entry?.region {
            lines.append(String(localized: "**Region:** \(region)", bundle: .module))
        }
        if let grapes = entry?.grapes {
            lines.append(String(localized: "**Grapes:** \(grapes)", bundle: .module))
        }
        if let method = entry?.method ?? method(of: certificate.category, country: certificate.country) {
            lines.append(String(localized: "**Method:** \(method)", bundle: .module))
        }
        return lines
    }

    /// What the category's seal asks of the wine, said for someone who knows nothing of wine. A DOC is not the same
    /// in Portugal and in Italy; a name with no category says what the country's origin label is.
    static func method(of category: String?, country: String?) -> String? {
        switch (category, country) {
        case ("DOC", "Portugal"), ("DOP", "Portugal"):
            String(localized: "Portugal's highest origin seal. Before the wine gets it, it is analysed in a laboratory and tasted by an official panel; if it fails, it cannot carry the region's name.", bundle: .module)
        case ("DOC", _), ("DOP", "Italy"):
            String(localized: "Italy has four levels and this is the second highest. The law sets which grapes go in and how much each vineyard may produce, and the wine is analysed and tasted before it gets the seal.", bundle: .module)
        case ("DOCG", _):
            String(localized: "Italy's highest level. The rules are stricter than a DOC's: less wine per vineyard and, often, a minimum time to age. Every batch is analysed and tasted, and each bottle carries a numbered government seal on its neck.", bundle: .module)
        case ("DOCa", _), ("DOQ", _):
            String(localized: "Spain's highest level, held only by Rioja and Priorat. It takes decades of steady quality to earn, and the control runs from the vineyard to the bottle.", bundle: .module)
        case ("DO", "Chile"), (nil, "Chile"):
            String(localized: "Chile's origin seal: at least 85% of the grapes come from the valley on the label. It says where the wine comes from, not how it is made: there are no rules on grapes or on how much each vineyard produces.", bundle: .module)
        case ("DO", "Brazil"):
            String(localized: "Brazil's highest origin seal. Only the region's chosen grapes, all grown and bottled there, with a limit on how much each vineyard produces; the wine is tasted before it gets the seal.", bundle: .module)
        case ("DO", _), ("DOP", "Spain"):
            String(localized: "A council of the region controls the grapes, how much each vineyard produces and how long the wine ages. Crianza, Reserva and Gran Reserva on the label say how many years it aged before it was sold. Above DO, only Rioja and Priorat.", bundle: .module)
        case ("AOC", _), ("AOP", _):
            String(localized: "France invented this system in 1935, and the rest of the world copied it. The law sets the grapes, how much each vineyard may produce and how ripe the grapes must be, and the wine is tasted before it may carry the name.", bundle: .module)
        case ("DAC", _):
            String(localized: "In Austria every quality wine is tasted by a government panel and given a control number. To carry a DAC name it must also taste typical of its region, and only the grapes the region chose may use it.", bundle: .module)
        case ("Qualitätswein", "Austria"):
            String(localized: "Austria's quality wine: the grapes come from one of its wine regions, and the wine is tasted by a government panel and given a control number.", bundle: .module)
        case ("Qualitätswein", _):
            String(localized: "Germany's quality wine seal: the grapes come from one of its 13 regions, and every batch is analysed and tasted officially and given a control number, printed on the label (A.P. Nr.).", bundle: .module)
        case ("Prädikatswein", _):
            String(localized: "The highest level of German law, graded by how ripe the grapes were on the day they were picked: from Kabinett, the lightest, to Trockenbeerenauslese, made from grapes almost dried on the vine. No sugar may be added: it all comes from the grape. Ripe does not mean sweet; that depends on how the wine is made.", bundle: .module)
        case ("Grand Cru", _):
            String(localized: "The highest rank. The seal goes to the plot of land, not to the winery: only a small share of the region's wine comes from these vineyards, and each may produce less than the others.", bundle: .module)
        case ("Premier Cru", _):
            String(localized: "The second rank, just below Grand Cru. The seal goes to the vineyard, and the label names the village and the vineyard.", bundle: .module)
        case ("Cru Classé", _), ("Grand Cru Classé", _), ("Premier Grand Cru Classé", _):
            String(localized: "The seal goes to the château, in an official ranking of the region's best estates. In the Médoc the 1855 ranking has barely changed since; in Saint-Émilion it is reviewed about every ten years.", bundle: .module)
        case ("Grosse Lage", _):
            String(localized: "The rules come from the growers themselves and go beyond the law: much less wine per vineyard and picking by hand. The dry wine of these vineyards is called Grosses Gewächs, or GG.", bundle: .module)
        case ("IGT", _):
            String(localized: "Italy's third level, with fewer rules: at least 85% of the grapes from the region, and the producer chooses the grapes and the blend. Italy created it in 1992 for the Super Tuscans, great wines that did not follow the old rules.", bundle: .module)
        case ("Vinho Regional", _), ("IGP", "Portugal"), ("IG", "Portugal"):
            String(localized: "Fewer rules than a DOC: at least 85% of the grapes from the region, grapes from other countries allowed, free blends and more wine per vineyard. It does not mean a worse wine: it means more freedom.", bundle: .module)
        case ("IGP", "France"), ("Vin de Pays", _):
            String(localized: "France's regional level, below AOC: at least 85% of the grapes from the area, a much wider choice of grapes and freer rules. Many producers pick it to make wines the AOC would not allow.", bundle: .module)
        case ("Vino de la Tierra", _):
            String(localized: "Spain's regional level, below DO: the grapes come from the area named, with freer rules on grapes and blends.", bundle: .module)
        case ("Landwein", _):
            String(localized: "The regional level of German and Austrian law, below quality wine: grapes from the area named, with fewer rules.", bundle: .module)
        case ("IGP", _), ("IG", _):
            String(localized: "A regional level, below the country's highest seal: at least 85% of the grapes come from the area named, with freer rules on grapes and blends.", bundle: .module)
        case ("AVA", _), (nil, "United States"):
            String(localized: "In the United States the seal only guarantees where the grapes come from: at least 85% from the area named. There are no rules on which grapes to use, how much to produce or an official tasting.", bundle: .module)
        case ("VQA", _), (nil, "Canada"):
            String(localized: "Canada's seal: only grapes from the province on the label, and the wine is analysed and tasted by a panel before it may carry the seal.", bundle: .module)
        case ("WO", _), (nil, "South Africa"):
            String(localized: "A government board confirms the origin, the vintage and the grape on the label and tastes the wine before giving it the seal, which is stuck on the bottle.", bundle: .module)
        case (nil, "Argentina"):
            String(localized: "Argentina's origin seal (Geographical Indication): the grapes come from the area on the label. It says where the wine comes from, not how it is made.", bundle: .module)
        case (nil, "Australia"), (nil, "New Zealand"):
            String(localized: "A Geographical Indication: at least 85% of the grapes come from the area on the label. It says where the wine comes from, not how it is made.", bundle: .module)
        default:
            nil
        }
    }

    private static func joined(_ parts: [String?]) -> String? {
        let parts = parts.compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
