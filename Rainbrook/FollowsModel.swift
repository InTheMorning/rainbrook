#if os(iOS)
import Foundation
import Combine
import OSLog
import MusicIndexFFI
import RainbrookCore

@MainActor
final class FollowsModel: ObservableObject {
    private static let log = Logger(subsystem: "org.musicindex.rainbrook", category: "musicindex")
    var list: [Follow] { library.contents.follows }
    @Published private(set) var isLoaded = false
    @Published private(set) var liveTab: LiveTabView
    @Published private(set) var indexBase: URL
    let nodeSettings: NodeSettingsModel
    let liveRunner: ListRunner<LiveTabList>
    let client: MusicIndexClient
    let library: LibraryModel
    private var observation: AnyCancellable?
    private var lastReadFollows: [Follow]?
    private var lastReadFilter: ListFilter?

    init() {
        #if DEBUG
        let argument = UserDefaults.standard.string(forKey: MusicIndexClient.baseArgumentKey)
        let choice = MusicIndexClient.base(argument: argument, debugBuild: true)
        let debugBase = argument != nil && choice.rejected == nil ? choice.base : nil
        if choice.rejected != nil {
            Self.log.error("The index launch argument is not valid. The app uses the node settings.")
        }
        // The UI tests get fixed search answers and podcast pages (musicindex ADR 0149).
        let arguments = ProcessInfo.processInfo.arguments
        let http: any MusicIndexHTTP = UITestLaunchData.isRequested(arguments)
            ? UITestIndexHTTP(noPodcasts: arguments.contains(UITestLaunchData.noPodcastsArgument),
                              browseReleases: arguments.contains(UITestLaunchData.browseReleasesArgument),
                              artistDownloads: arguments.contains(UITestLaunchData.artistDownloadsArgument),
                              newItems: arguments.contains(UITestLaunchData.newItemsArgument),
                              animatedCover: arguments.contains(UITestLaunchData.animatedCoverArgument)
                                  || arguments.contains(UITestLaunchData.animatedCopyArgument))
            : BrowserHTTP()
        #else
        let debugBase: URL? = nil
        let http: any MusicIndexHTTP = BrowserHTTP()
        #endif
        let nodeSettings = NodeSettingsModel(http: http, debugIndexBase: debugBase)
        self.nodeSettings = nodeSettings
        nodeSettings.applyImageCache = ArtworkLoader.shared.setImageCache
        nodeSettings.applyImageCache(nodeSettings.services.imageCache)
        indexBase = nodeSettings.indexBase
        let client = MusicIndexClient(http: http, base: nodeSettings.indexBase)
        self.client = client
        let live = LiveTabList(baseUrl: client.base.absoluteString)
        liveTab = live.view()
        liveRunner = ListRunner(list: live, http: client.http)
        library = LibraryModel(client: client)
        nodeSettings.applyIndexBase = { [weak self] base in
            await self?.changeBase(base)
        }
        observation = library.$contents.sink { [weak self] contents in
            guard let self else { return }
            objectWillChange.send()
            if contents.followedFeeds != liveFeeds {
                Task { await sendLiveFollows() }
            }
        }
    }

    private func changeBase(_ base: URL) async {
        await client.setBase(base)
        await library.changeBase(client: client)
        await StationsModel.shared.changeBase(base)
        await liveRunner.replaceList(LiveTabList(baseUrl: base.absoluteString))
        lastReadFollows = nil
        indexBase = base
        await readFollowedFeeds()
    }

    func load() async {
        await library.load()
        isLoaded = true
    }

    /// Sends the followed read (musicindex ADR 0155 R-NEW-8 item 4). The crate stops a read within 15 minutes. A
    /// changed follow list or saved filter asks for a refresh, so that the Live tab shows the feeds of a new follow.
    func readFollowedFeeds() async {
        await load()
        let filter = SavedCatalogFilter.shared.filter
        let refresh = lastReadFollows.map { $0 != list || lastReadFilter != filter } ?? false
        lastReadFollows = list
        lastReadFilter = filter
        let nowMs = SearchListRunner.nowMs()
        let unixSecs = Int64(Date().timeIntervalSince1970)
        library.send(LibraryIO.clock(nowMs: nowMs, unixSecs: unixSecs))
        library.send(.readFollowedFeeds(nowMs: nowMs, unixSecs: unixSecs, refresh: refresh))
    }

    private var liveFeeds: [String] { library.contents.followedFeeds }

    /// The scene phase of the Live tab. `openLive` reads it after the node options, because the scene can become
    /// active during that read. A value that the view gave before the read can then pause the runner with no resume.
    var liveSceneIsActive = false

    func openLive() async {
        _ = await client.readNodeOptions(now: ProcessInfo.processInfo.systemUptime)
        guard !Task.isCancelled else { return }
        await liveRunner.bindFilter(SavedCatalogFilter.shared)
        if !liveSceneIsActive { await liveRunner.send(.appPaused) }
        else {
            await liveRunner.send(.appResumed(nowMs: SearchListRunner.nowMs(),
                                              unixSecs: Int64(Date().timeIntervalSince1970)))
        }
        if let event = ListPreferences().liveSegmentEvent(
            nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)
        ) {
            await liveRunner.send(event)
        }
        await liveRunner.send(.open(feeds: liveFeeds,
                                    nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)))
        await refreshLiveStations()
    }

    func selectLiveSegment(_ segment: LiveSegment) async {
        ListPreferences().setLiveSegment(segment)
        await liveRunner.send(.segment(segment: segment, nowMs: SearchListRunner.nowMs(),
                                       unixSecs: Int64(Date().timeIntervalSince1970)))
    }

    func refreshLiveStations() async {
        await liveRunner.send(.stations(feedGuids: StationsModel.shared.view.feedGuids))
    }

    private func sendLiveFollows() async {
        await liveRunner.send(.follows(feeds: liveFeeds,
                                       nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)))
    }

    func receiveLive(_ view: LiveTabView) { liveTab = view }

    func contains(_ follow: Follow) -> Bool { library.contains(follow) }

    func liveRows(for follow: Follow) -> [LiveTabRow] {
        guard contains(follow), let feeds = library.contents.followedFeedsByFollow.first(where: {
            $0.kind == follow.kind && $0.key == follow.key
        })?.feedGuids else { return [] }
        let guids = Set(feeds)
        return (liveTab.liveNow + liveTab.startingSoon).filter { guids.contains($0.feedGuid) }
    }

    func toggle(_ follow: Follow) {
        guard isLoaded else { return }
        if contains(follow) { library.send(.unfollow(kind: follow.kind, key: follow.key)) }
        else { library.send(.follow(follow: follow)) }
    }

}

private struct BrowserHTTP: MusicIndexHTTP {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        try await answer(URLRequest(url: url))
    }

    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        try await answer(musicIndexPOSTRequest(url, json: json))
    }

    private func answer(_ request: URLRequest) async throws -> (status: Int, retryAfter: String?, body: Data) {
        let (body, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (response.statusCode, response.value(forHTTPHeaderField: "Retry-After"), body)
    }
}
#endif
