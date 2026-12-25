import Foundation
import MusicIndexFFI

/// ADR 0058 items 49 to 51: the player info menu. The crate gives the groups and the entries (`infoMenuState`,
/// musicindex ADR 0117 R-CORE-1). The app gives the input, draws the groups and does the actions.
extension InfoMenuInput {
    /// The input that the player gives to `infoMenuState`. `feedGuid` is the feed GUID of the play, also for a local
    /// key: the crate gives no listing row for a local key. The station row gives the selected stream.
    /// The crate gives the Station group only for a typed station.
    public static func player(song: TrackSong?, trackTitle: String, feedGuid: String?, feed: PlayFeed?, group: MediumGroup = .music,
                              supportLinks: [RelaySupportLink], station: StationRow?) -> InfoMenuInput {
        InfoMenuInput(
            group: group, song: song, trackTitle: trackTitle, feedGuid: feedGuid, feed: feed, supportLinks: supportLinks,
            station: station.map { InfoMenuStation(name: $0.name, kind: $0.kind, streamUrl: $0.candidates.firstSource) }
        )
    }
}

extension InfoMenuAction {
    /// The page that **Open Release** opens: a release in the group music, or a show in the group podcast
    /// (musicindex ADR 0149 R-PODSEARCH-5). Nil for each other action.
    public var browserRoute: BrowserRoute? {
        guard case .openRelease(let feedGuid, let title, let group) = self else { return nil }
        return BrowserRoute.feed(feedGuid: feedGuid, title: title, group: group)
    }
}
