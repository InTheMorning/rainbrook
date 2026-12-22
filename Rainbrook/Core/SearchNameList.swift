import MusicIndexFFI

/// The node list that gives the name rows after a search field (musicindex ADR 0112 R-QUERY-19 and R-QUERY-20).
public enum SearchNameList: Equatable, Sendable {
    case artists, releases, hosts

    public init?(token: String) {
        switch token {
        case "artist:": self = .artists
        case "release:": self = .releases
        case "host:": self = .hosts
        default: return nil
        }
    }

    /// R-QUERY-20 item 2: without the capability of the node, there are no host rows.
    public func isAvailable(_ options: NodeOptions) -> Bool { self != .hosts || options.hostList }

    public func list(baseUrl: String) -> ArtistNamesList {
        switch self {
        case .artists: ArtistNamesList(baseUrl: baseUrl)
        case .releases: .releases(baseUrl: baseUrl)
        case .hosts: .hosts(baseUrl: baseUrl)
        }
    }
}

extension SearchFields {
    /// The names list of the field at the cursor, or nil when the text has an error or the field has no name rows.
    public var nameList: SearchNameList? {
        guard error == nil, let names = list.names else { return nil }
        return SearchNameList(token: names.token)
    }
}
