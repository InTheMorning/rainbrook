#if os(iOS)
import Foundation
import Combine
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
final class LibraryModel: ObservableObject {
    @Published private(set) var contents: LibraryContents
    @Published private(set) var error: String?
    @Published private(set) var artistData: LibraryArtists.Data?
    private let artistCache = LibraryArtistData()
    private var loadingArtists = false
    private let privateFeeds: PrivateFeedFetcher
    private var refreshingPrivateFeeds = false
    private let store: LibraryStore

    init(store: LibraryStore = .standard, privateFeedHTTP: any PrivateFeedHTTP = URLSessionPrivateFeedHTTP()) {
        privateFeeds = PrivateFeedFetcher(http: privateFeedHTTP)
        self.store = store
        contents = store.read()
    }

    func addPrivateFeed(url: String) async throws -> ActionMessage? {
        let outcome = try await privateFeeds.add(url: url, now: Date())
        try Task.checkCancellation()
        guard let feed = outcome.feed else { throw PrivateFeedFetchError.unreadable }
        let release = LibraryRelease(privateFeed: feed, source: outcome.source)
        let message = change(titles: [release.title], unit: .release, anchorID: release.id, removing: false) {
            $0.add(release)
        }
        if message == nil { throw CocoaError(.fileWriteUnknown) }
        return message
    }

    func refreshPrivateFeeds() async {
        guard !refreshingPrivateFeeds else { return }
        refreshingPrivateFeeds = true
        defer { refreshingPrivateFeeds = false }
        for release in contents.releases where release.isPrivate {
            guard !Task.isCancelled, case .privateFeed(let source) = release.source else { continue }
            let outcome = await privateFeeds.refresh(source: source, now: Date())
            guard !Task.isCancelled,
                  let index = contents.releases.firstIndex(where: { $0.id == release.id }),
                  contents.releases[index] == release else { continue }
            let downloaded = Set(contents.allTracks.filter { DownloadModel.shared.hasDownload($0.trackGuid) }.map(\.trackGuid))
            let refreshed = release.applying(outcome, downloadedTrackKeys: downloaded)
            var updated = contents
            updated.releases[index] = refreshed
            let removed = Set(release.tracks.map(\.trackGuid)).subtracting(refreshed.tracks.map(\.trackGuid))
            updated.singleTracks.removeAll { removed.contains($0.trackGuid) }
            if updated != contents { save(updated) }
        }
    }

    func loadArtists(client: MusicIndexClient, follows: FollowList, refresh: Bool = false) async {
        while loadingArtists {
            do { try await Task.sleep(for: .milliseconds(50)) }
            catch { return }
        }
        guard !Task.isCancelled else { return }
        loadingArtists = true
        defer { loadingArtists = false }
        let now = ProcessInfo.processInfo.systemUptime
        for guid in LibraryArtists.missingFeedGuids(contents) {
            guard !Task.isCancelled else { return }
            guard let feed: FeedResponse = try? await client.object(.feed(guid: guid), now: now),
                  !Task.isCancelled else { continue }
            var updated = contents
            updated.setArtistInputs(LibraryArtistInputs(feed: feed), feedGuid: guid)
            if updated != contents { save(updated) }
        }
        guard !Task.isCancelled else { return }
        if LibraryArtists.needsFacts(contents, follows: follows) {
            let loaded = await artistCache.read(client: client, now: now, refresh: refresh)
            guard !Task.isCancelled else { return }
            artistData = loaded
        } else {
            artistData = nil
        }
    }

    func change(
        titles: [String], unit: ActionUnit, anchorID: String?, removing: Bool,
        update: (inout LibraryContents) -> Void
    ) -> ActionMessage? {
        let before = contents
        var updated = before
        update(&updated)
        guard updated != before, save(updated) else { return nil }
        let name = ActionMessageText.name(titles: titles, unit: unit)
        let text = removing ? ActionMessageText.removedFromLibrary(name) : ActionMessageText.addedToLibrary(name)
        return ActionMessage(anchorID: anchorID, text: text, undo: .library(before: before))
    }

    func restore(_ before: LibraryContents) {
        save(before)
    }

    @discardableResult
    private func save(_ updated: LibraryContents) -> Bool {
        do {
            try store.write(updated)
            contents = updated
            error = nil
            return true
        } catch {
            self.error = "The Library could not be saved. Try again."
            return false
        }
    }
}
#endif
