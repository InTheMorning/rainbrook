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

    /// The Library gives names only after `artist:` and `release:` (musicindex ADR 0118 R-QUERY-7 item 2 and ADR 0112
    /// R-QUERY-19 item 3).
    public var libraryField: LibraryNameField? {
        switch self {
        case .artists: .artist
        case .releases: .release
        case .hosts: nil
        }
    }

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

    /// The Library names of the field at the cursor. The saved filter does not apply (musicindex ADR 0128 R-QUERY-25 item 7).
    public func libraryNames(in library: MusicIndexFFI.LibraryModel) -> [LibraryNameRow] {
        guard let field = nameList?.libraryField, let names = list.names else { return [] }
        return library.fieldNames(field: field, prefix: names.prefix)
    }
}

/// One name of the field panel with its source.
public struct SearchNameRow: Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case library, node

        /// The source in words (musicindex ADR 0118 R-QUERY-7 item 2).
        public var text: String {
            switch self {
            case .library: appText("Library")
            case .node: appText("Music Index")
            }
        }
    }

    /// The ID of the crate row. An ID of a Library row is different from each ID of a node row.
    public let id: String
    public let name: String
    public let source: Source
    /// musicindex ADR 0164 R-EXPLICIT-5 item 3: the crate gives the state of the mark.
    public let isExplicit: Bool
}
