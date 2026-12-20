import MusicIndexFFI

/// ADR 0031 §The button states: the states of **Boost** and **Support links** for one display state.
/// The two states come from the same track, so they agree for each track and change in the same update.
/// What a manual boost pays (ADR 0047 §Manual boost).
public extension ManualBoostTarget {
    public var title: String {
        switch self {
        case .station(let track): track.title
        case .onDemand(let title, _, _): title
        }
    }

    public var artist: String {
        switch self {
        case .station(let track): track.artist
        case .onDemand(_, let artist, _): artist
        }
    }
}

/// ADR 0047 §Manual boost: the boost sheet keeps its target from the time that it opens. For a station track, it also
/// keeps the payload of that time. The pairing keeps only its last 8 payloads, so later payloads can remove the payload
/// of the target while the sheet stays open.
public struct KeptManualTarget: Equatable, Sendable {
    public let target: ManualBoostTarget?
    /// The payload of a station target when the sheet opened, or nil.
    public let stationPayload: RelayValuePayload?

    public init(target: ManualBoostTarget?, pairing: BoostPairing) {
        self.target = target
        if case .station(let track) = target {
            stationPayload = pairing.payload(track: track)
        } else {
            stationPayload = nil
        }
    }

    /// The target for `boostDecideManual`. A station target with a kept payload gives that payload, with the same
    /// title and artist. The lib pays the payload of an on-demand target directly, so the decision does not read the
    /// pairing again. Without a kept payload, the decision reads the pairing.
    public var decisionTarget: ManualBoostTarget? {
        guard case .station(let track) = target, let stationPayload else { return target }
        return .onDemand(title: track.title, artist: track.artist, payload: stationPayload)
    }
}

public struct TrackActions: Equatable, Sendable {
    public struct Song: Equatable, Sendable {
        public let feedGuid: String
        public let itemGuid: String
        public let title: String
        /// The medium group of the feed. The song opens its page and reads its Library add in this group (musicindex
        /// ADR 0149 R-PODSEARCH-5).
        public let group: MediumGroup

        public init?(feedGuid: String?, itemGuid: String?, title: String, group: MediumGroup) {
            guard let feedGuid, !feedGuid.isEmpty, let itemGuid, !itemGuid.isEmpty else { return nil }
            self.feedGuid = feedGuid
            self.itemGuid = itemGuid
            self.title = title
            self.group = group
        }

        /// The page of the song: a release in the group music, or a show in the group podcast.
        public var route: BrowserRoute {
            BrowserRoute.feed(feedGuid: feedGuid, title: title, group: group)
        }

        public static func select(queue: QueueItem?, title: String, payload: RelayValuePayload?) -> Song? {
            if let queue {
                return Song(feedGuid: queue.feedGuid, itemGuid: queue.trackGuid, title: queue.title, group: queue.group)
            }
            guard let payload, !payload.isDeadBlock else { return nil }
            // A relay value payload names no medium group. A station plays the items of music feeds.
            return Song(feedGuid: payload.feedGuid, itemGuid: payload.itemGuid, title: title, group: .music)
        }
    }

    public let song: Song?

    /// What a manual boost can pay now, or nil. ADR 0047 §Manual boost owns the rule.
    public let boostTarget: ManualBoostTarget?
    /// The links of the **Support links** menu group.
    public let supportLinks: [RelaySupportLink]

    public var isBoostActive: Bool { boostTarget != nil }
    public var isSupportLinksActive: Bool { !supportLinks.isEmpty }

    /// No track: no song, boost target or support links.
    public static let none = TrackActions(track: nil, valueEnded: false, pairing: BoostPairing())

    /// `track` is the relay track that ICY sync selected. `valueEnded` is true when its value block ended (ADR 0028).
    /// Then the lines show the station identity, with no song, boost target or support links.
    public init(track: RelayTrackDisplay?, valueEnded: Bool, pairing: BoostPairing) {
        guard let track else {
            boostTarget = nil
            song = nil
            supportLinks = []
            return
        }
        let payload = pairing.manualPayload(track: track, valueEnded: valueEnded)
        boostTarget = payload == nil ? nil : .station(track: track)
        song = Song.select(queue: nil, title: track.title, payload: payload)
        supportLinks = valueEnded ? [] : track.funding
    }

    /// A queue track plays. `payload` is the value of the play, or nil while the app reads it.
    /// A queue track has no support links. The queue gives its song identity separately.
    public init(onDemandTitle title: String, artist: String?, payload: RelayValuePayload?) {
        song = nil
        if let payload, payload.isPayable {
            boostTarget = .onDemand(title: title, artist: artist ?? "", payload: payload)
        } else {
            boostTarget = nil
        }
        supportLinks = []
    }
}

/// The app compares the HLS window inputs before it publishes a new window (ADR 0035).
extension HlsWindow: Equatable {
    public static func == (lhs: HlsWindow, rhs: HlsWindow) -> Bool {
        lhs.start() == rhs.start() && lhs.liveEdge() == rhs.liveEdge()
            && lhs.targetDuration() == rhs.targetDuration() && lhs.bufferSetting() == rhs.bufferSetting()
    }
}
