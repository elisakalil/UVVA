import Foundation

/// The grapes a label may name (CELLAR-R17): a word that is none of them ("var", "Reserva", a line of the label) is
/// no grape. The list is fixed here, never taken from the wines on the phone: a scanned wine that stored noise would
/// otherwise teach it its noise, as with the aromas (`AromaVocabulary`). Each grape as it is written; other spellings
/// lead to it ("Albarino" is Albariño, "Xarello" Xarel·lo). Names in another language are other names, kept as the
/// label prints them: Tinta Roriz stays Tinta Roriz, Shiraz stays Shiraz. Words that are also common words or places
/// (País, Síria, Amaral, Camarate, Emir…) are left out: the parser would find them in any text.
public enum GrapeVocabulary {
    /// Every grape and spelling, folded ("touriga nacional"), as it is written ("Touriga Nacional").
    public static let known: [String: String] = {
        var known: [String: String] = [:]
        for name in names { known[key(name)] = name }
        for (spelling, name) in spellings { known[key(spelling)] = name }
        return known
    }()

    static func key(_ text: String) -> String { WineText.tokens(text).joined(separator: " ") }

    static let names = [
        // Portugal
        "Alvarinho", "Arinto", "Antão Vaz", "Avesso", "Azal", "Loureiro", "Trajadura", "Fernão Pires", "Encruzado",
        "Malvasia Fina", "Bical", "Cerceal", "Sercial", "Verdelho", "Gouveio", "Viosinho", "Rabigato",
        "Códega do Larinho", "Roupeiro", "Rabo de Ovelha", "Diagalves", "Manteúdo", "Perrum", "Esgana Cão",
        "Moscatel Galego", "Moscatel de Setúbal", "Moscatel Roxo", "Boal", "Terrantez", "Tinta Negra",
        "Touriga Nacional", "Touriga Franca", "Tinta Roriz", "Aragonez", "Tinta Barroca", "Tinto Cão",
        "Tinta Amarela", "Trincadeira", "Castelão", "Baga", "Jaen", "Alfrocheiro", "Alicante Bouschet", "Tinta Miúda",
        "Vinhão", "Espadeiro", "Padeiro", "Borraçal", "Rufete", "Bastardo", "Sousão", "Moreto", "Tinta Caiada",
        "Tinta Francisca", "Tinta Grossa", "Grand Noir", "Marufo", "Ramisco", "Tinta Pinheira", "Cornifesto",
        "Mourisco", "Donzelinho", "Malvasia Preta", "Touriga Fêmea", "Alvarelhão", "Moscatel",
        // Spain
        "Tempranillo", "Tinta del País", "Tinto Fino", "Tinta de Toro", "Cencibel", "Garnacha", "Garnacha Blanca",
        "Garnacha Tintorera", "Garnacha Peluda", "Monastrell", "Mencía", "Graciano", "Mazuelo", "Cariñena", "Bobal",
        "Godello", "Albariño", "Verdejo", "Viura", "Macabeo", "Xarel·lo", "Parellada", "Palomino", "Pedro Ximénez",
        "Airén", "Hondarrabi Zuri", "Treixadura", "Loureira", "Caíño", "Sousón", "Prieto Picudo", "Listán Negro",
        "Listán Blanco", "Malvasía", "Moscatel de Alejandría", "Merseguera", "Malvar", "Juan García", "Brancellao",
        "Trepat", "Sumoll", "Hondarrabi Beltza", "Tinta de Madrid",
        // France
        "Cabernet Sauvignon", "Cabernet Franc", "Merlot", "Malbec", "Côt", "Petit Verdot", "Carménère", "Syrah",
        "Shiraz", "Grenache", "Grenache Blanc", "Grenache Gris", "Mourvèdre", "Carignan", "Cinsault", "Pinot Noir",
        "Pinot Meunier", "Meunier", "Gamay", "Chardonnay", "Sauvignon Blanc", "Sauvignon Gris", "Sémillon",
        "Muscadelle", "Chenin Blanc", "Viognier", "Marsanne", "Roussanne", "Riesling", "Gewürztraminer", "Pinot Gris",
        "Pinot Blanc", "Auxerrois", "Sylvaner", "Muscat", "Muscat Blanc à Petits Grains", "Muscat d'Alexandrie",
        "Melon de Bourgogne", "Aligoté", "Tannat", "Négrette", "Fer Servadou", "Mauzac", "Colombard", "Ugni Blanc",
        "Folle Blanche", "Gros Manseng", "Petit Manseng", "Jacquère", "Mondeuse", "Savagnin", "Poulsard",
        "Trousseau", "Clairette", "Bourboulenc", "Picpoul", "Rolle", "Tibouren", "Counoise", "Terret Noir",
        "Abouriou", "Prunelard", "Courbu", "Altesse", "Romorantin", "Pineau d'Aunis", "Marselan", "Caladoc",
        "Arinarnoa", "Pinot Noir Précoce",
        // Italy
        "Sangiovese", "Nebbiolo", "Barbera", "Dolcetto", "Montepulciano", "Aglianico", "Primitivo", "Negroamaro",
        "Nero d'Avola", "Nerello Mascalese", "Nerello Cappuccio", "Frappato", "Corvina", "Corvinone", "Rondinella",
        "Molinara", "Lagrein", "Teroldego", "Schiava", "Refosco", "Lambrusco", "Lambrusco di Sorbara",
        "Lambrusco Grasparossa", "Sagrantino", "Canaiolo", "Colorino", "Ciliegiolo", "Cannonau", "Carignano",
        "Gaglioppo", "Susumaniello", "Uva di Troia", "Nero di Troia", "Piedirosso", "Freisa", "Grignolino",
        "Pelaverga", "Ruchè", "Croatina", "Vespolina", "Bonarda", "Schioppettino", "Pignolo", "Marzemino", "Raboso",
        "Cesanese", "Ancellotta", "Pinot Nero", "Trebbiano", "Garganega", "Glera", "Verdicchio", "Fiano", "Greco",
        "Falanghina", "Vermentino", "Arneis", "Cortese", "Moscato", "Moscato Giallo", "Moscato Bianco", "Malvasia",
        "Pecorino", "Passerina", "Grillo", "Catarratto", "Inzolia", "Carricante", "Friulano", "Tocai Friulano",
        "Ribolla Gialla", "Vernaccia", "Timorasso", "Erbaluce", "Coda di Volpe", "Grechetto", "Bombino Bianco",
        "Nosiola", "Picolit", "Verduzzo", "Favorita", "Albana", "Pigato", "Nuragus", "Vitovska", "Pinot Grigio",
        "Pinot Bianco", "Kerner",
        // Germany, Austria, Switzerland, Hungary
        "Silvaner", "Grüner Veltliner", "Blaufränkisch", "Zweigelt", "St. Laurent", "Spätburgunder",
        "Grauburgunder", "Weissburgunder", "Müller-Thurgau", "Scheurebe", "Dornfelder", "Lemberger", "Trollinger",
        "Welschriesling", "Rotgipfler", "Zierfandler", "Neuburger", "Gelber Muskateller", "Muskateller", "Bacchus",
        "Huxelrebe", "Elbling", "Furmint", "Hárslevelű", "Kékfrankos", "Kadarka", "Portugieser", "Chasselas",
        "Petite Arvine", "Amigne", "Humagne Rouge", "Cornalin", "Gamaret", "Garanoir", "Completer", "Muscat Ottonel",
        // Greece, the Balkans, the Caucasus, Turkey, Lebanon
        "Assyrtiko", "Xinomavro", "Agiorgitiko", "Moschofilero", "Malagousia", "Savatiano", "Mavrodaphne", "Vidiano",
        "Robola", "Saperavi", "Rkatsiteli", "Mtsvane", "Plavac Mali", "Graševina", "Pošip", "Malvazija", "Teran",
        "Vranac", "Prokupac", "Fetească Neagră", "Fetească Albă", "Fetească Regală", "Tămâioasă Românească", "Mavrud",
        "Dimyat", "Öküzgözü", "Boğazkere", "Kalecik Karası", "Narince", "Obeidi",
        // The New World
        "Pinotage", "Torrontés", "Criolla Grande", "Petite Sirah", "Durif", "Zinfandel", "Ruby Cabernet",
        "Chambourcin", "Seyval Blanc", "Vidal Blanc", "Marquette", "Muscat of Alexandria", "Moscato Rosa",
    ]

    /// Other ways a label or the camera writes a grape. Accents need none: "Castelao" is already Castelão.
    static let spellings: [String: String] = [
        "Xarello": "Xarel·lo", "Gewuerztraminer": "Gewürztraminer", "Gruener Veltliner": "Grüner Veltliner",
        "Mueller Thurgau": "Müller-Thurgau", "Spaetburgunder": "Spätburgunder", "Weißburgunder": "Weissburgunder",
        "Grauer Burgunder": "Grauburgunder", "Blaufraenkisch": "Blaufränkisch", "Sankt Laurent": "St. Laurent",
        "Saint Laurent": "St. Laurent", "Cinsaut": "Cinsault", "Tinta Roris": "Tinta Roriz",
        "Agiorgitico": "Agiorgitiko", "Assyrtico": "Assyrtiko",
    ]
}
