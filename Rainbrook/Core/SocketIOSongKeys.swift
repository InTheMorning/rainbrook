import Foundation

/// ADR 0038 rule 7: selects a trigger action for each Socket.IO song key.
public struct SocketIOSongKeys: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case none
        case give(String)
        case restart(String)
    }

    private var lastKey: String?
    private var hasSeenLive = false
    private var hasGap = false

    public init() {}

    /// ADR 0038 rule 7: a non-live status after live marks a connection gap.
    public mutating func status(_ status: EventStreamStatus) {
        switch status {
        case .live:
            hasSeenLive = true
        default:
            if hasSeenLive { hasGap = true }
        }
    }

    /// ADR 0038 rule 7: selects a trigger action for a new key.
    public mutating func key(_ key: String) -> Action {
        defer { hasGap = false }
        guard let lastKey else {
            self.lastKey = key
            return .give(key)
        }
        guard key != lastKey else { return .none }
        self.lastKey = key
        return hasGap ? .restart(key) : .give(key)
    }

    /// ADR 0038 rule 7: a repeat of the last state after a gap keeps the candidate. The gap ends.
    public mutating func repeatedState() {
        hasGap = false
    }

    /// A new trigger session with the same connection: the next key is the first key.
    /// The connection history and an open gap stay, because the client did not change.
    public mutating func newSession() {
        lastKey = nil
    }

    /// ADR 0038 rule 7: stop or an event change clears the key and gap.
    public mutating func reset() {
        lastKey = nil
        hasSeenLive = false
        hasGap = false
    }
}
