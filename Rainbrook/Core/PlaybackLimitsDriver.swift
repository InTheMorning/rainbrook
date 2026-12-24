import Foundation
import MusicIndexFFI

/// ADR 0053: sends the events of the player to the lib model `PlaybackLimits`, and gives its results to the player.
///
/// The lib model owns the limits (ADR 0053 §The place of the logic). This type has no rule of its own. It reads the
/// clock, keeps the last view, and calls the player only when a value changes. The player runs one timer at
/// `onDeadline` and calls `time()` when it fires.
@MainActor
public final class PlaybackLimitsDriver {
    /// Seconds on a clock that continues during a suspension of the app (ADR 0053 §The pause limit item 7).
    public typealias Clock = () -> Double

    private let limits = PlaybackLimits()
    private let now: Clock
    public private(set) var view: LimitsView

    /// The player does `releaseAtPauseLimit`, `stopAtDropLimit` and `failAtStallBudget`.
    /// The chime actions do not come here: `onChimeAllowed` gives the chime.
    public var onAction: (LimitsAction) -> Void = { _ in }
    /// The value of `LimitsView.chimeAllowed` after each change.
    public var onChimeAllowed: (Bool) -> Void = { _ in }
    /// The time of the next deadline after each change, or nil when no limit runs.
    public var onDeadline: (Double?) -> Void = { _ in }

    public init(now: @escaping Clock) {
        self.now = now
        view = limits.view()
    }

    /// Sends one event at the time of the clock. Give a case of `LimitsEvent` with its `at` value open, for example
    /// `send(LimitsEvent.pause)`.
    public func send(_ event: (Double) -> LimitsEvent) {
        let actions = limits.update(event: event(now()))
        let before = view
        view = limits.view()
        // A Time can give StartChime and StopChime together, and an event that ends a drop can follow StartChime.
        // So the chime comes from the view after the update, not from these two actions (part C item 7).
        for action in actions {
            switch action {
            case .startChime, .stopChime: continue
            default: onAction(action)
            }
        }
        if view.chimeAllowed != before.chimeAllowed { onChimeAllowed(view.chimeAllowed) }
        if view.nextDeadline != before.nextDeadline { onDeadline(view.nextDeadline) }
    }

    /// The timer of the deadline fired, or the app runs again after a suspension.
    public func time() {
        send(LimitsEvent.time)
    }

    /// ADR 0053 §The pause limit item 7: a deadline that is in the past applies before Play. The player calls this
    /// function before it selects how to play, so that a release changes that selection.
    public func beforePlay() {
        time()
    }
}

/// The clock of `PlaybackLimitsDriver`: a `ContinuousClock`, which continues during a suspension.
public struct LimitsClock: Sendable {
    private let origin = ContinuousClock.now

    public init() {}

    /// Seconds since this clock was made.
    public func seconds() -> Double {
        Self.seconds(origin.duration(to: .now))
    }

    /// The instant of a deadline that `seconds()` gave.
    public func instant(at seconds: Double) -> ContinuousClock.Instant {
        origin.advanced(by: .milliseconds(Int64((seconds * 1000).rounded(.up))))
    }

    static func seconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

/// ADR 0053 §The pause limit item 2: the relay clients stay open only in these states.
/// ADR 0035 §Pause and Stop keeps the relay session during a pause. `Released` closes it as Stop does.
public enum RelaySessionRule {
    public static func keepsRelaySession(_ state: PlaybackState) -> Bool {
        switch state {
        case .connecting, .playing, .paused: true
        case .stopped, .released, .interrupted, .failed, .failedAtDropLimit, .failedAtStallBudget: false
        }
    }
}
