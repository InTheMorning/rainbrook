import MusicIndexFFI

/// ADR 0047 §The limits: the station block record and the daily song record of the auto-boosts.
///
/// `start` holds the keys of a boost before the app reads the wallet, so a second boost with the same key cannot
/// start. `send` makes the keys records. `cancel` releases them, because a boost with no wallet adds no record.
public struct AutoBoostRecords {
    private struct Held {
        var block: String?
        let song: String?
        let day: String
    }

    private var blocks = Set<String>()
    private var songs = DailySongRecord()
    private var held: [Int: Held] = [:]
    private var nextID = 0
    /// The latest day of a boost in this session. The day keys sort by date. A boost can wait for its value past
    /// midnight, and its earlier day must not replace the songs of this day.
    private var latestDay = ""
    /// The songs that the app sent before the stored record was read.
    private var unmerged: [(song: String, day: String)] = []
    private var loaded = false

    public init() {}

    /// The blocks that no auto-boost can pay again in this session.
    public var paidBlocks: [String] {
        Array(blocks.union(held.values.compactMap(\.block)))
    }

    /// The songs that no auto-boost can pay again on `day`.
    public func paidSongs(day: String) -> DailySongRecord {
        let copy = DailySongRecord.read(bytes: songs.write())
        for boost in held.values where boost.day == day {
            if let song = boost.song { copy.insert(identity: song, day: day) }
        }
        return copy
    }

    /// Holds the keys of one boost. Gives the identifier for `send` or `cancel`.
    public mutating func start(block: String, song: String?, day: String) -> Int {
        nextID += 1
        held[nextID] = Held(block: block, song: song, day: day)
        latestDay = max(latestDay, day)
        return nextID
    }

    /// The payment starts, so the keys become records. Gives the record to store, or nil when there is no change to
    /// store or the stored record is not read. `load` then gives the merged record.
    public mutating func send(_ id: Int) -> DailySongRecord? {
        guard let boost = held.removeValue(forKey: id) else { return nil }
        if let block = boost.block { blocks.insert(block) }
        guard let song = boost.song, boost.day == latestDay else { return nil }
        songs.insert(identity: song, day: boost.day)
        guard loaded else {
            unmerged.append((song, boost.day))
            return nil
        }
        return songs
    }

    /// No wallet is connected and no payment started, so the keys are free again.
    public mutating func cancel(_ id: Int) {
        held[id] = nil
    }

    /// Adds the songs of this session to the stored record. Gives the record to store.
    public mutating func load(_ stored: DailySongRecord) -> DailySongRecord {
        for entry in unmerged { stored.insert(identity: entry.song, day: entry.day) }
        unmerged.removeAll()
        songs = stored
        loaded = true
        return stored
    }

    /// Clears the blocks of the session, also of a boost that waits. The songs of the day stay.
    public mutating func endSession() {
        blocks.removeAll()
        for id in held.keys { held[id]?.block = nil }
    }
}
