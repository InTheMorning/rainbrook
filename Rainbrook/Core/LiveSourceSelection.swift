import Foundation

public enum LiveSourceSelection: Equatable, Sendable {
    case relay, socketIO

    /// ADR 0032 rule 3: selects a source from the display response body.
    public static func decide(status: Int?, body: Data?) -> LiveSourceSelection {
        guard status != nil, let body else {
            return .relay
        }
        return (try? JSONSerialization.jsonObject(with: body, options: [.fragmentsAllowed])) != nil ? .relay : .socketIO
    }
}
