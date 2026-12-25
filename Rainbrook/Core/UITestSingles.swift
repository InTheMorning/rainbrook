import Foundation

enum UITestSingles {
    private typealias JSON = [String: Any]

    static let artist = "Cedar Coast"
    static let artistGUID = guid(800)
    static let label = "Harbor Records"
    static let labelGUID = guid(801)
    static let nameArtist = "Inland Echo"
    static let nameKey = "inland echo"
    private static let newest: Int64 = 1_798_156_800

    private struct Release {
        let id: Int
        let title: String
        let artist: String
        let date: Int64?
        let tracks: Int?
        var kind: String? = nil

        var guid: String { UITestSingles.guid(id) }
        var cover: URL { URL(string: "https://covers.invalid/singles-\(id).bmp")! }

        var feed: JSON {
            var feed = UITestSingles.feed(guid: guid, title: title, medium: "music")
            feed["release_artist"] = artist
            feed["release_artist_source"] = "itunes_author"
            feed["episode_count"] = tracks
            feed["release_kind"] = kind
            feed["newest_item_at"] = date
            feed["image_url"] = cover.absoluteString
            if artist == UITestSingles.artist {
                feed["named_feeds"] = [[
                    "publisher_feed_guid": artistGUID, "remote_feed_title": artist, "role": "artist",
                    "role_agreement": "both", "two_way_validated": true
                ]]
            }
            return feed
        }

        var track: JSON {
            [
                "feed_guid": guid, "track_guid": UITestSingles.guid(id + 100), "title": title,
                "feed_title": title, "track_artist": artist, "created_at": 0, "updated_at": 0,
                "explicit": false, "duration_secs": 225, "image_url": cover.absoluteString,
                "enclosure_url": "https://test-track.invalid/\(id).mp3"
            ]
        }

        func link(publisher: String, role: String) -> JSON {
            var link: JSON = [
                "direction": "publisher_to_music", "music_feed_guid": guid, "publisher_feed_guid": publisher,
                "music_names_publisher": true, "publisher_lists_music": true, "publisher_link_resolution": "guid",
                "reciprocal_declared": true, "two_way_validated": true, "role_source": "publisher_rel",
                "role": role, "role_agreement": "both", "music_rel": role, "publisher_rel": role,
                "remote_feed_guid": guid, "remote_feed_title": title, "remote_feed_medium": "music",
                "remote_explicit": false, "remote_feed_image_url": cover.absoluteString
            ]
            link["remote_episode_count"] = tracks
            link["newest_item_at"] = date
            return link
        }
    }

    private static let releases: [Release] = (0..<13).map { index in
        Release(id: 820 + index, title: "Cedar Single \(index + 1)", artist: artist,
                date: newest - Int64(index) * 43_200, tracks: 1)
    } + [
        Release(id: 840, title: "Cedar Album", artist: artist, date: newest - 700_000, tracks: 9),
        Release(id: 841, title: "Inland Single 1", artist: nameArtist, date: newest - 800_000, tracks: 1),
        Release(id: 842, title: "Inland Single 2", artist: nameArtist, date: newest - 830_000, tracks: 1),
        Release(id: 843, title: "Inland Single 3", artist: nameArtist, date: newest - 860_000, tracks: 1),
        Release(id: 844, title: "Inland EP", artist: nameArtist, date: newest - 900_000, tracks: 4, kind: "ep"),
        Release(id: 845, title: "Harbor Album", artist: "Tidal Light", date: newest - 950_000, tracks: 10),
        Release(id: 846, title: "Harbor Single", artist: "Tidal Light", date: newest - 990_000, tracks: 1),
        Release(id: 847, title: "Cedar Archive Single", artist: artist, date: newest - 2_592_000, tracks: 1),
        Release(id: 848, title: "Unknown Release", artist: nameArtist, date: nil, tracks: nil)
    ]

    static func answer(_ request: URLComponents) -> String? {
        func value(_ name: String) -> String? { request.queryItems?.first { $0.name == name }?.value }
        switch request.path {
        case "/v1/node/capabilities":
            return json([
                "capabilities": ["artist_newest", "artist_role_filter", "artist_row_release_artist", "list_filters"],
                "list_filters": [
                    "feeds/recent": ["feed": ["kind", "tracks", "min_tracks", "not_explicit"]],
                    "feeds/by-name": ["publisher": ["agreed_role_other_than"]]
                ]
            ])
        case "/v1/feeds/recent":
            let matches = releases.filter { release in
                if let key = value("artist_key"), release.artist.lowercased() != key { return false }
                if let kinds = value("kind"), !kinds.split(separator: ",").contains(Substring(release.kind ?? "unknown")) { return false }
                if let tracks = value("tracks").flatMap(Int.init), release.tracks != tracks { return false }
                if let minimum = value("min_tracks").flatMap(Int.init), (release.tracks ?? 0) < minimum { return false }
                return true
            }
            let start = max(0, value("cursor").flatMap(Int.init) ?? 0)
            let limit = value("artist_key") == nil ? 10 : 20
            let page = matches.dropFirst(start).prefix(limit)
            return envelope(page.map(\.feed), next: page.endIndex < matches.endIndex ? page.endIndex : nil)
        case "/v1/artist-names":
            return envelope([
                ["kind": "publisher", "key": artistGUID, "feed_guid": artistGUID, "name": artist,
                 "sort_name": artist.lowercased(), "release_count": 15, "two_way_link_count": 15,
                 "agreed_roles": ["artist"], "confirmed_release_artists": [artist], "newest_release_at": newest],
                ["kind": "name", "key": nameKey, "name": nameArtist, "sort_name": nameKey,
                 "release_count": 5, "newest_release_at": newest - 800_000]
            ] as [JSON])
        case "/v1/feeds/by-name" where value("medium") == "publisher":
            return envelope([publisher(guid: labelGUID, title: label, role: "label", releases: labelReleases)])
        case "/v1/feeds/\(artistGUID)":
            return envelope(publisher(guid: artistGUID, title: artist, role: "artist",
                                      releases: releases.filter { $0.artist == artist }))
        case "/v1/feeds/\(labelGUID)":
            return envelope(publisher(guid: labelGUID, title: label, role: "label", releases: labelReleases))
        case "/v1/live-items":
            return envelope([] as [JSON])
        default:
            for release in releases {
                let path = "/v1/feeds/\(release.guid)"
                if request.path == path {
                    var feed = release.feed
                    feed["tracks"] = [release.track]
                    return envelope(feed)
                }
                if request.path == path + "/tracks/\(guid(release.id + 100))" {
                    return envelope(release.track)
                }
            }
            return nil
        }
    }

    private static var labelReleases: [Release] {
        releases.filter { $0.artist == "Tidal Light" }
    }

    private static func publisher(guid: String, title: String, role: String, releases: [Release]) -> JSON {
        var result = feed(guid: guid, title: title, medium: "publisher")
        result["sort_name"] = title.lowercased()
        result["agreed_roles"] = [role]
        result["two_way_link_count"] = releases.count
        result["publisher"] = releases.map { $0.link(publisher: guid, role: role) }
        return result
    }

    private static func feed(guid: String, title: String, medium: String) -> JSON {
        [
            "feed_guid": guid, "title": title, "feed_url": "https://feed.invalid/\(guid).rss",
            "raw_medium": medium, "copy_count": 0, "created_at": 0, "updated_at": 0, "explicit": false
        ]
    }

    private static func guid(_ id: Int) -> String {
        "a1a1a1a1-0000-4000-8000-" + String(format: "%012d", id)
    }

    static func storeCovers(in cache: inout CoverDiskCache) {
        let sizes = [(320, 320), (240, 320), (320, 240), (240, 240)]
        for release in releases {
            let palette = release.id % sizes.count
            let (width, height) = sizes[palette]
            let bytes = UITestLaunchData.bitmap(width: width, height: height, palette: palette)
            cache.write(bytes, for: release.cover, etag: nil, lastModified: nil, checkedAt: Date())
        }
    }

    private static func envelope(_ data: Any, next: Int? = nil) -> String? {
        let pagination: JSON = ["has_more": next != nil, "cursor": next.map(String.init) as Any? ?? NSNull()]
        return json(["data": data, "pagination": pagination, "meta": ["api_version": "1", "node_pubkey": "ui-test"]])
    }

    private static func json(_ object: JSON) -> String? {
        (try? JSONSerialization.data(withJSONObject: object)).map { String(decoding: $0, as: UTF8.self) }
    }
}
