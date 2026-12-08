import Core
import Foundation
import Match

/// Formats discovered contacts without fetching data or changing request state.
struct ContactsPresentationBuilder {
    func build(from contacts: DiscoveredContacts, query: String, requested: Set<String>,
               invited: Set<String>, isLoadingContacts: Bool) -> ContactsUIModel {
        let everyone = contacts.onUVVA.map(\.contact) + contacts.toInvite
        let found = FuzzySearch.search(everyone, query: query) { [$0.displayName] }
        let foundIDs = Set(found.items.map(\.id))
        let onUVVA = accountRows(contacts.onUVVA.filter { foundIDs.contains($0.contact.id) }, requested: requested)
        let toInvite = inviteRows(contacts.toInvite.filter { foundIDs.contains($0.id) }, invited: invited)
        let count = contacts.onUVVA.count
        let isSearching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        return ContactsUIModel(
            isLoading: isLoadingContacts,
            title: count == 0 && !isLoadingContacts ? nil : String(localized: "Contacts", bundle: .module),
            onUVVATitle: title(for: count), onUVVA: onUVVA, toInvite: toInvite,
            letters: indexLetters(in: toInvite),
            noResults: isSearching && onUVVA.isEmpty && toInvite.isEmpty,
            isApproximate: found.isApproximate
        )
    }

    private func accountRows(_ contacts: [(contact: DeviceContact, account: PublicProfile)],
                             requested: Set<String>) -> [ContactRowUIModel] {
        contacts.map { row in
            ContactRowUIModel(id: row.contact.id, name: row.contact.displayName, initials: row.contact.initials,
                              note: row.account.map.map { MapReading(map: $0).signature }, letter: row.contact.indexLetter,
                              state: requested.contains(row.contact.id) ? .requested : .add)
        }
    }

    private func inviteRows(_ contacts: [DeviceContact], invited: Set<String>) -> [ContactRowUIModel] {
        var anchored: Set<String> = []
        return contacts.map { contact in
            let letter = contact.indexLetter
            return ContactRowUIModel(id: contact.id, name: contact.displayName, initials: contact.initials, note: nil,
                                     letter: letter,
                                     state: invited.contains(contact.id) ? .invited : .invite,
                                     phone: contact.phones.first,
                                     letterAnchor: anchored.insert(letter).inserted ? Self.anchor(for: letter) : nil)
        }
    }

    /// Where the A–Z bar jumps for `letter`.
    static func anchor(for letter: String) -> String { "letter-\(letter)" }

    private func title(for count: Int) -> String {
        count == 1 ? String(localized: "1 of your contacts is on UVVA", bundle: .module)
            : String(localized: "\(count) of your contacts are on UVVA", bundle: .module)
    }

    private func indexLetters(in rows: [ContactRowUIModel]) -> [String] {
        var letters: [String] = []
        for row in rows where letters.last != row.letter { letters.append(row.letter) }
        return letters
    }
}
