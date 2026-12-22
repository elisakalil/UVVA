import Core
import CoreUI
import Foundation

/// CELLAR-R16c from Friends: the scanner opens with the friend or the table it was opened from, and every friend can
/// be chosen. The wine read opens in Friend Wine on the maps of those chosen: with one friend, the two maps (FRI-R12a);
/// with more, every map, as at a table (FRI-R19). It is sent to those chosen.
enum ScanCompanions {
    static func offer(_ all: [Friend], selected: [Friend]) -> [ScanCompanion] {
        var pool = all
        for friend in selected where !pool.contains(where: { $0.id == friend.id }) { pool.append(friend) }
        return pool.map { ScanCompanion(id: $0.id, name: $0.name, photo: $0.photo) }
    }

    /// The friends chosen, in the order chosen, found among `pool`.
    static func friends(_ ids: [String], in pool: [Friend]) -> [Friend] {
        ids.compactMap { id in pool.first { $0.id == id } }
    }

    /// "Marina", from "Marina Lopes".
    static func firstName(_ name: String) -> String { name.split(separator: " ").first.map(String.init) ?? name }

    static func friendWine(_ wine: Wine, for friends: [Friend], userMap: PalateMap,
                           sending: FriendWinePresentationBuilder.Sending, isInCellar: Bool) -> FriendWineUIModel {
        let reader: FriendWinePresentationBuilder.Reader = if friends.count == 1, let friend = friends.first {
            .both(friendName: firstName(friend.name), userMap: userMap, friendMap: friend.map)
        } else {
            .table(friendNames: friends.map { firstName($0.name) }, userMap: userMap, friendMaps: friends.map(\.map))
        }
        return FriendWinePresentationBuilder(wine: wine, reader: reader, sending: sending, isInCellar: isInCellar).build()
    }
}
