import Foundation
import MusicIndexFFI

/// musicindex ADR 0150 R-LIVEORDER-1: the app gives the result of each connection to `LiveValueRotation`.
/// The crate owns the order of the values and the change to the next value.
public enum LiveValueConnection {
    /// A live status is a connection. A wait status comes after a failed connection, because the client waits for its
    /// backoff before the next connection. The other statuses give no input.
    public static func input(for status: RelayStatus) -> LiveValueInput? {
        switch status {
        case .live: .connected
        case .waiting: .connectionFailed
        case .connecting, .stopped: nil
        }
    }

    /// Rainbrook ADR 0032 item 6: the backoff in seconds between two connections. It is a copy of `BACKOFF_SECONDS`
    /// in `relay-client/src/event_stream.rs:6`, because the binding does not export that constant. The app uses it only
    /// between two reads of a live value document. The relay clients use the constant of the crate.
    /// musicindex ADR 0150 accepts this copy until the binding exports `backoff_seconds`. Delete it in that change.
    public static let backoffSeconds: [Int] = [1, 2, 4, 8, 16, 30]

    /// The wait before the next read after `failures` failed reads in a row.
    public static func backoff(afterFailures failures: Int) -> Duration {
        guard failures > 0 else { return .zero }
        return .seconds(backoffSeconds[min(failures, backoffSeconds.count) - 1])
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 item 5: the wait before the next read after a value ended. `ends` is the count
    /// of ends after the last live connection, with this end. There is no wait until each of the `valueCount` values
    /// ended once. From end `valueCount`, the wait is the backoff. Delete this function when the crate gives the wait.
    public static func endWait(ends: Int, valueCount: Int) -> Duration {
        ends < valueCount ? .zero : backoff(afterFailures: ends - valueCount + 1)
    }
}
