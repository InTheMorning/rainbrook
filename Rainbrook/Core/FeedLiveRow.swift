import MusicIndexFFI

/// The live stream that plays now.
public struct PlayingStream: Equatable, Sendable {
    /// Stops an Icecast stream or pauses an HLS stream (ADR 0035 §Pause and Stop).
    public let control: MainControl
    private let feedGuid: String?
    private let liveItemGuid: String?
    private let stationSource: String?

    /// `source` is the address that plays (`PlayerSources.currentURL`).
    public init(liveItem: LiveTabRow?, source: String?, control: MainControl) {
        self.control = control
        feedGuid = liveItem?.feedGuid
        liveItemGuid = liveItem?.id
        stationSource = liveItem == nil ? source : nil
    }

    /// True when this stream is the stream of the live row (musicindex ADR 0140 R-LIVEROW-1 items 2 and 4). A station
    /// has no live item GUID here, so the address that plays identifies its stream. The other addresses of the station
    /// do not count, because two feeds can have an equal alternate address.
    public func plays(_ row: FeedLiveRow, feedGuid: String) -> Bool {
        if let liveItemGuid { return liveItemGuid == row.liveItemGuid && self.feedGuid == feedGuid }
        guard let stationSource else { return false }
        return row.candidates.contains { $0.sources.contains(stationSource) }
    }
}

extension FeedLiveRow {
    public func rowLines(language: String = appLanguage) -> [RowLine] {
        let live: RowLive?
        switch state {
        case .liveNow: live = .now
        case .next(let start): live = .starts(unixSecs: start)
        default: live = nil
        }
        let item = RowItem(kind: .live, itemTitle: title, live: live)
        return MusicIndexFFI.rowLines(list: .livePageRow, item: item, language: language)
    }
}
