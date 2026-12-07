import MusicIndexFFI

public struct PlayerScreenModel: Equatable, Sendable {
    public struct SourceName: Equatable, Sendable {
        public let title: String
        public let subtitle: String?
    }

    /// ADR 0040 item 40: the live item, queue context or station gives the source name.
    public static func sourceName(
        liveItem: LiveTab.Row?, queueContextTitle: String?, stationName: String?
    ) -> SourceName {
        if let liveItem {
            if let show = liveItem.feedTitle, !show.isEmpty {
                return SourceName(title: show, subtitle: liveItem.title)
            }
            return SourceName(title: liveItem.title, subtitle: nil)
        }
        if let title = queueContextTitle, !title.isEmpty {
            return SourceName(title: title, subtitle: nil)
        }
        if let stationName, !stationName.isEmpty {
            return SourceName(title: stationName, subtitle: nil)
        }
        return SourceName(title: "Rainbrook", subtitle: nil)
    }

    public enum Control: Equatable, Sendable {
        case play
        case pause
        case stop
    }

    /// ADR 0035 §The HLS window: the seek bar, **Back 15 s**, **Go live** and the distance line.
    public struct WindowRow: Equatable, Sendable {
        public let window: HlsWindow
        /// The play position. During a pause it can be before the start of the window (item 10).
        public let position: Double
        /// Item 8: for example "1:05 behind live". Nil at a distance that does not show **Go live**.
        public let behindLive: String?
        /// The VoiceOver text of `behindLive`, for example "1 minute 5 seconds behind live".
        public let spokenBehindLive: String?

        public var showsGoLive: Bool { behindLive != nil }
        /// The position of the seek bar, in `window.start()...window.latestPosition()`.
        public var barPosition: Double { window.clamp(position: position) }

        public init(window: HlsWindow, position: Double) {
            self.window = window
            self.position = position
            if window.showsGoLive(position: position) {
                let distance = window.distanceBehind(position: position)
                behindLive = PlayTimeText.behindLive(seconds: distance)
                spokenBehindLive = PlayTimeText.spoken(seconds: distance) + " behind live"
            } else {
                behindLive = nil
                spokenBehindLive = nil
            }
        }
    }

    /// ADR 0035 §The seek of an on-demand item: the times and the position of a track.
    public struct SeekRow: Equatable, Sendable {
        public let elapsed: String
        public let remaining: String
        public let spokenValue: String
        public let fraction: Double

        public init(positionSeconds: Double, durationSeconds: Double) {
            let duration = durationSeconds.isFinite ? max(0, durationSeconds) : 0
            let position = positionSeconds.isFinite ? min(max(0, positionSeconds), duration) : 0
            elapsed = PlayTimeText.text(seconds: position)
            remaining = "-" + PlayTimeText.text(seconds: duration - position)
            spokenValue = PlayTimeText.spoken(seconds: position) + " of " + PlayTimeText.spoken(seconds: duration)
            fraction = duration > 0 ? position / duration : 0
        }
    }

    /// ADR 0021 §The status: the status during a drop with no network path.
    public static let waitingForNetworkStatus = "Waiting for the network"

    /// The status line, or nil when the screen shows no status. ADR 0014 §Player screen owns the states with a status.
    public let status: String?
    public let control: Control
    public let isControlEnabled: Bool
    /// ADR 0014 §Player screen: true while the app connects with a network path. The control pulses. No status text shows.
    public let isConnecting: Bool
    /// ADR 0035 §The HLS window item 1: nil when the source has no window, or the item has no seek range.
    public let windowRow: WindowRow?
    public let seekRow: SeekRow?

    /// waitingForNetwork: true during a drop with no satisfied path.
    /// transport: the source that plays. ADR 0035 §Pause and Stop gives its main control.
    /// window and position: the seek range and the play position of the item, or nil.
    public init(
        state: PlaybackState,
        hasSavedStream: Bool,
        waitingForNetwork: Bool = false,
        transport: TransportModel = TransportModel(source: .icecastStation),
        window: HlsWindow? = nil,
        position: Double? = nil,
        durationSeconds: Double? = nil
    ) {
        switch transport.mainControl(for: state) {
        case .play: control = .play
        case .pause: control = .pause
        case .stop: control = .stop
        }
        let hasSource = hasSavedStream || transport.source == .track
        isControlEnabled = control != .play || hasSource
        isConnecting = state == .connecting && !waitingForNetwork
        if let message = state.errorMessage {
            status = message
        } else if !hasSource && !state.canStop {
            status = "Add a station in Settings"
        } else if waitingForNetwork && state == .connecting {
            status = Self.waitingForNetworkStatus
        } else {
            status = state.statusText
        }
        if transport.seekRange == .item, let durationSeconds, durationSeconds.isFinite, durationSeconds > 0 {
            seekRow = SeekRow(positionSeconds: position ?? 0, durationSeconds: durationSeconds)
        } else {
            seekRow = nil
        }
        if transport.hasWindow, state.canStop, state != .interrupted, let window, let position, position.isFinite {
            windowRow = WindowRow(window: window, position: position)
        } else {
            windowRow = nil
        }
    }
}

/// ADR 0031 §The button states: the states of **Boost** and **Support links** for one display state.
/// The two states come from the same track, so they agree for each track and change in the same update.
/// What a manual boost pays (ADR 0036 §Manual boost).
public enum ManualBoostTarget: Equatable, Sendable {
    /// The relay track that ICY sync selected. The pairing gives its payload.
    case station(RelayTrackDisplay)
    /// The queue track that plays. The payload is the value of the play (ADR 0036 §The value of an on-demand item).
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
    /// What a manual boost can pay now, or nil. ADR 0036 §Manual boost owns the rule.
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

/// ADR 0035 §The HLS window: the binding gives the window as an object. Two windows are equal when their inputs are
/// equal, so the screen model and the player compare a window as a value.
extension HlsWindow: Equatable {
    public static func == (lhs: HlsWindow, rhs: HlsWindow) -> Bool {
        lhs.start() == rhs.start() && lhs.liveEdge() == rhs.liveEdge()
            && lhs.targetDuration() == rhs.targetDuration() && lhs.bufferSetting() == rhs.bufferSetting()
    }
}
