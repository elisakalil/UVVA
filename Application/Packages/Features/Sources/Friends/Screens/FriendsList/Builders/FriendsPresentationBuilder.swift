import Core
import Foundation
import Match

/// The Friends tab from its content. Pure: the compatibility and the signature come from Match (FRI §3).
struct FriendsPresentationBuilder {
    var content: FriendsContentModel
    var resources: FriendsResourcesUIModel

    /// FRI-R04: by name, with the handle and the compatibility with the user.
    /// "Search by name" keeps the friends whose name holds the query, ignoring case and accents; with none, it forgives
    /// a typo, then offers the closest names instead of nothing.
    func friends(matching query: String) -> [FriendRowUIModel] { search(query).rows }

    func search(_ query: String) -> (rows: [FriendRowUIModel], isApproximate: Bool) {
        let byName = content.snapshot.friends
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        // A friend is found by their name or their handle, with or without the `@`.
        let isHandle = query.trimmingCharacters(in: .whitespaces).hasPrefix("@")
        let typed = isHandle ? Handle.normalized(query) : query
        let found = FuzzySearch.search(byName, query: typed) { [$0.name] + ($0.handle.map { [$0] } ?? []) }
        // A handle is looked up as typed: the closest names would only stand in the way of the person found.
        if isHandle, found.isApproximate { return ([], false) }
        let rows = found.items.map { friend in
            let compatibility = content.user.map { TableMatch.compatibility($0.map, friend.map) } ?? 0
            return FriendRowUIModel(id: friend.id, name: friend.name, handleText: friend.handle.map { "@" + $0 },
                                    compatibilityText: resources.compatibility(compatibility), photo: friend.photo)
        }
        return (rows, found.isApproximate)
    }

    var countText: String { resources.count(content.snapshot.friends.count) }

    /// FRI-R07c: the person found by a handle; a friend already shows among the friends instead.
    var handleResult: HandleResultRowUIModel? {
        guard case let .found(match) = content.handleSearch,
              !content.snapshot.friends.contains(where: { $0.id == match.id }) else { return nil }
        return HandleResultRowUIModel(id: match.id, name: match.name, handleText: "@" + match.handle,
                                      signature: MapReading(map: match.map).signature, photo: match.photo,
                                      isRequested: content.snapshot.requested.contains(match.id),
                                      hasAsked: content.snapshot.incoming.contains { $0.id == match.id })
    }

    var handleSearchText: String? {
        switch content.handleSearch {
        case let .searching(handle): resources.lookingFor(handle)
        case let .notFound(handle): resources.noOneGoesBy(handle)
        case .none, .found: nil
        }
    }

    /// FRI-R04b: who the user added (a request not answered yet), then who they invited (not on UVVA yet), each by
    /// name. An added contact goes by the name in the address book when Quick add knows it.
    var pending: [PendingFriendRowUIModel] {
        let friendIDs = Set(content.snapshot.friends.map(\.id))
        let contactNames = Dictionary(content.suggestions.map { ($0.id, $0.contactName) }) { first, _ in first }
        let contactPhotos = Dictionary(content.suggestions.compactMap { s in s.photo.map { (s.id, $0) } }) { first, _ in first }
        let added = content.snapshot.requested
            .subtracting(friendIDs)
            .compactMap { id -> PendingFriendRowUIModel? in
                guard let name = contactNames[id] ?? content.snapshot.requestedNames[id] else { return nil }
                return PendingFriendRowUIModel(id: "added-\(id)", name: name, statusText: resources.addedText.uppercased(),
                                               photo: content.snapshot.requestedPhotos[id] ?? contactPhotos[id])
            }
        let invited = content.invites.map {
            PendingFriendRowUIModel(id: "invited-\($0.id)", name: $0.name, statusText: resources.invitedText.uppercased())
        }
        return byName(added) + byName(invited)
    }

    private func byName(_ rows: [PendingFriendRowUIModel]) -> [PendingFriendRowUIModel] {
        rows.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// FRI-R08a: newest first.
    var requests: [FriendRequestRowUIModel] {
        content.snapshot.incoming
            .sorted { $0.sentAt > $1.sentAt }
            .map { FriendRequestRowUIModel(id: $0.id, name: $0.name, signature: MapReading(map: $0.map).signature,
                                           photo: $0.photo, handleText: $0.handle.map { "@" + $0 }) }
    }

    /// FRI-R11c: "Sent to you", newest first, each wine a ticket: the wine, who sent it, and its match with the user's
    /// map, the same percentage its sheet opens with.
    var received: [ReceivedWineRowUIModel] {
        content.received.map { received in
            ReceivedWineRowUIModel(id: received.id, title: resources.sentYouAWine(received.fromName),
                                   fromText: resources.sentFrom(received.fromName), wineName: received.wine.name,
                                   matchText: content.user.map { "\(Similarity.percent(received.wine.profile, $0.map))%" })
        }
    }

    /// FRI-R07, R07a, R08. Whoever the user asked leaves the strip: they wait at the end of the list (FRI-R04b).
    var quickAdd: QuickAddState {
        switch content.contactsAccess {
        case .notDetermined: return .askAccess
        case .denied: return .openSettings
        case .granted:
            let leftOut = Set(content.snapshot.friends.map(\.id)).union(content.snapshot.requested)
            let rows = content.suggestions
                .filter { !leftOut.contains($0.id) }
                .map { suggestion in
                    QuickAddRowUIModel(id: suggestion.id, name: suggestion.contactName,
                                       signature: MapReading(map: suggestion.map).signature, photo: suggestion.photo)
                }
            return rows.isEmpty ? .noSuggestions : .suggestions(rows)
        }
    }

    /// FRI-R06: the empty tab, with nobody in it, so the invite shows: no friend, no request, nobody to suggest in
    /// Quick add and nobody added or invited (2026-12-05: someone to add or already added kept the invite showing).
    var isEmpty: Bool {
        guard content.snapshot.friends.isEmpty, content.snapshot.incoming.isEmpty, pending.isEmpty else { return false }
        if case .suggestions = quickAdd { return false }
        return true
    }

    /// FRI-R06, R07b: Quick add shows with someone to suggest, or, with friends, to ask for the contacts. It stays
    /// hidden while the contacts are looked up, so nothing shows only to go. With nobody
    /// left to suggest it goes: contacts are added from the search ("Add from contacts", FRI-R04a).
    var showsQuickAdd: Bool {
        switch quickAdd {
        case .suggestions: true
        case .noSuggestions: false
        case .askAccess, .openSettings: !isEmpty
        }
    }

    var toastText: String? { content.newFriendName.map(resources.newFriend) }

    /// FRI-R18: inactive below two.
    func selectButtonText(selected: Int) -> String {
        selected < 2 ? resources.pickAtLeastTwoText : resources.findBottle(selected)
    }

    /// D6: once the table is full, and there are friends left out.
    func tableFullText(selected: Int, limit: Int) -> String? {
        selected >= limit && content.snapshot.friends.count > limit ? resources.tableFull(limit) : nil
    }

    var invite: FriendsInviteUIModel? {
        guard let user = content.user else { return nil }
        let reading = MapReading(map: user.map)
        return FriendsInviteUIModel(title: resources.inviteTitleText, message: resources.inviteMessage(user.inviteLink),
                                    heading: resources.inviteHeadingText, name: user.firstName,
                                    phrase: reading.dominantPhrase, chartValues: user.map.chartValues,
                                    strongAxes: Set(reading.highlighted.compactMap { PalateAxis.allCases.firstIndex(of: $0) }))
    }
}
