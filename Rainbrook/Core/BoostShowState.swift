import Foundation
import MusicIndexFFI

/// The show and the index feeds of the boosts. musicindex ADR 0146 owns the show and the titles. ADR 0047 §The payment
/// owns the feed URL and the position.
///
/// musicindex-lib selects the show and makes the record. This type keeps the two values that the lib does not keep:
/// the title of the last show payload and the index feed (title and RSS URL) of each feed GUID.
@MainActor
public final class BoostShowState {
    /// Reads the index feed of a feed GUID in its medium group. It gives nil when the read fails.
    public typealias FeedRead = @Sendable (_ feedGuid: String, _ group: MediumGroup) async -> PlayFeed?

    /// The title of the last show payload of the stream that plays (R-BOOSTSONG-2 item 4).
    public private(set) var keptShowTitle: String?
    private var feeds: [String: PlayFeed] = [:]
    private var feedReads: [String: Task<Void, Never>] = [:]
    private let read: FeedRead

    public init(read: @escaping FeedRead) {
        self.read = read
    }

    /// Tells if the station of the list plays. A station that is only selected does not play (R-BOOSTSONG-2 item 2).
    /// `PlayerView` uses the same rule for the station of the player screen.
    public nonisolated static func stationPlays(transportIsTrack: Bool, liveItemPlays: Bool, state: PlaybackState) -> Bool {
        !transportIsTrack && !liveItemPlays && state.canStop
    }

    /// Removes the kept show payload when the listener starts a different stream (R-BOOSTSONG-2 item 4).
    /// The feeds stay, because a feed GUID gives the same feed on each stream.
    public func streamStarted() {
        keptShowTitle = nil
    }

    /// Keeps the show title of a payload and starts the read of its index feed.
    public func receive(_ payload: RelayValuePayload) {
        keptShowTitle = boostKeptShowTitle(kept: keptShowTitle, payload: payload)
        readFeed(of: payload)
    }

    /// Starts one read of the index feed of a payload: its title (R-BOOSTSONG-3 item 2) and its RSS URL. A boost
    /// does not wait for the read. A boost during the read, or after a failed read, has no URL.
    /// The read uses the group of the payload (`relayPayloadGroup`, musicindex ADR 0149 R-PODSEARCH-5 item 5).
    /// Do not call this for the payload of a private item. Its GUID can be the GUID of a public feed.
    public func readFeed(of payload: RelayValuePayload) {
        guard let feedGuid = payload.feedGuid, !feedGuid.isEmpty, !isPrivateKey(key: feedGuid),
              feeds[feedGuid] == nil, feedReads[feedGuid] == nil else { return }
        let group = relayPayloadGroup(payload: payload)
        feedReads[feedGuid] = Task { [weak self, read] in
            let feed = await read(feedGuid, group)
            guard let self else { return }
            self.feedReads[feedGuid] = nil
            // A failed read is not kept, so the next payload of the feed reads it again.
            if let feed { self.feeds[feedGuid] = feed }
        }
    }

    /// Keeps the feed that the app read for an on-demand play.
    public func keep(_ feed: PlayFeed, feedGuid: String) { feeds[feedGuid] = feed }

    /// The kept index feed title of a feed GUID, or nil.
    public func feedTitle(feedGuid: String) -> String? { feeds[feedGuid]?.title }

    /// Waits for each feed read that runs. The tests use it.
    func readsEnded() async {
        while let read = feedReads.values.first { await read.value }
    }

    /// The feed that the record names, or nil when its URL is not known.
    private func recordFeed(of payload: RelayValuePayload) -> BoostFeed? {
        guard let feedGuid = payload.feedGuid, let url = feeds[feedGuid]?.feedUrl else { return nil }
        return BoostFeed(key: feedGuid, url: url)
    }

    /// The context of one boost of a live payload, which has no position. The show comes from the source that plays (R-BOOSTSONG-2 item 1).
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
            songFeedTitle: payload.feedGuid.flatMap { feedTitle(feedGuid: $0) },
            feed: recordFeed(of: payload), positionSeconds: nil
        )
    }

    /// The context of one boost of an on-demand play. `show` is the episode of a song, or nil. The show of a stream
    /// does not apply, also when a stream starts before the boost. `positionSeconds` is nil for a song in an episode,
    /// because the position is in the episode and the record names the song. A private item gives no feed.
    public func onDemandContext(
        action: BoostAction, uuid: String, payload: RelayValuePayload, show: BoostShow?, isPrivate: Bool,
        positionSeconds: Double?
    ) -> BoostContext {
        BoostContext(
            action: action, uuid: uuid, show: show, songFeedTitle: payload.podcastName,
            feed: isPrivate ? nil : recordFeed(of: payload), positionSeconds: positionSeconds
        )
    }
}
