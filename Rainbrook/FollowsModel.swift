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
    @Published private(set) var indexBase: URL
    let nodeSettings: NodeSettingsModel
    let live: LiveTabModel
    /// **My Stations** for the Live section of the artist pages (ADR 0058 item 34). The crate reads only the selected
    /// segment, and the Live tab can show a different one. So the pages have their own list.
    private let artistLive: LiveTabModel
    private var artistLiveRun = 0
    var liveTab: LiveTabView { live.view }
    var liveRunner: ListRunner<LiveTabList> { live.runner }
    let client: MusicIndexClient
    let library: LibraryModel
    private var observation: AnyCancellable?
    private var lastReadFollows: [Follow]?
    private var lastReadFilter: ListFilter?

    init() {
        #if DEBUG
        let argument = UserDefaults.standard.string(forKey: MusicIndexClient.baseArgumentKey)
        let choice = MusicIndexClient.base(argument: argument, debugBuild: true)
        let arguments = ProcessInfo.processInfo.arguments
        let liveReminders = arguments.contains(UITestLaunchData.liveRemindersArgument)
        let debugBase = !liveReminders && argument != nil && choice.rejected == nil ? choice.base : nil
        if choice.rejected != nil {
            Self.log.error("The index launch argument is not valid. The app uses the node settings.")
        }
        // The UI tests get fixed search answers and podcast pages (musicindex ADR 0149).
        let http: any MusicIndexHTTP = UITestLaunchData.isRequested(arguments)
            ? UITestIndexHTTP(noPodcasts: arguments.contains(UITestLaunchData.noPodcastsArgument),
                              browseReleases: arguments.contains(UITestLaunchData.browseReleasesArgument),
                              artistDownloads: arguments.contains(UITestLaunchData.artistDownloadsArgument),
                              newItems: arguments.contains(UITestLaunchData.newItemsArgument),
                              animatedCover: arguments.contains(UITestLaunchData.animatedCoverArgument)
                                  || arguments.contains(UITestLaunchData.animatedCopyArgument),
                              singles: arguments.contains(UITestLaunchData.singlesArgument),
                              explicitTrack: arguments.contains(UITestLaunchData.explicitTrackArgument),
                              liveReminders: liveReminders)
            : BrowserHTTP()
        let privateFeedHTTP: any PrivateFeedHTTP = arguments.contains(UITestLaunchData.privateFeedUpdateArgument)
            ? UITestPrivateFeedHTTP() : URLSessionPrivateFeedHTTP()
        #else
        let debugBase: URL? = nil
        let http: any MusicIndexHTTP = BrowserHTTP()
        let privateFeedHTTP: any PrivateFeedHTTP = URLSessionPrivateFeedHTTP()
        #endif
        let nodeSettings = NodeSettingsModel(http: http, debugIndexBase: debugBase)
        self.nodeSettings = nodeSettings
        nodeSettings.applyImageCache = ArtworkLoader.shared.setImageCache
        nodeSettings.applyImageCache(nodeSettings.services.imageCache)
        indexBase = nodeSettings.indexBase
        let client = MusicIndexClient(http: http, base: nodeSettings.indexBase)
        self.client = client
        live = LiveTabModel(client: client, http: client.http, base: client.base)
        artistLive = LiveTabModel(client: client, http: client.http, base: client.base, fixedSegment: .myStations)
        library = LibraryModel(client: client, privateFeedHTTP: privateFeedHTTP)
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
        for model in [live, artistLive] {
            await model.runner.replaceList(LiveTabList(baseUrl: base.absoluteString))
        }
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
        library.send([LibraryIO.clock(nowMs: nowMs, unixSecs: unixSecs),
                      .readFollowedFeeds(nowMs: nowMs, unixSecs: unixSecs, refresh: refresh)])
    }

    private var liveFeeds: [String] { library.contents.followedFeeds }

    /// Shows the Live tab until the task stops.
    func runLive(received: @MainActor (LiveTabView) -> Void) async {
        await live.run(feeds: { [weak self] in self?.liveFeeds ?? [] },
                       stationFeeds: { StationsModel.shared.view.feedGuids }, received: received)
    }

    /// Loads the rows of `liveRows(for:)` until the task of the artist page stops.
    func runArtistLive() async {
        artistLiveRun += 1
        let run = artistLiveRun
        await readFollowedFeeds()
        await artistLive.run(feeds: { [weak self] in self?.liveFeeds ?? [] },
                             stationFeeds: { StationsModel.shared.view.feedGuids }, received: { _ in })
        // A page that opened later uses the same list.
        if run == artistLiveRun { await artistLive.runner.send(.closed) }
    }

    func sendArtistLiveState() async { await artistLive.runner.sendState(of: .shared) }

    func refreshLiveStations() async {
        await liveRunner.send(.stations(feedGuids: StationsModel.shared.view.feedGuids))
    }

    private func sendLiveFollows() async {
        for model in [live, artistLive] {
            await model.runner.send(.follows(feeds: liveFeeds, nowMs: SearchListRunner.nowMs(),
                                             unixSecs: Int64(Date().timeIntervalSince1970)))
        }
    }

    func contains(_ follow: Follow) -> Bool { library.contains(follow) }

    func liveRows(for follow: Follow) -> [LiveTabRow] { library.liveRows(follow: follow, liveTab: artistLive.view) }

    func toggle(_ follow: Follow) {
        guard isLoaded else { return }
        if contains(follow) { library.send(.unfollow(kind: follow.kind, key: follow.key)) }
        else { library.send(.follow(follow: follow)) }
    }

}

private struct BrowserHTTP: MusicIndexHTTP {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        try await answer(musicIndexGETRequest(url))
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
