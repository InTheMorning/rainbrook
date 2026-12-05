import Foundation

/// ADR 0037 §The Live tab.
public struct LiveTab: Sendable {
    public enum Section: Equatable, Sendable { case liveNow, startingSoon, recentlyLive }

    /// One row of a live section.
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: String
        public let section: Section
        public let feedGuid: String
        public let title: String
        public let feedTitle: String?
        public let imageURL: URL?
        public let scheduledStart: Int?
        public let scheduledEnd: Int?
        public let streamURL: URL?
        public let liveValueURI: String?
        /// ADR 0037 §A live item item 3: true only for a row of `view=now`.
        public var showsLiveDot: Bool { section == .liveNow }
        /// ADR 0037 §A live item item 1: true only with a stream.
        public var canPlay: Bool { streamURL != nil }
    }

    /// One release of **New from your artists**.
    public struct Release: Equatable, Sendable, Identifiable {
        public let id: String
        public let title: String
        public let artist: String?
        public let imageURL: URL?
        public let releaseDate: Int?
    }

    public static let readInterval: Double = 60
    public static let recentlyLiveSeconds: Int = 7 * 86_400
    public static let newReleaseCount = 20

    public private(set) var liveNow: [Row] = []
    public private(set) var startingSoon: [Row] = []
    public private(set) var recentlyLive: [Row] = []
    public private(set) var newReleases: [Release] = []
    public private(set) var readAt: Double?
    public private(set) var isUnavailable = false

    public init() {}

    public static func needsFollow(_ list: FollowList) -> Bool { list.follows.isEmpty }

    public func isDue(now: Double) -> Bool {
        guard let readAt else { return true }
        return now - readAt >= Self.readInterval
    }

    public mutating func refresh(
        feeds: Set<String>, artistKeys: [String], client: MusicIndexClient, now: Double, unixNow: Int
    ) async {
        var failed = false
        if feeds.isEmpty {
            liveNow = []
            startingSoon = []
            recentlyLive = []
        } else {
            do { liveNow = try await rows(.now, feeds: feeds, client: client, now: now) }
            catch { failed = true }
            do {
                startingSoon = try await rows(.upcoming, feeds: feeds, client: client, now: now)
                    .sorted { earlier($0.scheduledStart, $1.scheduledStart) }
            } catch { failed = true }
            do {
                recentlyLive = try await rows(.allEnded, feeds: feeds, client: client, now: now)
                    .filter { row in
                        guard let end = row.scheduledEnd ?? row.scheduledStart else { return false }
                        return unixNow < end + Self.recentlyLiveSeconds
                    }
                    .sorted { newer(endTime($0), endTime($1)) }
            } catch { failed = true }
        }
        if artistKeys.isEmpty {
            newReleases = []
        } else {
            var releases: [Release] = []
            var seen = Set<String>()
            var releasesFailed = false
            for key in artistKeys {
                do {
                    let page: MusicIndexPage<FeedSummaryRow> = try await client.page(
                        .recentFeeds(artistKey: key), cursor: nil, now: now
                    )
                    for feed in page.rows where seen.insert(feed.feedGuid).inserted {
                        releases.append(Release(
                            id: feed.feedGuid, title: feed.title, artist: feed.releaseArtist,
                            imageURL: url(feed.imageURL), releaseDate: feed.releaseDate
                        ))
                    }
                } catch {
                    failed = true
                    releasesFailed = true
                }
            }
            // ADR 0037 §The data source item 6: a failed read keeps the earlier rows of the section.
            // Inference: release_date is the best merge field, because the row gives no date of its newest item.
            if !releasesFailed {
                newReleases = Array(
                    releases.sorted { newer($0.releaseDate, $1.releaseDate) }.prefix(Self.newReleaseCount)
                )
            }
        }
        readAt = now
        isUnavailable = failed
    }

    /// ADR 0037 §Search item 1: finds live rows by title or feed title.
    public static func matching(_ text: String, client: MusicIndexClient, now: Double) async throws -> [Row] {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        let tab = LiveTab()
        let live = try await tab.rows(.now, feeds: nil, client: client, now: now)
        let upcoming = try await tab.rows(.upcoming, feeds: nil, client: client, now: now)
        return (live + upcoming).filter { row in
            row.title.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || row.feedTitle?.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    private func rows(_ view: LiveItemsView, feeds: Set<String>?, client: MusicIndexClient, now: Double) async throws -> [Row] {
        let values: [LiveItemRow] = try await client.all(.liveItems(view: view), now: now)
        let section: Section
        switch view {
        case .now: section = .liveNow
        case .upcoming: section = .startingSoon
        case .allEnded: section = .recentlyLive
        }
        return values.filter { feeds?.contains($0.feedGuid) ?? true }.map { value in
            Row(id: value.liveItemGuid, section: section, feedGuid: value.feedGuid, title: value.title,
                feedTitle: value.feedTitle, imageURL: url(value.feedImageURL), scheduledStart: value.scheduledStart,
                scheduledEnd: value.scheduledEnd, streamURL: url(value.enclosureURL), liveValueURI: value.liveValueURI)
        }
    }

    private func url(_ value: String?) -> URL? {
        guard let value, let parsed = URL(string: value), parsed.scheme != nil else { return nil }
        return parsed
    }

    private func endTime(_ row: Row) -> Int? { row.scheduledEnd ?? row.scheduledStart }
    private func earlier(_ left: Int?, _ right: Int?) -> Bool {
        switch (left, right) { case let (a?, b?): return a < b; case (nil, nil): return false; case (nil, _?): return false; default: return true }
    }
    private func newer(_ left: Int?, _ right: Int?) -> Bool {
        switch (left, right) { case let (a?, b?): return a > b; case (nil, nil): return false; case (nil, _?): return false; default: return true }
    }
}
