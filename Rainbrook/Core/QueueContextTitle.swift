/// musicindex ADR 0162: the saved queue keeps a name of these lists, not a text in one language.
/// The title of a release or of a playlist is data, so the queue keeps it with no change.
public enum QueueContextTitle: String, CaseIterable, Sendable {
    case tracks = "rainbrook:tracks"
    case episodes = "rainbrook:episodes"
    case library = "rainbrook:library"

    /// The text for a stored title. A queue of an earlier version has its text, and that text stays.
    public static func shown(_ stored: String?) -> String? {
        switch stored.flatMap(Self.init(rawValue:)) {
        case .tracks: appText("Tracks")
        case .episodes: appText("Episodes")
        case .library: appText("In your Library")
        case nil: stored
        }
    }

    /// The heading of the rows after the current track (musicindex ADR 0171 R-QUEUELOOK-2 items 2 and 3).
    public static func header(_ stored: String?) -> String {
        guard let title = shown(stored), !title.isEmpty else { return appText("Next", context: "queue") }
        return appText("Next from: %@", title)
    }
}
