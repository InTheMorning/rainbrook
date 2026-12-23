import MusicIndexFFI

/// The lines of a station or a live item (ADR 0028 item 4 and ADR 0058 item 39).
///
/// musicindex-lib selects the track lines and the station lines. It does not know the live item, so this type keeps
/// the title and the feed title of the live item, and gives the fallback title to the lib.
public struct StationLines {
    /// The title when no name is known (ADR 0058 item 40).
    public static let unknownTitle = "Rainbrook"

    private let liveItem: LiveTabRow?
    /// The title of a line with no track title and no title of the station identity.
    public let fallbackTitle: String

    public init(liveItem: LiveTabRow?, stationName: String?) {
        self.liveItem = liveItem
        let name = liveItem.map(\.title) ?? stationName ?? ""
        fallbackTitle = name.isEmpty ? Self.unknownTitle : name
    }

    /// Gives the lines to show. `track` is nil when there is no track.
    ///
    /// A live item with no track, or with a value that ended, shows its title and its feed title.
    public func select(track: TrackLines?, identity: StationIdentity?, valueEnded: Bool) -> TrackLines {
        guard let liveItem else {
            return trackLinesWithStation(
                lines: track, station: identity, valueEnded: valueEnded, fallbackTitle: fallbackTitle
            )
        }
        if let track, !valueEnded { return track }
        return TrackLines(title: fallbackTitle, artist: liveItem.feedTitle, artwork: nil, album: nil, date: nil)
    }
}
