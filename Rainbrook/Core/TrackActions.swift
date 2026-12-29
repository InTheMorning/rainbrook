import MusicIndexFFI

public enum BoostButtonState: Equatable, Sendable {
    case openSheet
    case inactive
    case openWallet

    public init(walletConnected: Bool, isBoostActive: Bool) {
        if walletConnected {
            self = isBoostActive ? .openSheet : .inactive
        } else {
            self = .openWallet
        }
    }
}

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
    public let episode: EpisodeBoost?

    public init(target: ManualBoostTarget?, pairing: BoostPairing) {
        self.target = target
        episode = nil
        if case .station(let track) = target {
            stationPayload = pairing.payload(track: track)
        } else {
            stationPayload = nil
        }
    }

    public init(episode: EpisodeBoost) {
        self.episode = episode
        stationPayload = nil
        if case .ready(let target, _, _) = episode {
            self.target = target
        } else {
            target = nil
        }
    }

    /// The episode of a song target, or nil.
    public var show: BoostShow? {
        if case .ready(_, let show, _) = episode { return show }
        return nil
    }

    public var note: String? {
        if case .ready(_, _, let note) = episode { return note }
        return nil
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
    /// The song that plays (ADR 0058 item 51). The crate selects it (`trackSongSelect`, musicindex ADR 0117 R-CORE-1).
    public let song: TrackSong?
    /// The feed of the song of a live stream (musicindex ADR 0173 R-PLAYERLINK-4). Nil for a queue track.
    public let songFeed: PlayerSongFeed?
    /// The track GUID of the same song (musicindex ADR 0173 R-PLAYERLINK-6).
    public let songTrack: String?
    /// The title of the track of a live stream, also when no boost is possible. Nil for a queue track.
    public let songTitle: String?

    /// What a manual boost can pay now, or nil. ADR 0047 §Manual boost owns the rule.
    public let boostTarget: ManualBoostTarget?
    /// The links of the **Support links** menu group. The crate gives them (`infoMenuSupportLinks`, musicindex
    /// ADR 0117 R-CORE-1).
    public let supportLinks: [RelaySupportLink]

    public let episodeBoost: EpisodeBoost?

    public var isBoostActive: Bool { boostTarget != nil || episodeBoost == .failed }
    public var isSupportLinksActive: Bool { !supportLinks.isEmpty }

    /// No track: no song, boost target or support links.
    public static let none = TrackActions(track: nil, valueEnded: false, pairing: BoostPairing())

    /// `track` is the relay track that ICY sync selected. `valueEnded` is true when its value block ended (ADR 0028).
    /// Then the lines show the station identity, with no song, boost target or support links.
    public init(track: RelayTrackDisplay?, valueEnded: Bool, pairing: BoostPairing) {
        episodeBoost = nil
        supportLinks = infoMenuSupportLinks(queuePlay: false, track: track, valueEnded: valueEnded)
        guard let track else {
            boostTarget = nil
            song = nil
            songFeed = nil
            songTrack = nil
            songTitle = nil
            return
        }
        boostTarget = pairing.manualPayload(track: track, valueEnded: valueEnded) == nil ? nil : .station(track: track)
        // A song with no recipients has a feed too (musicindex ADR 0173 R-PLAYERLINK-4).
        let payload = pairing.songPayload(track: track, valueEnded: valueEnded)
        songTitle = track.title
        song = trackSongSelect(queue: nil, title: track.title, payload: payload)
        songFeed = playerSongFeed(queue: nil, payload: payload)
        songTrack = playerSongTrack(queue: nil, payload: payload)
    }

    /// A queue track plays. `target` is the manual target of the play: `BoostPlayValues.manualTarget` gives it
    /// (ADR 0047 §Manual boost, musicindex ADR 0117 R-CORE-1). It is nil while the app reads the value.
    /// The queue gives its song identity separately.
    public init(onDemandTarget target: ManualBoostTarget?, episodeBoost: EpisodeBoost? = nil) {
        self.episodeBoost = episodeBoost
        song = nil
        songFeed = nil
        songTrack = nil
        songTitle = nil
        boostTarget = target
        supportLinks = infoMenuSupportLinks(queuePlay: true, track: nil, valueEnded: false)
    }

    public init(episodeBoost: EpisodeBoost) {
        self.init(onDemandTarget: KeptManualTarget(episode: episodeBoost).target, episodeBoost: episodeBoost)
    }
}

/// The app compares the HLS window inputs before it publishes a new window (ADR 0035).
extension HlsWindow: Equatable {
    public static func == (lhs: HlsWindow, rhs: HlsWindow) -> Bool {
        lhs.start() == rhs.start() && lhs.liveEdge() == rhs.liveEdge()
            && lhs.targetDuration() == rhs.targetDuration() && lhs.bufferSetting() == rhs.bufferSetting()
    }
}
