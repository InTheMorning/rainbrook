import Foundation
import MusicIndexFFI

/// A state of the queue screen in which one tool is gray. The UI test gives the name of the state with `argument`.
///
/// Each state has the name and the data of a shared case of musicindex-lib (musicindex ADR 0148 R-UICHECK-9 item 2).
/// `QueueToolTests` compares the two.
public enum UITestQueueState: String, CaseIterable, Sendable {
    // `random_album` of library-list-cases.json
    case randomNotRead = "The Library has had no Load event"
    case randomEmptyLibrary = "the Library is empty"
    case randomAllInQueue = "all albums are in the queue"
    // `queue_more` of library-list-cases.json
    case moreNotRead = "A music item is current before Load"
    case moreNoCurrent = "The queue is empty"
    case moreEpisode = "The current item is a podcast episode"
    case moreArtistInQueue = "The queue has all releases of the artist"
    case moreAlbumInQueue = "The complete album is in the context"
    case moreNothing = "The album has only the current track"
    // `history_tool` of player/queue-select-cases.json
    case historyEmpty = "Library and download eligibility"

    public static let argument = "-RainbrookUITestQueueState"

    /// The state that the launch arguments name.
    public static let requested = state(in: ProcessInfo.processInfo.arguments)

    static func state(in arguments: [String]) -> Self? {
        guard UITestLaunchData.isRequested(arguments),
              let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return nil }
        return Self(rawValue: arguments[index + 1])
    }

    /// False when the app must not read the Library.
    public var loadsLibrary: Bool { self != .randomNotRead && self != .moreNotRead }

    var releases: [LibraryRelease] {
        switch self {
        case .randomNotRead: [Self.album]
        case .randomEmptyLibrary, .historyEmpty: []
        case .randomAllInQueue: [Self.album, Self.ep, Self.unknown]
        case .moreNotRead, .moreNoCurrent, .moreEpisode, .moreAlbumInQueue: [Self.a]
        case .moreArtistInQueue: [Self.one, Self.b, Self.c, Self.d]
        case .moreNothing: [Self.one]
        }
    }

    var context: [QueueItem] {
        switch self {
        case .randomNotRead, .randomEmptyLibrary, .moreNoCurrent, .historyEmpty: []
        // The case names only the feeds of the queue.
        case .randomAllInQueue: [Self.item("album", "a2"), Self.item("ep", "e1"), Self.item("unknown", "u2")]
        case .moreNotRead, .moreAlbumInQueue: [Self.item("a", "a1"), Self.item("a", "a2")]
        case .moreEpisode: [Self.item("a", "a1", group: .podcast)]
        case .moreArtistInQueue: [Self.item("one", "one1"), Self.item("b", "b1")]
        case .moreNothing: [Self.item("one", "one1")]
        }
    }

    var upNext: [QueueItem] {
        switch self {
        case .moreArtistInQueue: [Self.item("d", "d1")]
        case .historyEmpty: ["a", "b", "c", "d", "e", "f", "g"].map { Self.item("f", $0) } + [Self.item("another-feed", "g")]
        default: []
        }
    }

    var queue: PlaybackQueue {
        let queue = PlaybackQueue()
        if !context.isEmpty {
            _ = queue.update(event: .startContext(items: context, index: 0, title: nil, clearUpNext: false))
        }
        if !upNext.isEmpty { _ = queue.update(event: .addToQueue(items: upNext, startIfIdle: nil)) }
        return queue
    }

    private static let album = release("album", title: "album", tracks: ["a2", "a1"])
    private static let ep = release("ep", title: "ep", typeWord: "EP", kind: "ep", trackCount: 1, tracks: ["e1"])
    private static let unknown = release("unknown", title: "unknown", typeWord: "Release", kind: "unknown", tracks: ["u2", "u1"])
    private static let a = release("a", title: "Title a", tracks: ["a1", "a2", "a3"])
    private static let b = release("b", title: "Title b", typeWord: "Single", tracks: ["b1", "b2"])
    private static let c = release("c", title: "Title c", artist: "Other", tracks: ["c1"])
    private static let d = release("d", title: "Title d", tracks: ["d1"])
    private static let one = release("one", title: "Title one", tracks: ["one1"])

    /// The host is reserved, so no track plays.
    private static let audio = URL(string: "https://test-track.invalid/track.mp3")!

    private static func release(_ guid: String, title: String, artist: String = "Artist", typeWord: String = "Album",
                                kind: String? = nil, trackCount: Int? = nil, tracks: [String]) -> LibraryRelease {
        LibraryRelease(group: .music, feedGuid: guid, title: title, artist: artist, typeWord: typeWord,
                       tracks: tracks.map {
                           LibraryTrack(group: .music, feedGuid: guid, trackGuid: $0, title: $0, artist: artist,
                                        releaseTitle: title, typeWord: "Track", durationSeconds: nil, audioURL: audio)
                       }, releaseKind: kind, trackCount: trackCount)
    }

    private static func item(_ feed: String, _ track: String, group: MediumGroup = .music) -> QueueItem {
        QueueItem(group: group, feedGuid: feed, trackGuid: track, title: track, artist: "Artist", audioURL: audio)
    }
}
