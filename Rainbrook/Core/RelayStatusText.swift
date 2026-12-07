import Foundation
import MusicIndexFFI

/// The user texts for the relay status in the Live value address section of Settings.
/// ADR 0008 §Transport names the two errors that stop the client.
public enum RelayStatusText {
    /// The text for Settings, or nil when no message is necessary.
    public static func message(for status: RelayStatus?) -> String? {
        switch status {
        case .stopped(value: .notFound):
            return "The relay does not know this event. Examine the live value address."
        case .stopped(value: .notReserved):
            return "The relay event is not reserved. Ask the stream producer to reserve it."
        case .waiting:
            return "The relay is not available. Rainbrook tries again."
        case .connecting, .live, .stopped(value: .requested), nil:
            return nil
        }
    }
}
