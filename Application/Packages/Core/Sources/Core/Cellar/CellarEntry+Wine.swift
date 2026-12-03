import Foundation

extension CellarEntry {
    /// The wine as the saved note shows it (CELLAR-R26): the entry's own copy first, `behind` it the catalog's (or
    /// the one just read) where the entry has nothing. How to serve it lives only there.
    public func wine(over behind: Wine?) -> Wine {
        Wine(id: id, name: name, producer: producer, vintage: vintage, type: type,
             origin: origin, region: region, country: country,
             grapes: grapes.isEmpty ? behind?.grapes ?? [] : grapes, alcohol: alcohol ?? behind?.alcohol,
             classification: classification, profile: wineProfile ?? behind?.profile ?? PalateMap([:]),
             note: wineNotes ?? behind?.note, serving: behind?.serving,
             appellationInsight: behind?.appellationInsight,
             hasNotableAppellation: behind?.hasNotableAppellation ?? false, howToServe: behind?.howToServe,
             pairings: pairings ?? behind?.pairings ?? [],
             // The certification as the note was saved (CELLAR-R30): only an entry saved before it was kept falls
             // back on the catalog's.
             designation: awards != nil ? designation : behind?.designation,
             awards: awards ?? behind?.awards ?? [], oakAging: oakAging ?? behind?.oakAging,
             oakWoods: oakWoods.isEmpty ? behind?.oakWoods ?? [] : oakWoods)
    }

    /// CELLAR-R13a: `wine` is this entry's wine. The same wineKey, or the same name and producer, ignoring case and
    /// accents, with the same vintage. A vintage on one side only does not make another wine: a label read without
    /// its year, or a note saved without one, is still the same bottle.
    public func isSameWine(as wine: Wine) -> Bool {
        if id == wine.id { return true }
        guard hasNameAndProducer(of: wine) else { return false }
        guard let vintage, let other = wine.vintage else { return true }
        return vintage == other
    }

    /// CELLAR-R13d: `wine` has this entry's name and producer in another vintage, both known. By CELLAR-R13a another
    /// wine, unless the label's year was read wrong: the new note asks.
    public func isAnotherVintage(of wine: Wine) -> Bool {
        guard let vintage, let other = wine.vintage, vintage != other else { return false }
        return hasNameAndProducer(of: wine)
    }

    /// The same name and producer, ignoring case and accents.
    private func hasNameAndProducer(of wine: Wine) -> Bool {
        let identity = WineKey.make(producer: producer, name: name, vintage: nil)
        return !identity.isEmpty && identity == WineKey.make(producer: wine.producer, name: wine.name, vintage: nil)
    }
}
