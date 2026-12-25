/// musicindex ADR 0165 R-VIDEO-2: a tap or a turn of the phone opens the full screen.
public struct VideoFullScreen: Equatable, Sendable {
    public enum Event: Sendable {
        /// The player screen opens.
        case appear(isLandscape: Bool)
        case tap
        case close
        /// `canOpen` is true when a picture shows and no sheet is above the player screen.
        case turn(isLandscape: Bool, canOpen: Bool)
        /// The playback stopped, or the next source has no picture.
        case pictureEnded
    }

    public private(set) var isOpen = false
    private var isLandscape = false

    public init() {}

    public mutating func handle(_ event: Event) {
        switch event {
        case .appear(let isLandscape):
            if !isOpen { self.isLandscape = isLandscape }
        case .tap:
            isOpen = true
        case .close, .pictureEnded:
            isOpen = false
        case let .turn(isLandscape, canOpen):
            // The player screen and the full screen report the same turn.
            guard isLandscape != self.isLandscape else { return }
            self.isLandscape = isLandscape
            if !isLandscape {
                isOpen = false
            } else if canOpen {
                isOpen = true
            }
        }
    }
}
