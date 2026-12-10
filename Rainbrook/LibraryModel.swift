#if os(iOS)
import Foundation
import Combine
import MusicIndexFFI
import RainbrookCore

@MainActor
final class LibraryModel: ObservableObject {
    @Published private(set) var contents: MusicIndexFFI.LibraryView {
        didSet { updateMembership() }
    }
    private var feedGuids: Set<String> = []
    private var trackGuids: Set<String> = []
    @Published private(set) var error: String?
    private let model: MusicIndexFFI.LibraryModel
    private let io: LibraryIO
    let runner: ListRunner<LibraryIO>
    private let libraryStore: JSONFileStore<Data>
    private let followStore: FollowFileStore
    private let privateFeeds: PrivateFeedFetcher
    private var refreshingPrivateFeeds = false
    private var loadingArtists = false
    private var loaded = false
    private var observation: Task<Void, Never>?
    private var effects: Task<Void, Never>?
    private var transport: Task<Void, Never>?

    init(client: MusicIndexClient, privateFeedHTTP: any PrivateFeedHTTP = URLSessionPrivateFeedHTTP()) {
        privateFeeds = PrivateFeedFetcher(http: privateFeedHTTP)
        let store = JSONFileStore<Data>.standard(name: "library.json", empty: Data())
        libraryStore = store
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let follows = FollowFileStore(fileURL: folder.appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent("follows.json"))
        followStore = follows
        model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: client.base.absoluteString)
        _ = try? model.update(event: .load(library: store.readBytes(), follows: follows.readBytes()))
        let initial = model.view()
        contents = initial
        feedGuids = Set(initial.releases.map(\.feedGuid))
        trackGuids = Set(initial.allTracks.map(\.trackGuid))
        io = LibraryIO(model: model, save: { effect in
            switch effect {
            case .saveLibrary(let bytes): try store.writeBytes(bytes)
            case .saveFollows(let bytes): follows.saveBytes(bytes)
            default: break
            }
        })
        runner = ListRunner(list: io, http: client.http)
    }

    func load() async {
        guard !loaded else { return }
        loaded = true
        let runner = runner
        observation = Task { [weak self] in
            for await _ in await runner.views {
                guard !Task.isCancelled, let self else { break }
                self.contents = self.model.view()
            }
        }
        let source = SavedCatalogFilter.shared
        effects = Task { [weak self] in
            let (filter, updates) = source.subscription()
            self?.send(.filter(filter: filter))
            for await filter in updates {
                guard !Task.isCancelled else { break }
                self?.send(.filter(filter: filter))
            }
        }
    }

    deinit { observation?.cancel(); effects?.cancel() }

    private func updateMembership() {
        feedGuids = Set(contents.releases.map(\.feedGuid))
        trackGuids = Set(contents.allTracks.map(\.trackGuid))
    }

    func contains(feedGuid: String) -> Bool { feedGuids.contains(feedGuid) }
    func contains(trackGuid: String) -> Bool { trackGuids.contains(trackGuid) }
    func contains(_ follow: Follow) -> Bool { model.isFollowed(kind: follow.kind, key: follow.key) }

    @discardableResult
    func send(_ event: LibraryEvent) -> Bool { send([event]) }

    @discardableResult
    private func send(_ events: [LibraryEvent]) -> Bool {
        do {
            let work = try io.apply(events)
            contents = model.view()
            error = nil
            let previous = transport
            transport = Task {
                await previous?.value
                await runner.perform(work)
            }
            return true
        } catch {
            _ = try? model.update(event: .load(library: libraryStore.readBytes(), follows: followStore.readBytes()))
            contents = model.view()
            self.error = "The Library could not be saved. Try again."
            return false
        }
    }

    func addPrivateFeed(url: String) async throws -> ActionMessage? {
        let outcome = try await privateFeeds.add(url: url, now: Date())
        try Task.checkCancellation()
        guard let feed = outcome.feed else { throw PrivateFeedFetchError.unreadable }
        let release = LibraryRelease(privateFeed: feed, source: outcome.source)
        let message = change(titles: [release.title], unit: .release, anchorID: release.id, removing: false,
                             events: [.addRelease(release: release)])
        if message == nil { throw CocoaError(.fileWriteUnknown) }
        return message
    }

    func refreshPrivateFeeds() async {
        guard !refreshingPrivateFeeds else { return }
        refreshingPrivateFeeds = true
        defer { refreshingPrivateFeeds = false }
        for release in contents.releases where release.isPrivate {
            guard !Task.isCancelled, case .privateFeed(let source) = release.librarySource else { continue }
            let outcome = await privateFeeds.refresh(source: source, now: Date())
            guard !Task.isCancelled, contents.releases.contains(release) else { continue }
            let downloaded = Set(contents.allTracks.filter { DownloadModel.shared.hasDownload($0.trackGuid) }.map(\.trackGuid))
            let refreshed = release.applying(outcome, downloadedTrackKeys: downloaded)
            if refreshed != release {
                let removed = Set(release.tracks.map(\.trackGuid)).subtracting(refreshed.tracks.map(\.trackGuid))
                let singles = contents.singleTracks.filter { removed.contains($0.trackGuid) }
                send([.addRelease(release: refreshed)] + singles.map { .removeTrack(trackGuid: $0.trackGuid) })
            }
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
            guard let page = try? await client.libraryPage(feedGuid: guid),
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
        let options = await client.readNodeOptions(now: ProcessInfo.processInfo.systemUptime)
        guard !Task.isCancelled else { return }
        send(.nodeOptions(options: options))
        if contents.lists.needsFacts {
            send(.readArtistFacts(nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970), refresh: refresh))
        }
    }

    func change(titles: [String], unit: ActionUnit, anchorID: String?, removing: Bool,
                events: [LibraryEvent]) -> ActionMessage? {
        let before = contents
        guard send(events) else { return nil }
        guard before.releases != contents.releases || before.singleTracks != contents.singleTracks else { return nil }
        let name = ActionMessageText.name(titles: titles, unit: unit)
        let text = removing ? ActionMessageText.removedFromLibrary(name) : ActionMessageText.addedToLibrary(name)
        return ActionMessage(anchorID: anchorID, text: text, undo: .library(before: before))
    }

    func restore(_ before: MusicIndexFFI.LibraryView) {
        var events: [LibraryEvent] = contents.releases.map { .removeRelease(feedGuid: $0.feedGuid) }
        events += contents.singleTracks.map { .removeTrack(trackGuid: $0.trackGuid) }
        events += before.releases.map { .addRelease(release: $0) }
        events += before.singleTracks.map { .addTrack(track: $0) }
        send(events)
    }
}
#endif
