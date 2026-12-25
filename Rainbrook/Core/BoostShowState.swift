import Foundation
import MusicIndexFFI

/// The show and the song feed titles of the boosts of one stream. musicindex ADR 0146 owns the rules.
///
/// musicindex-lib selects the show and makes the record. This type keeps the two values that the lib does not keep:
/// the title of the last show payload and the index feed title of each song feed GUID.
@MainActor
public final class BoostShowState {
    /// Reads the index `feed_title` of a feed GUID in its medium group. It gives nil when the read fails.
    public typealias FeedTitleRead = @Sendable (_ feedGuid: String, _ group: MediumGroup) async -> String?

    /// The title of the last show payload of the stream that plays (R-BOOSTSONG-2 item 4).
    public private(set) var keptShowTitle: String?
    private var feedTitles: [String: String] = [:]
    private var feedTitleReads: [String: Task<Void, Never>] = [:]
    private let readFeedTitle: FeedTitleRead

    public init(readFeedTitle: @escaping FeedTitleRead) {
        self.readFeedTitle = readFeedTitle
    }

    /// Tells if the station of the list plays. A station that is only selected does not play (R-BOOSTSONG-2 item 2).
    /// `PlayerView` uses the same rule for the station of the player screen.
    public nonisolated static func stationPlays(transportIsTrack: Bool, liveItemPlays: Bool, state: PlaybackState) -> Bool {
        !transportIsTrack && !liveItemPlays && state.canStop
    }

    /// Removes the kept show payload when the listener starts a different stream (R-BOOSTSONG-2 item 4).
    /// The feed titles stay, because a feed GUID gives the same title on each stream.
    public func streamStarted() {
        keptShowTitle = nil
    }

    /// Keeps the show title of a payload. A song payload with no `podcastName` starts one read of its index feed
    /// title (R-BOOSTSONG-3 item 2). The app reads the title when the payload arrives, so a boost does not wait.
    /// The read uses the group of the payload (`relayPayloadGroup`, musicindex ADR 0149 R-PODSEARCH-5 item 5).
    public func receive(_ payload: RelayValuePayload) {
        keptShowTitle = boostKeptShowTitle(kept: keptShowTitle, payload: payload)
        guard relayPayloadKind(payload: payload) == .song, payload.podcastName?.isEmpty ?? true,
              let feedGuid = payload.feedGuid, !feedGuid.isEmpty,
              feedTitles[feedGuid] == nil, feedTitleReads[feedGuid] == nil else { return }
        let read = readFeedTitle
        let group = relayPayloadGroup(payload: payload)
        feedTitleReads[feedGuid] = Task { [weak self] in
            let title = await read(feedGuid, group)
            guard let self else { return }
            self.feedTitleReads[feedGuid] = nil
            // A failed read is not kept, so the next payload of the feed reads it again.
            if let title, !title.isEmpty { self.feedTitles[feedGuid] = title }
        }
    }

    /// The kept index feed title of a feed GUID, or nil.
    public func feedTitle(feedGuid: String) -> String? { feedTitles[feedGuid] }

    /// Waits for each feed title read that runs. The tests use it.
    func readsEnded() async {
        while let read = feedTitleReads.values.first { await read.value }
    }

    /// The context of one boost of `payload`. The show comes from the source that plays (R-BOOSTSONG-2 item 1).
    /// `liveItemTitle` is the `feedTitle` of the live item that plays. `playingStationName` is the name of the
    /// station only when it plays (`stationPlays`).
    public func context(
        action: BoostAction, uuid: String, payload: RelayValuePayload,
        liveItemTitle: String?, playingStationName: String?
    ) -> BoostContext {
        BoostContext(
            action: action, uuid: uuid,
            show: boostShow(
                liveItemTitle: liveItemTitle, showPayloadTitle: keptShowTitle, playingStationName: playingStationName
            ),
            songFeedTitle: payload.feedGuid.flatMap { feedTitles[$0] }
        )
    }

    public func episodeContext(
        action: BoostAction, uuid: String, payload: RelayValuePayload, show: BoostShow?
    ) -> BoostContext {
        BoostContext(action: action, uuid: uuid, show: show, songFeedTitle: payload.podcastName)
    }
}
