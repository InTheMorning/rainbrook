import MusicIndexFFI

/// musicindex ADR 0165 R-VIDEO-4: the parts of the player screen that keep their size in each transport state.
public enum PlayerLayout {
    /// The space at each side of the content.
    public static let screenMargin = 16.0
    /// The touch height of the seek bar and of the songs button (musicindex ADR 0068 R-TARGET-1).
    public static let touchHeight = 44.0
    /// The touch height of a line when 44 points cover a different line (musicindex ADR 0068 R-TARGET-1 item 1).
    public static let minimumTouchHeight = 28.0

    /// The content of the seek row slot. The slot is in the layout for each value.
    public enum SeekSlot: Equatable, Sendable {
        case track, window, empty

        public init(source: TransportSource) {
            if transportSeekRange(source: source) == .item {
                self = .track
            } else if transportHasWindow(source: source) {
                self = .window
            } else {
                self = .empty
            }
        }
    }

    /// The height of the slot: the seek bar and one text line. With an accessibility text size, the songs button has
    /// its own line. The height has no source as input, so it is equal for each source.
    public static func seekSlotHeight(textLine: Double, isAccessibilitySize: Bool) -> Double {
        touchHeight + textLine + (isAccessibilitySize ? max(touchHeight, textLine) : 0)
    }

    /// A station and a live item keep the space of the source line. An HLS source can have the group **Quality**, and
    /// an Icecast source cannot.
    public static func reservesSourceLine(source: TransportSource) -> Bool { !source.isOnDemand }

    /// A queue item keeps the space of the third line, because its text comes with the feed answer (ADR 0019). The app
    /// reads no index feed for a private item, so that item keeps no space.
    public static func reservesThirdLine(source: TransportSource, item: QueueItem?) -> Bool {
        guard source.isOnDemand, let item else { return false }
        return !isPrivateKey(key: item.feedGuid)
    }

    /// The album line of a queue item: the title of its feed. An episode, a song in an item and an answer of a
    /// different feed have no album (ADR 0019).
    public static func queueAlbum(item: QueueItem, hasShownSong: Bool, feed: PlayFeed?) -> String? {
        guard item.group == .music, !hasShownSong, let feed, feed.feedGuid == item.feedGuid,
              let title = feed.title, !title.isEmpty else { return nil }
        return title
    }
}
