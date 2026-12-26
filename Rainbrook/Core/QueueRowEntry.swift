import MusicIndexFFI

/// A row of **Playing from** or **History** on the queue screen (musicindex ADR 0170).
///
/// The history can hold one item ID more than one time, so the item ID alone cannot identify a row.
public struct QueueRowEntry: Identifiable {
    public struct ID: Hashable {
        public let itemID: String
        public let occurrence: Int
    }

    public let id: ID
    /// The index in the full list of the section. `QueueEvent.playRow` uses it.
    public let index: Int
    public let item: QueueItem

    /// Counts the occurrences from the end of the list. A new item enters the history at the start, so the other rows
    /// keep their IDs.
    public static func entries(_ items: [QueueItem]) -> [Self] {
        var counts: [String: Int] = [:]
        return items.enumerated().reversed().map { index, item in
            let occurrence = counts[item.id, default: 0]
            counts[item.id] = occurrence + 1
            return Self(id: ID(itemID: item.id, occurrence: occurrence), index: index, item: item)
        }.reversed()
    }
}
