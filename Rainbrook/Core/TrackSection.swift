import Foundation
import MusicIndexFFI

/// The download states of the tracks of a page for `pageActions` (musicindex ADR 0153 R-GROUPDL-4). A nil GUID or a
/// nil state is a state that the app does not know. `complete` is false when the page has more tracks than GUIDs.
public func pageDownloads(
    tracks: [(trackGuid: String?, playBlock: PlayBlock?)], trackCount: Int, state: (String) -> LibraryItemState?
) -> PageDownloads {
    PageDownloads(complete: tracks.count == trackCount, states: tracks.map {
        PageTrackDownload(state: $0.trackGuid.flatMap(state), playBlock: $0.playBlock)
    })
}

public func artistPageDownloads(
    releaseGuids: [String], releases: [LibraryRelease], playBlock: (LibraryTrack) -> PlayBlock?,
    state: (String) -> LibraryItemState?
) -> (trackCount: Int, downloads: PageDownloads) {
    let listed = releaseGuids.compactMap { guid in releases.first { $0.feedGuid == guid } }
    let tracks = listed.flatMap(\.tracks)
    let complete = listed.count == releaseGuids.count && listed.allSatisfy {
        $0.trackCount == Int64($0.tracks.count)
    }
    return (tracks.count, PageDownloads(complete: complete, states: tracks.map {
        PageTrackDownload(state: state($0.trackGuid), playBlock: playBlock($0))
    }))
}

/// ADR 0058 item 35: the sequence and the limit of the Tracks section. The crate gives Reverse, the order and the
/// toggle (musicindex ADR 0054 R-LIST-13 item 7 and R-LIST-14). The app adds the limit of 25 rows.
public struct TrackSection: Equatable, Sendable {
    public let kind: PageKind
    public let count: Int

    public init(kind: PageKind, count: Int) {
        self.kind = kind
        self.count = max(0, count)
    }

    private var trackCount: UInt32 { UInt32(clamping: count) }
    public var showAllTitle: String? { count > 25 ? appText("Show all %@", count.formatted(.number.locale(appLocale))) : nil }

    /// musicindex ADR 0110 R-ROWS-2: the reversed sequence precedes the limit.
    public func indexes(showsAll: Bool, reversed: Bool, order: [UInt32]? = nil) -> [Int] {
        let ordered = order ?? pageTrackOrder(kind: kind, trackCount: trackCount, reversed: reversed)
        return (showsAll ? ordered[...] : ordered.prefix(25)).map(Int.init)
    }

    public func canMove(reversed: Bool) -> Bool {
        count >= 2 && canMoveRows(kind: kind, reversed: reversed)
    }

    /// The Reverse toggle, or nil for a page with no Reverse (musicindex ADR 0054 R-LIST-14).
    public func reverseItem(reversed: Bool) -> PageReverseItem? {
        guard var item = pageReverseItem(kind: kind, trackCount: trackCount, reversed: reversed, language: appLanguage) else {
            return nil
        }
        // musicindex ADR 0122 "The Phone Lists" names the entry of each page. The crate gives the word of the website.
        item.title = appText("Reverse order")
        return item
    }

    public static func footer(hasGrayTrack: Bool) -> String? {
        hasGrayTrack ? appText("A gray track cannot play.") : nil
    }
}

extension ListArrangement {
    public func orderedRows<Row>(in source: [Row]) -> [Row] {
        order.compactMap { source.indices.contains(Int($0)) ? source[Int($0)] : nil }
    }
}
