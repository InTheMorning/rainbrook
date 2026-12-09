/// ADR 0046 item 13: the release filters, with all releases as the default.
public enum ReleaseShow: String, Codable, CaseIterable, Sendable {
    case all, downloadedOnly, privateOnly

    public var title: String {
        switch self {
        case .all: "All releases"
        case .downloadedOnly: "Downloaded only"
        case .privateOnly: "Private feeds only"
        }
    }
}

/// ADR 0046 items 10 to 12: the ordered groups and entries of a list menu.
public struct ListMenu: Sendable {
    public enum Entry: Hashable, Sendable {
        case sort(ListSort)
        case show(ReleaseShow)
        case view(ListView)

        public var title: String {
            switch self {
            case .sort(let sort): sort.title
            case .show(let show): show.title
            case .view(.rows): "Rows"
            case .view(.tiles): "Tiles"
            }
        }

        public var symbol: String? {
            switch self {
            case .view(.rows): "list.bullet"
            case .view(.tiles): "square.grid.2x2"
            default: nil
            }
        }
    }

    public enum Group: String, Sendable {
        case sort = "Sort", show = "Show", view = "View"
    }

    public struct Section: Identifiable, Sendable {
        public var id: Group { group }
        public let group: Group
        public var title: String { group.rawValue }
        public let entries: [Entry]
    }

    public let groups: [Section]

    public init(list: ListID) {
        var groups = [Section(group: .sort, entries: list.sorts.map(Entry.sort))]
        if list == .releases {
            groups.append(Section(group: .show, entries: ReleaseShow.allCases.map(Entry.show)))
        }
        groups.append(Section(group: .view, entries: ListView.allCases.map(Entry.view)))
        self.groups = groups
    }
}
