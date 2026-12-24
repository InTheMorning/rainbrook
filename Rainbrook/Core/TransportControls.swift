import MusicIndexFFI

/// ADR 0035 §The player screen item 4: the round button at one side of the main control.
public enum TransportSideControl: Equatable, Sendable {
    case previous, next, back, forward, goLive

    public var symbol: String {
        switch self {
        case .previous: "backward.end.fill"
        case .next: "forward.end.fill"
        case .back: "gobackward.15"
        case .forward: "goforward.30"
        case .goLive: "forward.end"
        }
    }

    public var label: String {
        switch self {
        case .previous: appText("Previous")
        case .next: appText("Next")
        case .back: appText("Back 15 seconds")
        case .forward: appText("Forward 30 seconds")
        case .goLive: appText("Go live")
        }
    }
}

extension TransportSource {
    /// The source of a queue item (ADR 0035 §The sources).
    ///
    /// The song list of an episode has no code, so the songs state is not known here. The crate then gives `episode`,
    /// because the app has no song to go to. `library` gives the medium of a private item.
    public static func onDemand(_ item: QueueItem, library: [LibraryTrack]) -> TransportSource {
        let medium = isPrivateKey(key: item.feedGuid)
            ? library.first { $0.trackGuid == item.trackGuid && $0.feedGuid == item.feedGuid }?.medium : nil
        return transportOnDemandSource(feedGuid: item.feedGuid, group: item.group, privateMedium: medium, hasSongs: nil)
    }

    /// True for a queue item, false for a station and a live item.
    public var isOnDemand: Bool { transportSeekRange(source: self) == .item }

    /// The button before the main control. Nil shows no button and keeps its position free.
    public func leadingControl(hasWindow: Bool) -> TransportSideControl? {
        switch transportPreviousNext(source: self) {
        case .queueTracks: .previous
        case .skipBackForward: .back
        case .backOnly: hasWindow ? .back : nil
        case .episodeSongs, .none: nil
        }
    }

    /// The button after the main control. Nil shows no button and keeps its position free.
    public func trailingControl(showsGoLive: Bool) -> TransportSideControl? {
        switch transportPreviousNext(source: self) {
        case .queueTracks: .next
        case .skipBackForward: .forward
        case .backOnly: showsGoLive ? .goLive : nil
        case .episodeSongs, .none: nil
        }
    }
}
