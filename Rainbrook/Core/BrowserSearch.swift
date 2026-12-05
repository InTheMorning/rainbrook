import Foundation

/// ADR 0037 §Search: the results of each search type.
public struct BrowserSearch: Sendable {
    public enum Kind: CaseIterable, Hashable, Sendable {
        case all, artists, releases, tracks, playlists, curators, live
    }

    public struct Row: Equatable, Sendable, Identifiable {
        public let id: String
        public let kind: Kind
        public let typeWord: String
        public let title: String
        public let subtitle: String?
        public let imageURL: URL?
        public let route: BrowserRoute
    }

    public static let allRowLimit = 5
    public private(set) var rows: [Kind: [Row]] = [:]
    public private(set) var liveRows: [LiveTab.Row] = []
    public private(set) var isUnavailable = false

    public init() {}

    /// A read error keeps the earlier rows. ADR 0037 §The data source item 6.
    public mutating func search(_ text: String, kind: Kind, client: MusicIndexClient, now: Double) async {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        var failed = false
        let kinds = kind == .all ? Kind.allCases.filter { $0 != .all } : [kind]
        for current in kinds {
            guard !Task.isCancelled else { return }
            do {
                if current == .live {
                    let result = try await LiveTab.matching(query, client: client, now: now)
                    guard !Task.isCancelled else { return }
                    liveRows = kind == .all ? Array(result.prefix(Self.allRowLimit)) : result
                    continue
                }
                let result: [Row]
                if current == .artists {
                    let prefix = Self.sortKey(query)
                    let names = try await Self.artistNames(query, prefix: prefix, client: client, now: now)
                    result = names.compactMap { row in
                        // Stophammer ADR 0090: sort_name contains the complete order key.
                        guard row.sortName.hasPrefix(prefix) else { return nil }
                        let route: BrowserRoute
                        switch row.kind {
                        case "name": route = .artistName(key: row.key, name: row.name)
                        case "publisher":
                            guard let guid = row.feedGuid else { return nil }
                            route = .artistPublisher(feedGuid: guid, name: row.name)
                        default: return nil
                        }
                        return Row(id: "artist:\(row.kind):\(row.key)", kind: .artists, typeWord: "Artist",
                                   title: row.name, subtitle: nil, imageURL: row.imageURL.flatMap(URL.init(string:)), route: route)
                    }
                } else {
                    let apiKind: SearchKind
                    switch current {
                    case .releases: apiKind = .releases
                    case .tracks: apiKind = .tracks
                    case .playlists: apiKind = .playlists
                    case .curators: apiKind = .curators
                    case .all, .artists, .live: continue
                    }
                    let hits: [SearchRow] = try await client.all(.search(query: query, kind: apiKind), now: now)
                    result = hits.compactMap { Self.row($0, kind: current) }
                }
                guard !Task.isCancelled else { return }
                rows[current] = result
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
            }
        }
        isUnavailable = failed
    }

    /// ADR 0037 §Search item 4: `from` starts the list at the text, and the list follows `sort_name`.
    /// So the read stops at the first page that ends after the prefix, with a maximum of 10 pages.
    private static func artistNames(
        _ query: String, prefix: String, client: MusicIndexClient, now: Double
    ) async throws -> [ArtistNameRow] {
        var names: [ArtistNameRow] = []
        var cursor: String?
        for _ in 0..<10 {
            let page: MusicIndexPage<ArtistNameRow> = try await client.page(
                .artistNames(from: query), cursor: cursor, now: now
            )
            names += page.rows
            guard let last = page.rows.last, last.sortName.hasPrefix(prefix) || last.sortName < prefix,
                  page.pagination.hasMore, let next = page.pagination.cursor else { break }
            cursor = next
        }
        return names
    }

    /// ADR 0037 §Search item 2: All keeps the first five rows of each type.
    public func shown(_ kind: Kind) -> [Row] {
        if kind != .all { return rows[kind] ?? [] }
        return Kind.allCases.filter { $0 != .all }.flatMap { Array((rows[$0] ?? []).prefix(Self.allRowLimit)) }
    }

    private static func row(_ hit: SearchRow, kind: Kind) -> Row? {
        guard let title = hit.title else { return nil }
        let route: BrowserRoute
        let word: String
        switch kind {
        case .releases:
            route = .release(feedGuid: hit.entityID, title: title)
            word = ReleaseTypeWord.word(releaseKind: hit.releaseKind)
        case .tracks:
            guard let guid = hit.feedGuid else { return nil }
            route = .release(feedGuid: guid, title: hit.feedTitle ?? title)
            word = "Track"
        case .playlists:
            route = .playlist(feedGuid: hit.entityID, title: title)
            word = "Playlist"
        case .curators:
            route = .curator(feedGuid: hit.entityID, name: title)
            word = "Curator"
        case .all, .artists, .live: return nil
        }
        return Row(id: "\(hit.entityType):\(hit.feedGuid ?? ""):\(hit.entityID)", kind: kind, typeWord: word,
                   title: title, subtitle: kind == .tracks ? hit.trackArtist ?? hit.releaseArtist : hit.releaseArtist,
                   imageURL: (hit.trackImageURL ?? hit.feedImageURL).flatMap(URL.init(string:)), route: route)
    }

    /// Stophammer docs/API.md §GET /v1/feeds/by-name and ADR 0090 §2 define this order key.
    public static func sortKey(_ text: String) -> String {
        let normalized = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").lowercased()
        var folded = ""
        let replacements: [Unicode.Scalar: String] = [
            "ø": "o", "æ": "ae", "œ": "oe", "ß": "ss", "ł": "l", "đ": "d", "ð": "d", "þ": "th", "ı": "i"
        ]
        for scalar in normalized.decomposedStringWithCompatibilityMapping.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark: continue
            default: folded += replacements[scalar] ?? String(scalar)
            }
        }
        guard let first = folded.unicodeScalars.first else { return "" }
        var key = (97...122).contains(first.value) ? "" : "#"
        var digits = ""
        func flushDigits() {
            guard !digits.isEmpty else { return }
            key += String(repeating: "0", count: max(0, 20 - digits.count)) + digits
            digits = ""
        }
        for scalar in folded.unicodeScalars {
            if (48...57).contains(scalar.value) { digits.unicodeScalars.append(scalar) }
            else { flushDigits(); key.unicodeScalars.append(scalar) }
        }
        flushDigits()
        return key
    }
}

public enum ReleaseTypeWord {
    public static func word(releaseKind: String?) -> String {
        switch releaseKind {
        case "album": "Album"
        case "ep": "EP"
        case "single": "Single"
        default: "Release"
        }
    }
}
