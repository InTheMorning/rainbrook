import Foundation
import MusicIndexFFI

/// The wait of the app for the result of a station play (ADR 0058), and the times when the app sends
/// `StationEvent.close`.
///
/// ADR 0053, energy audit item D1, and musicindex ADR 0140 R-STATION-2: Close ends each feed read of the station list,
/// its retry waits and the read after 60 s. So the app sends it when the list does not show and no play waits.
public struct StationPlayRequest: Equatable, Sendable {
    /// The station that the app waits for, or nil.
    public private(set) var id: String?
    /// The revision of the list when the wait started. An older update does not end the wait.
    public private(set) var revision: UInt64 = 0
    private var listShows = false
    /// The list went during a wait, so the end of the wait sends Close.
    private var closeWaits = false

    public init() {}

    /// The app shows the station list and sends `StationEvent.open`.
    public mutating func openList() {
        listShows = true
        closeWaits = false
    }

    public mutating func start(id: String, revision: UInt64) {
        self.id = id
        self.revision = revision
    }

    /// The result of the play came, so the lib read of the play ended. Gives `.close` when the list went during the
    /// wait, because the other reads of the list continue.
    public mutating func finish() -> StationEvent? {
        guard id != nil else { return nil }
        id = nil
        defer { closeWaits = false }
        return closeWaits ? .close : nil
    }

    /// The app ends the wait before the result. Gives `.close` when a wait ran and the list does not show. While the
    /// list shows, its reads continue, and the app ignores the result of the play.
    public mutating func cancel() -> StationEvent? {
        guard id != nil else { return nil }
        id = nil
        closeWaits = false
        return listShows ? nil : .close
    }

    /// The station list goes. Close also ends the read of a play, so during a wait `finish` or `cancel` gives it.
    public mutating func leaveList() -> StationEvent? {
        guard listShows else { return nil }
        listShows = false
        closeWaits = id != nil
        return closeWaits ? nil : .close
    }

    /// A new list replaced the list, so no read of the old list is left to close.
    public mutating func replaceList() {
        id = nil
        closeWaits = false
    }
}
