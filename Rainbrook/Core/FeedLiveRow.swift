import MusicIndexFFI

/// The live stream that plays now.
public struct PlayingStream: Equatable, Sendable {
    /// Stops an Icecast stream or pauses an HLS stream (ADR 0035 §Pause and Stop).
    public let control: MainControl
    private let feedGuid: String?
    private let liveItemGuid: String?
    private let sources: Set<String>

    public init(liveItem: LiveTabRow?, station: StationPlay?, control: MainControl) {
        self.control = control
        feedGuid = liveItem?.feedGuid
        liveItemGuid = liveItem?.id
        sources = Set((liveItem?.candidates ?? station?.candidates ?? []).flatMap(\.sources))
    }

    /// True when this stream is the stream of the live row (musicindex ADR 0140 R-LIVEROW-1 items 2 and 4). A station
    /// has no live item GUID here, so an equal source address identifies its stream.
    public func plays(_ row: FeedLiveRow, feedGuid: String) -> Bool {
        if liveItemGuid == row.liveItemGuid, self.feedGuid == feedGuid { return true }
        return row.stream?.candidates.contains { !sources.isDisjoint(with: $0.sources) } == true
    }
}

extension FeedLiveRow {
    /// The live item for the player, or nil for a row with no stream. The row has no explicit value of the live item,
    /// so the caller gives the value of the feed.
    public func playItem(feedGuid: String, group: MediumGroup, feedTitle: String, imageUrl: String?,
                         isExplicit: Bool) -> LiveTabRow? {
        guard let stream, let source = stream.candidates.firstSource else { return nil }
        return LiveTabRow(
            isExplicit: isExplicit, group: group, status: "live", added: false, id: liveItemGuid, section: .liveNow,
            feedGuid: feedGuid, title: title, feedTitle: feedTitle, imageUrl: imageUrl, scheduledStart: nil,
            scheduledEnd: nil, streamUrl: source, candidates: stream.candidates, versions: stream.versions,
            liveValues: stream.liveValues, showsLiveDot: true, canPlay: true
        )
    }
}
