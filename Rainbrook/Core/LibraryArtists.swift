import Foundation
import MusicIndexFFI

/// ADR 0044 items 4 and 5: the release inputs for the binding artist rules.
public struct LibraryArtistInputs: Codable, Hashable, Sendable {
    public let releaseArtist: String?
    public let releaseArtistSource: String?
    public let publishers: [PublisherRow]

    public init(feed: FeedResponse) {
        releaseArtist = feed.releaseArtist
        releaseArtistSource = feed.releaseArtistSource
        publishers = (feed.publisher ?? []).filter { $0.direction == "music_to_publisher" }
    }

    public var artistRow: ReleaseArtistRow {
        releaseArtistRow(releaseArtist: releaseArtist, releaseArtistSource: releaseArtistSource,
                         links: publishers.compactMap(\.releaseLink))
    }
}

public enum LibraryArtists {
    public enum Group: String, CaseIterable, Sendable {
        // musicindex docs/glossary.md, the row "Unknown artist" (ADR 0067 item 78), gives the word of `.noArtist`.
        case stated, inferred, names, other, noArtist

        public var title: String {
            switch self {
            case .stated: "Stated artists"
            case .inferred: "Inferred artists"
            case .names: "Artist names with no feed"
            case .other: "Other artists"
            case .noArtist: "Unknown artist"
            }
        }

        public var intro: String {
            switch self {
            case .stated: "These feeds state rel=\"artist\"."
            case .inferred: "No feed states rel=\"artist\". The releases link back and credit this name."
            case .names: "These names come only from release credits. No artist feed confirms them."
            case .other: "The index gives no group for these artist feeds."
            case .noArtist: "These releases name no artist."
            }
        }
    }

    public struct Row: ListSortable, Identifiable, Sendable {
        public let id: String
        public var title: String
        public var group: Group
        public var route: BrowserRoute?
        public var artworkURL: URL?
        public var feedGuids: Set<String> = []
        public var sortDate: Date?
        public var sortName: String { title }
        public var canSelect: Bool { !feedGuids.isEmpty }
        public var detail: String {
            feedGuids.isEmpty ? "Following" : ActionMessageText.count(feedGuids.count, unit: .release)
        }

        /// ADR 0044 item 23: selects each Library item of the artist.
        public func items(in contents: LibraryContents) -> LibraryContents {
            LibraryContents(releases: contents.releases.filter { feedGuids.contains($0.feedGuid) },
                            singleTracks: contents.singleTracks.filter { feedGuids.contains($0.feedGuid) })
        }
    }

    public struct Section: Identifiable, Sendable {
        public let group: Group?
        public let rows: [Row]
        public init(group: Group?, rows: [Row]) {
            self.group = group
            self.rows = rows
        }
        public var id: String { group?.rawValue ?? "all" }
    }

    public struct Data: Sendable {
        public let publishers: [PublisherFactsRow]
        public let playlistLinks: Bool

        public init(publishers: [PublisherFactsRow], playlistLinks: Bool) {
            self.publishers = publishers
            self.playlistLinks = playlistLinks
        }

        public static func read(client: MusicIndexClient, now: Double) async -> Data? {
            do {
                let capabilities: NodeCapabilities = try await client.document(.nodeCapabilities, now: now)
                guard capabilities.linkFacts else { return nil }
                let publishers: [PublisherFactsRow] = try await client.all(.artistFacts, now: now)
                return Data(publishers: publishers, playlistLinks: capabilities.playlistLinks)
            } catch { return nil }
        }
    }

    public static func sections(
        _ contents: LibraryContents, follows: FollowList, sort: ListSort, data: Data? = nil
    ) -> [Section] {
        var rows: [Row] = []
        let facts = Dictionary(data?.publishers.map { ($0.feedGuid, $0) } ?? [], uniquingKeysWith: { first, _ in first })
        let artistFollows = follows.follows.filter { $0.kind == .artistName || $0.kind == .artistPublisher }
        let allInputs = contents.releases.compactMap(\.artistInputs) + contents.singleTracks.compactMap(\.artistInputs)
        let links = allInputs.flatMap(\.publishers)
        func publisherRow(_ guid: String) -> Row {
            let follow = artistFollows.first { $0.kind == .artistPublisher && $0.key == guid }
            let title = facts[guid]?.title
                ?? links.first { $0.publisherFeedGuid == guid && $0.remoteFeedTitle != nil }?.remoteFeedTitle
                ?? follow?.name ?? guid
            let group: Group
            switch facts[guid].flatMap({ artistGroup(rowKind: .publisher, facts: $0.facts,
                                                   playlistLinks: data?.playlistLinks ?? false) }) {
            case .stated: group = .stated
            case .inferred: group = .inferred
            case .names: group = .names
            case nil: group = .other
            }
            return Row(id: "publisher:\(guid)", title: title, group: group,
                       route: .artistPublisher(feedGuid: guid, name: title),
                       artworkURL: facts[guid]?.imageURL.flatMap(URL.init(string:)))
        }
        func add(_ row: Row, feedGuid: String? = nil, date: Date? = nil) {
            let index: Int
            if let existing = rows.firstIndex(where: { $0.id == row.id }) { index = existing }
            else { rows.append(row); index = rows.count - 1 }
            if let feedGuid { rows[index].feedGuids.insert(feedGuid) }
            if let date {
                rows[index].sortDate = max(rows[index].sortDate ?? date, date)
            }
        }
        let items = contents.releases.map { ($0.feedGuid, $0.artistInputs, $0.releaseDate) }
            + contents.singleTracks.map { ($0.feedGuid, $0.artistInputs, $0.releaseDate) }
        var feedOrder: [String] = []
        var feeds: [String: (inputs: LibraryArtistInputs?, date: Date?)] = [:]
        for (guid, inputs, date) in items {
            if let existing = feeds[guid] {
                let newest = [existing.date, date].compactMap { $0 }.max()
                feeds[guid] = (existing.inputs ?? inputs, newest)
            } else {
                feedOrder.append(guid)
                feeds[guid] = (inputs, date)
            }
        }
        for guid in feedOrder {
            guard let feed = feeds[guid], let inputs = feed.inputs else { continue }
            let date = feed.date
            switch inputs.artistRow {
            case .publishers(let feedGuids):
                for publisher in feedGuids { add(publisherRow(publisher), feedGuid: guid, date: date) }
            case .name(let key, let text):
                add(Row(id: "name:\(key)", title: text, group: .names,
                        route: .artistName(key: key, name: text)), feedGuid: guid, date: date)
            case .noArtist:
                add(Row(id: "noArtist", title: "Unknown artist", group: .noArtist, route: nil),
                    feedGuid: guid, date: date)
            }
        }
        for follow in artistFollows {
            if follow.kind == .artistPublisher { add(publisherRow(follow.key)) }
            else {
                add(Row(id: "name:\(follow.key)", title: follow.name, group: .names,
                        route: .artistName(key: follow.key, name: follow.name)))
            }
        }
        guard data != nil else {
            let ordered = ListOrder.sorted(rows.filter { $0.group != .noArtist }, by: sort)
                + rows.filter { $0.group == .noArtist }
            return ordered.isEmpty ? [] : [Section(group: nil, rows: ordered)]
        }
        return Group.allCases.compactMap { group in
            let members = rows.filter { $0.group == group }
            return members.isEmpty ? nil : Section(group: group, rows: ListOrder.sorted(members, by: sort))
        }
    }

    public static func needsFacts(_ contents: LibraryContents, follows: FollowList) -> Bool {
        if follows.follows.contains(where: { $0.kind == .artistPublisher }) { return true }
        let inputs = contents.releases.compactMap(\.artistInputs) + contents.singleTracks.compactMap(\.artistInputs)
        return inputs.contains {
            if case .publishers = $0.artistRow { return true }
            return false
        }
    }

    public static func missingFeedGuids(_ contents: LibraryContents) -> [String] {
        var seen = Set<String>()
        return (contents.releases.filter { $0.artistInputs == nil }.map(\.feedGuid)
            + contents.singleTracks.filter { $0.artistInputs == nil }.map(\.feedGuid))
            .filter { seen.insert($0).inserted }
    }
}

/// ADR 0044 item 5: keeps the publisher facts in memory for one hour.
public actor LibraryArtistData {
    private var data: LibraryArtists.Data?
    private var readAt: Double?

    public init() {}

    public func read(client: MusicIndexClient, now: Double, refresh: Bool = false) async -> LibraryArtists.Data? {
        if !refresh, let readAt, now - readAt < FollowedFeeds.readInterval { return data }
        let loaded = await LibraryArtists.Data.read(client: client, now: now)
        guard !Task.isCancelled else { return data }
        data = loaded
        readAt = now
        return data
    }
}

extension LibraryContents {
    public mutating func setArtistInputs(_ inputs: LibraryArtistInputs, feedGuid: String) {
        for index in releases.indices where releases[index].feedGuid == feedGuid {
            releases[index].artistInputs = inputs
            for track in releases[index].tracks.indices {
                releases[index].tracks[track].artistInputs = inputs
            }
        }
        for index in singleTracks.indices where singleTracks[index].feedGuid == feedGuid {
            singleTracks[index].artistInputs = inputs
        }
    }
}
