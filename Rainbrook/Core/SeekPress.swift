import Foundation
import MusicIndexFFI

/// musicindex ADR 0176 R-SEEKZOOM-1: one touch on the seek bar of a track, from the press to the release.
public struct SeekPress: Equatable, Sendable {
    /// A press that stays in `moveLimit` for this time opens the lens.
    public static let holdSeconds = 0.4
    public static let moveLimit = 8.0

    /// The position that a release seeks to.
    public private(set) var position: Double
    /// The position at which the lens opened, or nil without a lens.
    public private(set) var lensStart: Double?
    private let pressX: Double
    private let pressY: Double
    private var x: Double
    private var lensX = 0.0
    private var movedTooFar = false
    private let width: Double
    private let duration: Double

    /// `x` is the distance from the start of a bar with the width `width`. Nil for a bar that permits no seek.
    public init?(x: Double, y: Double, width: Double, duration: Double) {
        guard width > 0, duration.isFinite, duration > 0 else { return nil }
        pressX = x
        pressY = y
        self.x = x
        self.width = width
        self.duration = duration
        position = min(max(x / width, 0), 1) * duration
    }

    /// The lens uses the duration of the touched track. The player can go to the next track before the touch ends.
    public var lens: SeekLens? {
        lensStart.map { SeekLens(position: position, start: $0, duration: duration) }
    }

    public mutating func move(x: Double, y: Double) {
        self.x = x
        if let lensStart {
            position = min(max(lensStart + (x - lensX) / width * SeekLens.windowSeconds, 0), duration)
        } else {
            if hypot(x - pressX, y - pressY) > Self.moveLimit { movedTooFar = true }
            position = min(max(x / width, 0), 1) * duration
        }
    }

    /// The hold time ended. Gives true when the lens opens. A drag opens no lens.
    public mutating func hold() -> Bool {
        guard lensStart == nil, !movedTooFar else { return false }
        lensStart = position
        lensX = x
        return true
    }
}

/// The content of the lens: a short part of the track with the position in its center (R-SEEKZOOM-1 items 3 and 5).
public struct SeekLens: Equatable, Sendable {
    public static let windowSeconds = 30.0
    static let markSeconds = 5.0

    public let position: Double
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

    /// The change from the point where the lens opened, for example "+0.4 s". It agrees with the shown times.
    public func changeText(decimalSeparator: String = ".") -> String {
        let change = Self.tenths(position) - Self.tenths(start)
        let size = abs(change)
        return "\(change < 0 ? "\u{2212}" : "+")\(size / 10)\(decimalSeparator)\(size % 10) s"
    }

    private static func tenths(_ seconds: Double) -> Int {
        Int((max(0, seconds) * 10 + 0.000_001).rounded(.down))
    }
}
