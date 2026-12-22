import Foundation

/// The words a label uses, in the languages UVVA reads (pt, en, fr, it, es, de), already folded by `WineText`.
enum LabelKeywords {
    /// Checked in this order: a fortified or sparkling word wins over a colour (a "Porto Tinto" is Fortified,
    /// a "Rosé Brut" is Sparkling). Only words that always mean a fortified wine are here; `fortifiedPlaces` has the
    /// others.
    static let types: [(type: String, words: [String])] = [
        ("Fortified", ["sherry", "jerez", "xeres", "marsala", "vin doux naturel", "moscatel de setubal",
                       "vinho generoso", "tawny", "ruby port", "oloroso", "amontillado", "manzanilla", "vinho do porto",
                       "port wine", "porto tinto", "porto branco", "porto rose", "white port", "pink port",
                       "vintage port", "porto vintage", "late bottled vintage", "lbv", "vinho da madeira",
                       "vinho madeira", "madeira wine"]),
        ("Sparkling", ["espumante", "sparkling", "champagne", "cava", "prosecco", "cremant", "sekt", "spumante",
                       "franciacorta", "methode traditionnelle", "metodo classico", "metodo tradicional", "brut",
                       "extra brut", "brut nature", "pet nat", "frizzante", "mousseux"]),
        ("Rosé", ["rose", "rosado", "rosato", "rosewein"]),
        ("White", ["branco", "white", "blanc", "bianco", "blanco", "weiss", "weisswein", "weissburgunder"]),
        ("Red", ["tinto", "red", "rouge", "rosso", "rotwein", "vino tinto", "vinho tinto"])
    ]

    /// Names of a fortified wine that are also a city, an island or a word: every Douro bottle carries the seal of
    /// the "Instituto dos Vinhos do Douro e do Porto", a back label says "estágio em madeira", a producer's address
    /// is in Porto. They make the wine Fortified only when the label names no colour, the uses below left out.
    static let fortifiedPlaces: [String] = ["porto", "oporto", "port", "madeira"]

    /// Where those names say nothing of the wine, folded: the Douro seal, the wood it aged in, an address.
    static let notFortified: [String] = [
        "douro e do porto", "douro e porto", "porto portugal", "oporto portugal",
        "em madeira", "sem madeira", "de madeira", "na madeira", "com madeira", "madeira de carvalho"
    ]

    /// Words that start or mark the producer's line.
    /// The adjective a regional wine's name makes of its region, folded, with the region as the catalog names it:
    /// "Vinho Regional Alentejano" is from the Alentejo.
    static let regionAliases: [String: String] = [
        "alentejano": "Alentejo", "alentejana": "Alentejo", "duriense": "Douro", "transmontano": "Trás-os-Montes",
        "minho": "Vinho Verde", "beira atlantico": "Beira", "terras da beira": "Beira", "terras do dao": "Dão",
        "peninsula de setubal": "Península de Setúbal", "madeirense": "Madeira", "terras madeirenses": "Madeira"
    ]

    /// Places whose name is also an everyday word ("na boca" is in the mouth, not the Boca DOC): read as a place only
    /// on a line that names an appellation category.
    static let placesThatAreWords: Set<String> = [
        "boca", "sol", "mar", "terra", "vale", "valle", "monte", "rio", "campo", "costa", "casa", "alto", "centro",
        "sur", "sud", "nord", "norte", "este", "oeste", "mesa", "sierra", "colina", "lago", "fiano", "gran", "corte"
    ]

    /// The words a sentence starts with: a line that starts so is a tasting note or a story, not where the wine is
    /// from.
    static let sentenceStarts: Set<String> = [
        "na", "no", "nas", "nos", "em", "com", "e", "o", "a", "os", "as", "um", "uma", "in", "on", "the", "with", "a",
        "en", "dans", "le", "la", "les", "il", "lo", "el", "con", "nel", "nella", "im", "mit", "der", "die", "das"
    ]

    static let producerMarks: Set<String> = [
        "quinta", "chateau", "domaine", "bodega", "bodegas", "herdade", "tenuta", "weingut", "casa", "cantina",
        "cantine", "maison", "estate", "winery", "vineyards", "vineyard", "adega", "caves", "clos", "fattoria",
        "castello", "schloss", "azienda", "monte", "famille", "family", "cellars", "wines", "vinhos", "vinos"
    ]

    /// "Bottled by …" and its translations, folded: the producer follows.
    static let bottledBy: [String] = [
        "bottled by", "produced by", "produced and bottled by", "grown and bottled by", "made by",
        "engarrafado por", "produzido por", "produzido e engarrafado por", "engarrafado na origem por",
        "elaborado por", "embotellado por", "elaborado y embotellado por",
        "mis en bouteille par", "mis en bouteille au chateau par", "mis en bouteille a la propriete par",
        "imbottigliato da", "prodotto e imbottigliato da", "abgefullt von", "erzeugerabfullung"
    ]

    /// Words before a year that make it a founding date, not the vintage.
    static let foundedWords: Set<String> = [
        "since", "desde", "depuis", "dal", "seit", "est", "estd", "established", "founded", "fondee", "fonde",
        "fundada", "fundado", "fondata", "fondato", "gegrundet", "anno"
    ]

    /// Words that say nothing about which wine it is: a line made only of these is not the name.
    static let generic: Set<String> = [
        "vinho", "vino", "vin", "wine", "wein", "regional", "doc", "docg", "doca", "aoc", "aop", "igp", "igt",
        "dop", "ava", "qba", "pradikatswein", "denominacao", "denominazione", "denominacion", "origem", "origine",
        "origen", "origin", "controlada", "controllata", "controlee", "appellation", "protegida",
        "garantita", "product", "produce", "of", "produto", "produit", "prodotto", "producto", "contains",
        "sulfites", "sulphites", "contem", "sulfitos", "contient", "contiene", "solfiti", "ml", "cl", "l", "e", "de",
        "da", "do", "di", "del", "du", "des", "la", "le", "the", "and", "et", "y", "und", "vol", "alc", "estate",
        "bottled", "reserva", "reserve", "riserva", "gran", "grande", "classico", "superiore", "vintage", "year",
        "ano", "annee", "annata", "cosecha", "colheita", "harvest", "dry", "seco", "sec", "secco", "trocken"
    ]

    /// The country as a label from that country writes it, folded, with the name the catalog uses.
    static let countryNames: [String: String] = [
        "italia": "Italy", "espana": "Spain", "deutschland": "Germany", "osterreich": "Austria", "suisse": "Switzerland",
        "schweiz": "Switzerland", "sudafrica": "South Africa", "afrique du sud": "South Africa", "grece": "Greece",
        "hellas": "Greece", "magyarorszag": "Hungary", "brasil": "Brazil", "mexico": "Mexico", "uruguay": "Uruguay",
        "estados unidos": "United States", "usa": "United States", "united states of america": "United States"
    ]
}
