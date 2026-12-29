import MusicIndexFFI

/// What the tool **More from…** of the queue screen can add (ADR 0034 §Add more from the album or the artist).
public struct QueueMore: Equatable, Sendable {
    /// The album of the current track.
    public struct Album: Equatable, Sendable {
        public let feedGuid: String
        /// `nil` when the app does not know the title.
        public let title: String?
        /// `nil` when the Library does not have the album. The app then reads the album.
        public let release: LibraryRelease?
    }

    public let trackGuid: String?
    public let album: Album?
    /// The first release of the artist in the Library that is not in the queue.
    public let artistRelease: LibraryRelease?

    public var isEmpty: Bool { album == nil && artistRelease == nil }

    public init(queue: MusicIndexFFI.QueueView?, albumTitle: String?, queueFeedGuids: [String], releases: [LibraryRelease]) {
        guard let queue, let current = queue.current, current.group == .music else {
            trackGuid = nil
            album = nil
            artistRelease = nil
            return
        }
        trackGuid = current.trackGuid
        let release = releases.first { $0.feedGuid == current.feedGuid }
        // The section **Next from** has the rest of an album that plays.
        let albumPlays = queue.context.count > 1 && queue.context.allSatisfy { $0.feedGuid == current.feedGuid }
        if albumPlays || (release == nil && current.isPrivate)
            || release.map({ Self.rest(of: $0, without: current.trackGuid).isEmpty }) == true {
            album = nil
        } else {
            album = Album(feedGuid: current.feedGuid, title: release?.title ?? albumTitle, release: release)
        }
        let artist = release?.artist ?? current.artist ?? ""
        artistRelease = artist.isEmpty ? nil : releases.first {
            $0.group == .music && $0.artist == artist && $0.feedGuid != current.feedGuid
                && !$0.tracks.isEmpty && !queueFeedGuids.contains($0.feedGuid)
        }
    }

    /// The tracks of the release in their sequence, without the current track.
    public static func rest(of release: LibraryRelease, without trackGuid: String?) -> [LibraryTrack] {
        release.tracks.filter { $0.trackGuid != trackGuid }
    }
}
