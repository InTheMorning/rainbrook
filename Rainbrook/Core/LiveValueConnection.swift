import Foundation
import MusicIndexFFI

/// musicindex ADR 0150 R-LIVEORDER-1: the app gives the result of each connection to `LiveValueRotation`.
/// The crate owns the order of the values, the change to the next value and the wait after the values end.
public enum LiveValueConnection {
    /// A live status is a connection. A wait status comes after a failed connection, because the client waits for its
    /// backoff before the next connection. A stop on a relay error ends the value (item 5). The other statuses give no
    /// input.
    public static func input(for status: RelayStatus) -> LiveValueInput? {
        switch status {
        case .live: .connected
        case .waiting: .connectionFailed
        case .stopped(let reason): liveValueInputForStop(reason: reason)
        case .connecting: nil
        }
    }

    /// Rainbrook ADR 0032 item 6: the wait before the next read of a document after `failures` failed reads in a row.
    /// The crate gives the backoff.
    public static func backoff(afterFailures failures: Int) -> Duration {
        guard failures > 0 else { return .zero }
        return .seconds(Int(backoffSeconds(attempt: UInt32(clamping: failures - 1))))
    }
}
