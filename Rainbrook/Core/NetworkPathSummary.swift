import Foundation
import MusicIndexFFI

/// A simplified summary of one network path update.
/// ADR 0008 §Transport: a path change starts a reconnect at once.
public struct NetworkPathSummary: Equatable, Sendable {
    public let isSatisfied: Bool
    public let isConstrained: Bool?
    public let isExpensive: Bool
    /// The interface names, in the order that the system gives.
    public let interfaces: [String]

    public init(isSatisfied: Bool, interfaces: [String], isConstrained: Bool? = nil, isExpensive: Bool = false) {
        self.isSatisfied = isSatisfied
        self.isConstrained = isConstrained
        self.interfaces = interfaces
        self.isExpensive = isExpensive
    }

    public var downloadNetwork: DownloadNetwork {
        guard isSatisfied else { return .none }
        return isExpensive ? .metered : .notMetered
    }

    /// Tells if the client must reconnect, for this path change.
    /// It gives true when the new path is satisfied, and the old path was not
    /// satisfied or used different interfaces.
    /// It gives false when `old` is nil, because the first path is not a change.
    public static func shouldReconnect(from old: NetworkPathSummary?, to new: NetworkPathSummary) -> Bool {
        guard new.isSatisfied else {
            return false
        }
        guard let old else {
            return false
        }
        guard old.isSatisfied else {
            return true
        }
        return old.interfaces != new.interfaces
    }
}
