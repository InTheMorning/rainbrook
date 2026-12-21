import Foundation
import MusicIndexFFI

/// The wait of the app for the result of a station play (ADR 0058), and the event that ends it.
///
/// ADR 0053, energy audit item D1: the lib read and its retry wait continue until the app sends
/// `StationEvent.close` (musicindex-lib api task 042). So the end of a wait gives that event.
public struct StationPlayRequest: Equatable, Sendable {
    /// The station that the app waits for, or nil.
    public private(set) var id: String?
    /// The revision of the list when the wait started. An older update does not end the wait.
    public private(set) var revision: UInt64 = 0

    public init() {}

    public mutating func start(id: String, revision: UInt64) {
        self.id = id
        self.revision = revision
    }

    /// The result of the play came. The lib read ended, so no event is necessary.
    public mutating func finish() {
        id = nil
    }

    /// The app ends the wait before the result. Gives `.close` when a wait ran, else nil.
    public mutating func cancel() -> StationEvent? {
        guard id != nil else { return nil }
        id = nil
        return .close
    }

    /// The app leaves the station list. Gives `.close` only when no play waits, because Close also ends the read of
    /// that play.
    public func leaveList() -> StationEvent? {
        id == nil ? .close : nil
    }
}
