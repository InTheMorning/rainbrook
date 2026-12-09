import Foundation
import MusicIndexFFI

/// ADR 0044 item 15: the data of a row that the tap of "Not in Library" adds.
public enum LibraryAddTarget: Sendable {
    case release(LibraryRelease)
    case tracks([LibraryTrack])
    case releaseFeed(feedGuid: String)
    case track(feedGuid: String, trackGuid: String)
}

public enum LibraryAddItems: Equatable, Sendable {
    case release(LibraryRelease)
    case tracks([LibraryTrack])
}

public enum LibraryAddError: Error, Equatable, Sendable { case unplayableRelease, unresolvedTrack }

/// ADR 0044 item 45, step 3: the release data for playlist tracks. ADR 0044 item 15: the items of an add from a row.
public enum LibraryTrackSource {
    public static func items(
        for target: LibraryAddTarget, client: MusicIndexClient, now: Double
    ) async throws -> LibraryAddItems {
        switch target {
        case .release(let release): return .release(release)
        case .tracks(let tracks): return .tracks(tracks)
        case .releaseFeed(let guid):
            let view = try await page(feedGuid: guid, client: client)
            guard let model = view.release,
                  let release = LibraryRelease(feedGuid: guid, release: model, rows: view.rows) else {
                throw LibraryAddError.unplayableRelease
            }
            return .release(release)
        case .track(let feedGuid, let trackGuid):
            let view = try await page(feedGuid: feedGuid, trackGuid: trackGuid, client: client)
            guard let release = view.release,
                  let item = view.rows.compactMap(\.item).first(where: { $0.trackGuid == trackGuid }),
                  let track = LibraryTrack(item: item, release: release) else {
                throw LibraryAddError.unresolvedTrack
            }
            return .tracks([track])
        }
    }

    /// With a track GUID, the model reads the feed and only that track.
    private static func page(
        feedGuid: String, trackGuid: String? = nil, client: MusicIndexClient
    ) async throws -> FeedPageView {
        let runner = ListRunner(list: FeedPage(baseUrl: client.base.absoluteString), http: client.http)
        return try await runner.resolved(kind: .release, feedGuid: feedGuid, trackGuid: trackGuid)
    }

    public static func tracks(
        for items: [QueueItem], client: MusicIndexClient, now: Double
    ) async throws -> [LibraryTrack] {
        var releases: [String: FeedPageRelease] = [:]
        var tracks: [LibraryTrack] = []
        for item in items {
            let release: FeedPageRelease
            if let existing = releases[item.feedGuid] {
                release = existing
            } else {
                let view = try await page(feedGuid: item.feedGuid, trackGuid: item.trackGuid, client: client)
                guard let model = view.release else { throw LibraryAddError.unplayableRelease }
                release = model
                releases[item.feedGuid] = release
            }
            guard let track = LibraryTrack(item: item.feedPageItem, release: release) else {
                throw LibraryAddError.unresolvedTrack
            }
            tracks.append(track)
        }
        return tracks
    }
}
