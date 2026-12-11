import MusicIndexFFI

/// ADR 0031 §The button states: the states of **Boost** and **Support links** for one display state.
/// The two states come from the same track, so they agree for each track and change in the same update.
/// What a manual boost pays (ADR 0047 §Manual boost).
public enum ManualBoostTarget: Equatable, Sendable {
    /// The relay track that ICY sync selected. The pairing gives its payload.
    case station(RelayTrackDisplay)
    /// The queue track that plays. The payload is the value of the play (ADR 0047 §The value of an on-demand item).
    case onDemand(title: String, artist: String, payload: RelayValuePayload)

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

public struct TrackActions: Equatable, Sendable {
    /// What a manual boost can pay now, or nil. ADR 0047 §Manual boost owns the rule.
    public let boostTarget: ManualBoostTarget?
    /// The links that the **Support links** sheet shows. Empty when the button is not active.
    public let supportLinks: [RelaySupportLink]

    public var isBoostActive: Bool { boostTarget != nil }
    public var isSupportLinksActive: Bool { !supportLinks.isEmpty }

    /// No track: the two buttons are not active.
    public static let none = TrackActions(track: nil, valueEnded: false, pairing: BoostPairing())

    /// `track` is the relay track that ICY sync selected. `valueEnded` is true when its value block ended (ADR 0028).
    /// Then the lines show the station identity, so neither button is active for the track.
    public init(track: RelayTrackDisplay?, valueEnded: Bool, pairing: BoostPairing) {
        guard let track else {
            boostTarget = nil
            supportLinks = []
            return
        }
        boostTarget = pairing.manualPayload(for: track, valueEnded: valueEnded) == nil ? nil : .station(track)
        supportLinks = valueEnded ? [] : track.funding
    }

    /// A queue track plays. `payload` is the value of the play, or nil while the app reads it.
    /// The **Support links** state does not change for a queue track: the button is not active.
    public init(onDemandTitle title: String, artist: String?, payload: RelayValuePayload?) {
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
