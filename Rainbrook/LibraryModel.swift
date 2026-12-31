#if os(iOS)
import Foundation
import Combine
import MusicIndexFFI
import RainbrookCore

@MainActor
final class LibraryModel: ObservableObject {
    /// Each change of the Library sets the contents after the model has the change.
    @Published private(set) var contents: MusicIndexFFI.LibraryView {
        didSet { savedItemsUpdates.send(model.savedItems()) }
    }
    /// The open feed pages follow the saved items (musicindex ADR 0164 R-EXPLICIT-3 item 5).
    let savedItemsUpdates: ValueUpdates<SavedItems>
    @Published private(set) var error: String?
    private var model: MusicIndexFFI.LibraryModel
    private var io: LibraryIO
    private var runner: ListRunner<LibraryIO>
    private let libraryStore: JSONFileStore<Data>
    private let followStore: FollowFileStore
    private let privateFeeds: PrivateFeedHTTPRunner
    private var refreshingPrivateFeeds = false
    private var loadingArtists = false
    private var loaded = false
    private var paused = false
    private var pushArtistsOn = false
    private var observation: Task<Void, Never>?
    private var effects: Task<Void, Never>?
    private var downloadEffects: Task<Void, Never>?
    private let downloadBatches: AsyncStream<[LibraryTrack]>.Continuation
    private var transport: Task<Void, Never>?
    /// Runs before a node change replaces the model. The new model has no record of a batch or of Mark as Heard.
    var willReplaceModel: (() -> Void)?

    init(client: MusicIndexClient, privateFeedHTTP: any PrivateFeedHTTP = URLSessionPrivateFeedHTTP()) {
        privateFeeds = PrivateFeedHTTPRunner(http: privateFeedHTTP)
        let store = JSONFileStore<Data>.standard(name: "library.json", empty: Data())
        libraryStore = store
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let follows = FollowFileStore(fileURL: folder.appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent("follows.json"))
        followStore = follows
        let (batches, downloadBatches) = AsyncStream<[LibraryTrack]>.makeStream()
        self.downloadBatches = downloadBatches
        let io = Self.makeIO(base: client.base, store: store, follows: follows, downloadBatches: downloadBatches)
        self.io = io
        model = io.model
        contents = model.view(language: appLanguage)
        savedItemsUpdates = ValueUpdates(model.savedItems())
        runner = ListRunner(list: io, http: client.http)
        downloadEffects = Task { [weak self] in
            for await tracks in batches {
                // The person can remove an episode before its batch comes here.
                guard let self else { return }
                DownloadModel.shared.enqueue(tracks.filter { self.contains(trackGuid: $0.trackGuid) })
            }
        }
    }

    private static func makeIO(
        base: URL, store: JSONFileStore<Data>, follows: FollowFileStore,
        downloadBatches: AsyncStream<[LibraryTrack]>.Continuation
    ) -> LibraryIO {
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: base.absoluteString)
        var reads = true
        #if DEBUG
        reads = UITestQueueState.requested?.loadsLibrary ?? true
        #endif
        if reads { _ = try? model.update(event: .load(library: store.readBytes(), follows: follows.readBytes())) }
        return LibraryIO(model: model, save: { effect in
            switch effect {
            case .saveLibrary(let bytes): try store.writeBytes(bytes)
            case .saveFollows(let bytes): follows.saveBytes(bytes)
            default: break
            }
        }, download: { downloadBatches.yield($0) })
    }

    func changeBase(client: MusicIndexClient) async {
        await runner.stop()
        observation?.cancel()
        willReplaceModel?()
        let io = Self.makeIO(base: client.base, store: libraryStore, follows: followStore, downloadBatches: downloadBatches)
        self.io = io
        model = io.model
        runner = ListRunner(list: io, http: client.http)
        contents = model.view(language: appLanguage)
        if paused { send(.appPaused) }
        if loaded {
            send(.filter(filter: SavedCatalogFilter.shared.filter))
            observeRunner()
        }
        setAutoDownloadPodcasts(DownloadSettingsStore().settings.podcasts.autoDownload)
        if pushArtistsOn { sendPushArtists() }
    }

    func setPaused(_ paused: Bool) {
        self.paused = paused
        if paused { send(.appPaused); return }
        // A read that waits starts with the resume, and it must have the time of now.
        send([LibraryIO.clock(nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)), .appResumed])
    }

    func setAutoDownloadPodcasts(_ on: Bool) {
        send(.autoDownloadPodcasts(on: on, nowMs: SearchListRunner.nowMs(),
                                   unixSecs: Int64(Date().timeIntervalSince1970)))
    }

    /// Gives the artist switch of the push to the crate, which then reads the feeds of the followed artists (musicindex
    /// ADR 0172 R-PUSH-9 item 4).
    func setPushArtists(_ on: Bool) {
        pushArtistsOn = on
        sendPushArtists()
    }

    private func sendPushArtists() {
        send(.pushArtists(on: pushArtistsOn, nowMs: SearchListRunner.nowMs(),
                          unixSecs: Int64(Date().timeIntervalSince1970)))
    }

    private func observeRunner() {
        let runner = runner
        observation = Task { [weak self] in
            for await _ in await runner.views {
                guard !Task.isCancelled, let self, self.runner === runner else { break }
                self.contents = self.model.view(language: appLanguage)
            }
        }
    }

    func load() async {
        guard !loaded else { return }
        loaded = true
        observeRunner()
        let source = SavedCatalogFilter.shared
        effects = Task { [weak self] in
            // The filter is for the catalog requests: the followed feeds of the Live tab and the public playlists.
            // It does not change the saved rows (musicindex ADR 0128 R-QUERY-25 item 7). PlaylistsView sends the toggle
            // of the public playlists.
            let (filter, updates) = source.subscription()
            self?.send(.filter(filter: filter))
            for await filter in updates {
                guard !Task.isCancelled else { break }
                self?.send(.filter(filter: filter))
            }
        }
    }

    deinit {
        observation?.cancel()
        effects?.cancel()
        downloadEffects?.cancel()
    }

    func podcastTrackGuids() -> [String] { model.podcastTrackGuids() }

    func savedItems() -> SavedItems { model.savedItems() }
    /// The segment for the first show of the Library. The value is nil before the crate model has the Library.
    func firstSegment() -> LibrarySegment? { model.firstSegment() }

    func contains(feedGuid: String) -> Bool { model.containsFeed(feedGuid: feedGuid) }
    func contains(trackGuid: String) -> Bool { model.containsTrack(trackGuid: trackGuid) }
    func contains(_ follow: Follow) -> Bool { model.isFollowed(kind: follow.kind, key: follow.key) }
    /// The rows of the **Live** section of an artist page (ADR 0058 item 34). Call it only for an artist follow.
    func liveRows(follow: Follow, liveTab: LiveTabView) -> [LiveTabRow] { model.liveRows(follow: follow, liveTab: liveTab) }
    func fieldNames(for fields: SearchFields) -> [LibraryNameRow] { fields.libraryNames(in: model) }
    func showEpisodes(feedGuid: String) -> [LibraryTrack] { model.showEpisodes(feedGuid: feedGuid) }
    func randomAlbum(queueFeedGuids: [String], seed: UInt64) -> RandomAlbum {
        model.randomAlbum(queueFeedGuids: queueFeedGuids, seed: seed)
    }
    func queueMore(queue: PlaybackQueue, albumTitle: String?) -> QueueMore { model.queueMore(queue: queue, albumTitle: albumTitle) }

    @discardableResult
    func send(_ event: LibraryEvent) -> Bool { send([event]) }

    @discardableResult
    private func send(_ events: [LibraryEvent]) -> Bool {
        do {
            let work = try io.apply(events)
            let next = model.view(language: appLanguage)
            let onlyPlayTime = events.allSatisfy(\.isPlayTime)
            // The play time of a track arrives each 5 seconds. It must not draw the screens again with the same content.
            if !onlyPlayTime || next != contents { contents = next }
            if error != nil { error = nil }
            // The runner sends a view also for empty work, and that view draws the screens again.
            if onlyPlayTime, work.isEmpty { return true }
            let previous = transport
            let runner = runner
            transport = Task {
                await previous?.value
                await runner.perform(work)
            }
            return true
        } catch {
            _ = try? model.update(event: .load(library: libraryStore.readBytes(), follows: followStore.readBytes()))
            contents = model.view(language: appLanguage)
            self.error = appText("The Library could not be saved. Try again.")
            return false
        }
    }

    func addPrivateFeed(url: String) async throws -> String? {
        let outcome = await privateFeeds.run(privateFeedAdd(url: url, nowMs: UInt64(Date().timeIntervalSince1970 * 1_000)))
        try Task.checkCancellation()
        if let error = outcome.error { throw error }
        guard let feed = outcome.feed else { throw PrivateFeedFetchError.unreadable }
        let earlier = Set(contents.privateFeeds.map(\.feedGuid))
        let message = change(events: [.addPrivateFeed(feed: feed, source: outcome.source, releaseId: UUID().uuidString,
                                                     trackIds: feed.items.map { _ in UUID().uuidString })])
        if !message { throw CocoaError(.fileWriteUnknown) }
        // The crate makes the key of the release. The new key is the one that was not in the view before.
        let guid = contents.privateFeeds.first { !earlier.contains($0.feedGuid) }?.feedGuid
        if let release = contents.releases.first(where: { $0.feedGuid == guid }) {
            DownloadModel.shared.add(LibraryAddition(release: release, tracks: release.tracks, isDownload: false),
                                     number: 0, changedLibrary: true, earlierTracks: [])
        }
        return guid
    }

    func refreshPrivateFeeds() async {
        guard !refreshingPrivateFeeds else { return }
        refreshingPrivateFeeds = true
        defer { refreshingPrivateFeeds = false }
        for entry in contents.privateFeeds {
            guard !Task.isCancelled,
                  let release = contents.releases.first(where: { $0.feedGuid == entry.feedGuid }) else { continue }
            let outcome = await privateFeeds.run(privateFeedRefresh(source: entry.source, nowMs: UInt64(Date().timeIntervalSince1970 * 1_000)))
            guard !Task.isCancelled, contents.releases.contains(release) else { continue }
            let downloaded = contents.allTracks.filter { DownloadModel.shared.hasDownload($0.trackGuid) }.map(\.trackGuid)
            send(.applyPrivateFeed(feedGuid: entry.feedGuid, outcome: outcome, downloadedTrackKeys: downloaded,
                                   trackIds: (outcome.feed?.items ?? []).map { _ in UUID().uuidString }))
        }
    }

    func loadArtists(client: MusicIndexClient, refresh: Bool = false) async {
        while loadingArtists {
            do { try await Task.sleep(for: .milliseconds(50)) }
            catch { return }
        }
        guard !Task.isCancelled else { return }
        loadingArtists = true
        defer { loadingArtists = false }
        for guid in contents.lists.missingFeedGuids {
            guard !Task.isCancelled else { return }
            // musicindex ADR 0149 R-PODSEARCH-5: a Library show reads its page in the group podcast.
            guard let group = contents.group(feedGuid: guid),
                  let page = try? await client.libraryPage(feedGuid: guid, group: group, explicitItems: .showAll),
                  !Task.isCancelled, let release = page.release else { continue }
            send(.setArtistInputs(feedGuid: guid, inputs: .init(
                releaseArtist: release.releaseArtist, releaseArtistSource: release.releaseArtistSource,
                publishers: release.publishers.map {
                    .init(publisherFeedGuid: $0.feedGuid, remoteFeedTitle: $0.remoteFeedTitle,
                          direction: "music_to_publisher", musicFeedGuid: nil,
                          remoteReleaseArtist: $0.remoteReleaseArtist, remoteReleaseArtistSource: $0.remoteReleaseArtistSource,
                          twoWayValidated: $0.twoWayValidated, roleAgreement: $0.roleAgreement,
                          publisherRel: $0.publisherRel, musicRel: $0.musicRel)
                })))
        }
        guard !Task.isCancelled else { return }
        guard let view = await client.openNodeOptions(), !Task.isCancelled else { return }
        send(.nodeOptions(options: view.options ?? MusicIndexClient.defaultNodeOptions))
        if contents.lists.needsFacts {
            send(.readArtistFacts(nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970), refresh: refresh))
        }
    }

    func batchCount(number: UInt64) -> UInt32 { model.batchCount(undo: number) }
    func batchKept(number: UInt64, laterDownloads: [String]) -> [String] {
        model.batchKept(undo: number, laterDownloads: laterDownloads)
    }

    func change(events: [LibraryEvent]) -> Bool {
        let before = contents
        guard send(events) else { return false }
        return before.releases != contents.releases || before.singleTracks != contents.singleTracks
    }

    func restore(_ before: MusicIndexFFI.LibraryView, removedTracks: Set<String>) -> Bool {
        send(libraryRestorationEvents(before: before, current: contents, removedTracks: removedTracks))
    }
}

private extension LibraryEvent {
    var isPlayTime: Bool { if case .played = self { true } else { false } }
}
#endif
