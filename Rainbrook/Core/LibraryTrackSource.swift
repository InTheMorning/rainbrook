import Foundation

/// ADR 0044 item 45, step 3: the release data for playlist tracks.
public enum LibraryTrackSource {
    public static func tracks(
        for items: [QueueItem], client: MusicIndexClient, now: Double
    ) async throws -> [LibraryTrack] {
        var releases: [String: BrowserContext.Release] = [:]
        var tracks: [LibraryTrack] = []
        for item in items {
            let release: BrowserContext.Release
            if let existing = releases[item.feedGuid] {
                release = existing
            } else {
                let feed: FeedResponse = try await client.object(.feed(guid: item.feedGuid), now: now)
                release = BrowserContext.Release(feed: feed)
                releases[item.feedGuid] = release
            }
            tracks.append(LibraryTrack(item: item, release: release))
        }
        return tracks
    }
}
