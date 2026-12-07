import Foundation

/// The segments of the Playlists tab (ADR 0044 §The Playlists tab).
public enum PlaylistsSegment: String, CaseIterable, Sendable {
    case queue
    case publicPlaylists
    case personalPlaylists

    /// The segments in the sequence of the segmented control. Operator choice, 2026-12-06: Queue, Personal, Public.
    public static let ordered: [PlaylistsSegment] = [.queue, .personalPlaylists, .publicPlaylists]

    /// The segment that shows when the tab opens. The app does not keep the last segment, so this stays Public.
    public static let initial = PlaylistsSegment.publicPlaylists

    public var title: String {
        switch self {
        case .queue: "Queue"
        case .publicPlaylists: "Public"
        case .personalPlaylists: "Personal"
        }
    }

    /// The list of the sort menu and the view icons, or nil when the segment shows neither.
    /// The queue has a fixed sequence, so it shows no sort menu and no view icons.
    public var list: ListID? {
        switch self {
        case .queue: nil
        case .publicPlaylists: .publicPlaylists
        case .personalPlaylists: .personalPlaylists
        }
    }
}
