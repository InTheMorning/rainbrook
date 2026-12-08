import Foundation
import MusicIndexFFI

/// ADR 0042 items 5 to 10: the search scopes and their results.
public struct BrowserSearch: Sendable {
    public enum Scope: String, CaseIterable, Hashable, Sendable {
        case all, releases, tracks, artists, labels

        public var title: String { rawValue.capitalized }
    }

    public enum Sort: String, CaseIterable, Sendable {
        case relevance, aToZ, zToA, newest, oldest

        public var title: String {
            self == .relevance ? "Relevance" : listSort!.title
        }

        private var listSort: ListSort? { ListSort(rawValue: rawValue) }

        fileprivate func sorted(_ rows: [Row]) -> [Row] {
            listSort.map { ListOrder.sorted(rows, by: $0) } ?? rows
        }
    }

    public struct Row: Equatable, Sendable, Identifiable, ListSortable {
        public let id: String
        public let scope: Scope
        /// musicindex ADR 0122 R-CLIENT-4: the type word and the dot of `search_row_type_word`. A nil word is a row
        /// with no type word.
        public let typeWord: String?
        public let dot: RowDotColor
        public let hollowDot: Bool
        public let title: String
        public let subtitle: String?
        /// musicindex ADR 0122 R-CLIENT-3 item 3: the subtitle is "Unknown artist" and shows in the muted color.
        public let subtitleIsFallback: Bool
        public let imageURL: URL?
        public let route: BrowserRoute
        public let sortDate: Date?
        /// ADR 0044 item 50: a track row shows the Library state and the duration of its track.
        public var trackGuid: String? = nil
        public var durationSeconds: Int? = nil
        public var sortName: String { title }
    }

    public struct Count: Equatable, Sendable {
        public let rows: Int
        public let hasMore: Bool
    }

    public static let allRowLimit = 5
    public private(set) var rows: [Scope: [Row]] = [:]
    public private(set) var counts: [Scope: Count] = [:]
    public private(set) var notes: [Scope: SearchNote] = [:]
    public private(set) var plan: SearchPlan?
    public private(set) var isUnavailable = false
    public var sort: Sort = .relevance
    private var publishers: [Row] = []

    public init() {}

    /// ADR 0042 items 1 to 6: one page of each request gives the rows and the counts.
    public mutating func search(
        _ text: String, options: SearchPlanOptions,
        client: MusicIndexClient, now: Double
    ) async {
        let nextPlan = searchPlan(text: text, options: options)
        plan = nextPlan
        notes = [:]
        counts = [:]
        let note = searchNote(text: text, options: options, library: .absent)
        for current in Scope.allCases { notes[current] = note }
        guard case let .send(feed, track, publisher) = nextPlan else {
            rows = [:]
            publishers = []
            isUnavailable = false
            return
        }
        var failed = false
        for (entity, request, scopes) in [
            (SearchEntity.feed, feed, [Scope.releases]),
            (.track, track, [.tracks]),
            (.publisher, publisher, [.artists, .labels])
        ] {
            guard !Task.isCancelled else { return }
            guard let request else {
                for current in scopes {
                    rows[current] = []
                    notes[current] = note ?? scopeNote(text: text, options: options, entity: entity)
                }
                if entity == .publisher { publishers = [] }
                continue
            }
            do {
                let page: MusicIndexPage<SearchRow> = try await client.page(
                    .search(entity: entity, request: request), cursor: nil, now: now
                )
                guard !Task.isCancelled else { return }
                if entity == .publisher {
                    publishers = page.rows.compactMap { Self.row($0, scope: .all) }
                }
                for current in scopes {
                    let hits = page.rows.filter { hit in
                        switch current {
                        case .artists: return hit.agreedRoles?.contains("artist") == true
                        case .labels: return hit.agreedRoles?.contains("label") == true
                        default: return true
                        }
                    }
                    rows[current] = hits.compactMap { Self.row($0, scope: current) }
                    counts[current] = Count(rows: hits.count, hasMore: page.pagination.hasMore)
                }
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
            }
        }
        isUnavailable = failed
    }

    public func shown(_ scope: Scope) -> [Row] {
        guard scope == .all else { return sort.sorted(rows[scope] ?? []) }
        let groups = [rows[.releases] ?? [], rows[.tracks] ?? [], publishers]
        return groups.flatMap { Array(sort.sorted($0).prefix(Self.allRowLimit)) }
    }

    public func countText(scope: Scope) -> String? {
        guard scope != .all, let count = counts[scope], count.rows > 0 || !count.hasMore else { return nil }
        return "\(count.rows)\(count.hasMore ? "+" : "")"
    }

    public func countLabel(scope: Scope) -> String {
        guard countText(scope: scope) != nil, let count = counts[scope] else { return scope.title }
        return "\(scope.title), \(count.rows)\(count.hasMore ? " or more" : "") results"
    }

    /// musicindex ADR 0122 R-CLIENT-2: the type word and the credit line come from the binding.
    private static func row(_ hit: SearchRow, scope: Scope) -> Row? {
        guard let title = hit.title else { return nil }
        let entity: SearchRowEntity
        switch hit.entityType {
        case "feed": entity = .feed
        case "track": entity = .track
        case "publisher": entity = .publisher
        default: return nil
        }
        let type = searchRowTypeWord(row: hit.typeWordFacts(entity: entity), playlistLinks: false)
        let route: BrowserRoute
        var credit: RowCreditLine?
        switch entity {
        case .feed:
            if type.dot == .playlist {
                route = .playlist(feedGuid: hit.entityID, title: title)
            } else {
                route = .release(feedGuid: hit.entityID, title: title)
                credit = releaseCreditLine(medium: "music", releaseArtist: hit.releaseArtist, releaseArtistSource: hit.releaseArtistSource)
            }
        case .track:
            guard let guid = hit.feedGuid else { return nil }
            route = .release(feedGuid: guid, title: hit.feedTitle ?? title)
            credit = trackCreditLine(medium: "music", trackArtist: hit.trackArtist)
        case .publisher:
            route = type.dot == .curator
                ? .curator(feedGuid: hit.entityID, name: title)
                : .artistPublisher(feedGuid: hit.entityID, name: title)
        }
        return Row(
            id: "\(hit.entityType):\(hit.feedGuid ?? ""):\(hit.entityID)", scope: scope, typeWord: type.word,
            dot: type.dot, hollowDot: type.hollow, title: title, subtitle: credit?.text ?? hit.releaseArtist,
            subtitleIsFallback: credit?.fallback ?? false,
            imageURL: (hit.trackImageURL ?? hit.feedImageURL).flatMap(URL.init(string:)), route: route,
            sortDate: hit.pubDate.map { Date(timeIntervalSince1970: Double($0)) },
            trackGuid: entity == .track ? hit.entityID : nil, durationSeconds: entity == .track ? hit.durationSecs : nil
        )
    }
}
