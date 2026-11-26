public struct PlayerScreenModel: Equatable, Sendable {
    public enum Control: Equatable, Sendable {
        case play
        case stop
    }

    /// ADR 0021 §The status: the status during a drop with no network path.
    public static let waitingForNetworkStatus = "Waiting for the network"

    /// The status line, or nil while the stream plays. ADR 0014 §Player screen: the Stop button shows that state.
    public let status: String?
    public let control: Control
    public let isControlEnabled: Bool

    /// waitingForNetwork: true during a drop with no satisfied path.
    public init(state: PlaybackState, hasSavedStream: Bool, waitingForNetwork: Bool = false) {
        control = state.canStop ? .stop : .play
        isControlEnabled = control == .stop || hasSavedStream
        if let message = state.errorMessage {
            status = message
        } else if !hasSavedStream && !state.canStop {
            status = "Add a station in Settings"
        } else if waitingForNetwork && state == .connecting {
            status = Self.waitingForNetworkStatus
        } else if state == .playing {
            status = nil
        } else {
            status = state.title
        }
    }
}

/// ADR 0031 §The button states: the states of **Boost** and **Support links** for one display state.
/// The two states come from the same track, so they agree for each track and change in the same update.
public struct TrackActions: Equatable, Sendable {
    /// The track that a manual boost can pay now, or nil. ADR 0013 §Manual boost owns the pairing rule.
    public let boostTarget: TrackDisplay?
    /// The links that the **Support links** sheet shows. Empty when the button is not active.
    public let supportLinks: [TrackDisplay.SupportLink]

    public var isBoostActive: Bool { boostTarget != nil }
    public var isSupportLinksActive: Bool { !supportLinks.isEmpty }

    /// No track: the two buttons are not active.
    public static let none = TrackActions(track: nil, valueEnded: false, pairing: BoostPairing())

    /// `track` is the relay track that ICY sync selected. `valueEnded` is true when its value block ended (ADR 0028).
    /// Then the lines show the station identity, so neither button is active for the track.
    public init(track: TrackDisplay?, valueEnded: Bool, pairing: BoostPairing) {
        guard let track else {
            boostTarget = nil
            supportLinks = []
            return
        }
        boostTarget = pairing.manualPayload(for: track, valueEnded: valueEnded) == nil ? nil : track
        supportLinks = valueEnded ? [] : track.funding
    }
}
