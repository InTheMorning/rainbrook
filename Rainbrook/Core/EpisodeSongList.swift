import MusicIndexFFI

/// The song list of an episode, as the player shows it (ADR 0035 §The songs of an episode items 4, 7, 11 and 13).
/// The crate `musicindex-api` has the rules (musicindex ADR 0117). This value keeps its answers for the views.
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

        init(_ row: EpisodeSongRow, language: String) {
            split = row.split
            start = row.start
            title = row.title
            isTitleMuted = row.isTitleUnknown
            artist = row.artist.flatMap { $0.isEmpty ? nil : $0 }
            imageURL = row.imageUrl
            time = playTimeText(seconds: row.start)
            spokenTime = playTimeSpoken(seconds: row.start, language: language)
        }
    }

    public private(set) var rows: [Row] = []
    /// The song whose navigation range has the position (item 2), or nil before the first song.
    public private(set) var currentIndex: Int?
    public private(set) var buttonText = ""
    /// The position of each mark, as a part of the duration (item 7).
    public private(set) var marks: [Double] = []
    /// The rows of the crate that made `rows`.
    private var source: [EpisodeSongRow] = []

    public init() {}

    /// The position changes often, and the rows do not. Thus an update makes only changed rows again.
    @MainActor
    public mutating func update(from songs: any EpisodePlayerSongs, position: Double, duration: Double?, language: String) {
        let source = songs.rows(language: language)
        if source != self.source {
            self.source = source
            rows = source.map { Row($0, language: language) }
        }
        currentIndex = songs.currentIndex(at: position)
        buttonText = songs.buttonText(at: position, language: language)
        marks = songs.marks(duration: duration)
    }
}
