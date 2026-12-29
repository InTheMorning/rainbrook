import Foundation
import MusicIndexFFI

/// musicindex ADR 0176 R-SEEKZOOM-1: one touch on the seek bar of a track, from the press to the release.
public struct SeekPress: Equatable, Sendable {
    /// The touch area continues for this distance above and below the visible bar. The limits below start at its edges.
    static let areaMargin = 12.0
    /// A finger farther above opens the lens.
    static let openLimit = 28.0
    /// A finger that comes back nearer than this closes the lens.
    static let closeLimit = 6.0
    /// A release farther below gives no seek.
    static let cancelLimit = 60.0

    private struct Zoom: Equatable, Sendable {
        let x: Double
        let position: Double
        let playback: Double
    }

    private var position: Double
    private var zoom: Zoom?
    /// The finger is far below the bar, so a release gives no seek (item 4).
    public private(set) var isCanceled = false
    private let width: Double
    private let area: ClosedRange<Double>
    private let duration: Double

    /// `x` is the distance from the start of a bar with the width `width`. `bar` holds the top and bottom edges of the
    /// visible bar. Nil for a bar that permits no seek.
    public init?(x: Double, width: Double, bar: ClosedRange<Double>, duration: Double) {
        guard width > 0, duration.isFinite, duration > 0 else { return nil }
        self.width = width
        self.duration = duration
        area = bar.lowerBound - Self.areaMargin...bar.upperBound + Self.areaMargin
        position = min(max(x / width, 0), 1) * duration
    }

    /// The position that a release seeks to. Nil when a release gives no seek.
    public var releasePosition: Double? { isCanceled ? nil : position }

    /// The lens uses the duration of the touched track. The player can go to the next track before the touch ends.
    public var lens: SeekLens? {
        zoom.map { SeekLens(position: position, start: $0.playback, duration: duration) }
    }

    /// `playback` is the current position of the player.
    public mutating func move(x: Double, y: Double, playback: Double) {
        let distanceAbove = area.lowerBound - y
        isCanceled = y - area.upperBound > Self.cancelLimit
        if distanceAbove < Self.closeLimit { zoom = nil }
        if let zoom {
            position = min(max(zoom.position + (x - zoom.x) / width * SeekLens.windowSeconds, 0), duration)
            return
        }
        position = min(max(x / width, 0), 1) * duration
        if distanceAbove > Self.openLimit { zoom = Zoom(x: x, position: position, playback: playback) }
    }
}

/// The content of the lens: a short part of the track with the position in its center (R-SEEKZOOM-1 items 2 and 5).
public struct SeekLens: Equatable, Sendable {
    public static let windowSeconds = 30.0
    static let markSeconds = 5.0

    public let position: Double
    /// The playback position when the lens opened.
    public let start: Double
    public let duration: Double

    init(position: Double, start: Double, duration: Double) {
        self.position = position
        self.start = start
        self.duration = duration
    }

    /// The seconds that the lens shows. The window can start before the track and end after it.
    public var window: ClosedRange<Double> {
        position - Self.windowSeconds / 2...position + Self.windowSeconds / 2
    }

    /// The part of the full bar that the frame shows, from 0 to 1.
    public var frame: ClosedRange<Double> {
        max(0, window.lowerBound / duration)...min(1, window.upperBound / duration)
    }

    public struct Mark: Equatable, Sendable {
        public let text: String
        /// The place in the window, from 0 to 1.
        public let fraction: Double
    }

    public var marks: [Mark] {
        let first = (max(0, window.lowerBound) / Self.markSeconds).rounded(.up) * Self.markSeconds
        return stride(from: first, through: min(duration, window.upperBound), by: Self.markSeconds).map {
            Mark(text: playTimeText(seconds: $0), fraction: ($0 - window.lowerBound) / Self.windowSeconds)
        }
    }

    /// The position with tenths of a second, for example "1:23.4".
    public func timeText(decimalSeparator: String = ".") -> String {
        let tenths = Self.tenths(position)
        return playTimeText(seconds: Double(tenths / 10)) + decimalSeparator + String(tenths % 10)
    }

    /// The change from the playback position, for example "+0.4 s". It agrees with the shown times.
    public func changeText(decimalSeparator: String = ".") -> String {
        let change = Self.tenths(position) - Self.tenths(start)
        let size = abs(change)
        return "\(change < 0 ? "\u{2212}" : "+")\(size / 10)\(decimalSeparator)\(size % 10) s"
    }

    private static func tenths(_ seconds: Double) -> Int {
        Int((max(0, seconds) * 10 + 0.000_001).rounded(.down))
    }
}
