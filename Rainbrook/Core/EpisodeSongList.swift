import MusicIndexFFI

/// The song list of an episode, as the player shows it (ADR 0035 §The songs of an episode items 4, 7, 11 and 13).
public struct EpisodeSongList: Equatable, Sendable {
    public struct Row: Equatable, Sendable, Identifiable {
        public let split: UInt32
        public let start: Double
        /// Nil while the song is not read, and after a failed read.
        public let title: String?
        public let isTitleMuted: Bool
        public let artist: String?
        public let imageURL: String?
        public let time: String
        public let spokenTime: String

        public var id: UInt32 { split }
        public var cover: Cover? { Cover(imageURL, source: .index) }
    }

    public static let empty = EpisodeSongList(rows: [], position: 0, language: "en")

    public let rows: [Row]
    /// The song whose navigation range has the position (item 2), or nil before the first song.
    public private(set) var currentIndex: Int?

    public init(rows: [EpisodeSongRow], position: Double, language: String) {
        self.rows = rows.sorted { $0.start < $1.start }.map { row in
            // The crate also gives `.unknown` to an indexed song with no recipient. That song has its title.
            let isMissing = row.state == .unknown && row.title == nil
            return Row(split: row.split, start: row.start, title: isMissing ? appText("Unknown song") : row.title,
                       isTitleMuted: isMissing,
                       artist: row.artist.flatMap { $0.isEmpty ? nil : $0 }, imageURL: row.imageUrl,
                       time: playTimeText(seconds: row.start),
                       spokenTime: playTimeSpoken(seconds: row.start, language: language))
        }
        move(to: position)
    }

    /// The position changes often, and the rows do not. Thus a move does not make the rows again.
    public mutating func move(to position: Double) {
        // The same tolerance as the shown song, so a tap on a row selects that row.
        currentIndex = rows.lastIndex { $0.start <= position + seekShortfallSeconds }
    }

    public var buttonText: String {
        guard let currentIndex else { return appText("Songs") }
        return appText("Song %1$lld of %2$lld", number: currentIndex + 1, of: rows.count)
    }

    /// The position of each mark, as a part of the duration (item 7).
    public func markFractions(duration: Double?) -> [Double] {
        guard let duration, duration.isFinite, duration > 0 else { return [] }
        return rows.filter { $0.start >= 0 && $0.start < duration }.map { $0.start / duration }
    }
}
