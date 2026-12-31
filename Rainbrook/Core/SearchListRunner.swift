import Foundation
import MusicIndexFFI

/// The crate list events that the platform runner sends (musicindex ADR 0125).
public protocol CrateList: Sendable {
    associatedtype Event: Sendable
    associatedtype View: Sendable
    func update(event: Event) -> [ListEffect]
    func view(language: String) -> View
    static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                         unixSecs: Int64) -> Event
    static func networkFailed(request: UInt64) -> Event
    static func clock(nowMs: UInt64, unixSecs: Int64) -> Event
    static func filter(_ filter: ListFilter) -> Event?
    static var closed: Event { get }
    static func isClosed(_ event: Event) -> Bool
    /// The load events that the list needs while the person sees an edge with no new row. The crate owns the rule.
    /// A list with no row has no edge that the person saw. A sort, a jump, a filter change or a new search gives that
    /// state first, so the list then forgets the edge of the rows before it.
    func continuations(at position: inout ListPosition) -> [Event]
}

extension CrateList {
    public func continuations(at position: inout ListPosition) -> [Event] { [] }
}

/// The edge rows from the time when the screen showed the edge.
public struct ListPosition: Sendable {
    var firstRow: String?
    var lastRow: String?
    var scope: SearchListScope?
    var ends: [SearchListScope: (lastRow: String?, rows: UInt32)] = [:]
}

public typealias SearchListRunner = ListRunner<SearchList>

/// Runs the effects of a crate list. The crate owns the list rules.
public actor ListRunner<List: CrateList> {
    public var views: AsyncStream<List.View> {
        let (stream, continuation) = AsyncStream.makeStream(of: List.View.self)
        self.continuation?.finish()
        self.continuation = continuation
        continuation.yield(list.view(language: appLanguage))
        if stopped { continuation.finish() }
        return stream
    }

    /// One signal for a group of changes from an answer, a timer or an event. It has no view, because a large view is slow
    /// to read. The first signal comes immediately. `perform` sends no signal: its caller already has the change.
    public var changes: AsyncStream<Void> {
        let (stream, signal) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        self.signal?.finish()
        self.signal = signal
        signal.yield()
        if stopped { signal.finish() }
        return stream
    }

    /// The view of the list now.
    public var view: List.View { list.view(language: appLanguage) }

    private var sceneTask: Task<Void, Never>?
    private var pageOptionsTask: Task<Void, Never>?
    /// True until the list has the options that an open event waits for. The tests wait for its end.
    var isReadingPageOptions: Bool { pageOptionsTask != nil }
    private var position = ListPosition()
    /// Changes at each open and each close of a page. An open that waited can then find a later event.
    private var pageOpening: UInt64 = 0
    private var selectionsTask: Task<Void, Never>?
    private var recentOptionsTask: Task<Void, Never>?
    private var filterTask: Task<Void, Never>?
    private var filterSource: SavedCatalogFilter?
    private var continuation: AsyncStream<List.View>.Continuation?
    private var signal: AsyncStream<Void>.Continuation?
    private var list: List
    private var stopped = false
    private let http: any MusicIndexHTTP
    let unixClock: @Sendable () -> Int64
    let clock: @Sendable () -> UInt64
    private let sleep: @Sendable (Duration) async throws -> Void
    private var operations: [UUID: Task<Void, Never>] = [:]

    public init(
        list: List, http: any MusicIndexHTTP,
        clock: @escaping @Sendable () -> UInt64 = ListRunner.nowMs,
        unixClock: @escaping @Sendable () -> Int64 = { Int64(Date().timeIntervalSince1970) },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.http = http
        self.list = list
        self.clock = clock
        self.unixClock = unixClock
        self.sleep = sleep
    }

    deinit {
        sceneTask?.cancel()
        filterTask?.cancel()
        selectionsTask?.cancel()
        recentOptionsTask?.cancel()
        pageOptionsTask?.cancel()
        for task in operations.values { task.cancel() }
        continuation?.finish()
        signal?.finish()
    }

    public nonisolated static func nowMs() -> UInt64 {
        UInt64(ProcessInfo.processInfo.systemUptime * 1_000)
    }

    /// Sends the saved filter before the first open event. Sends each subsequent filter change.
    public func bindFilter(_ source: SavedCatalogFilter) async {
        guard !stopped, filterSource !== source else { return }
        filterTask?.cancel()
        filterSource = source
        let (filter, updates) = await source.subscription()
        guard !stopped, filterSource === source else { return }
        if let event = List.filter(filter) { send(event) }
        filterTask = Task { [weak self] in
            for await filter in updates {
                guard !Task.isCancelled else { break }
                if let event = List.filter(filter) { await self?.send(event) }
            }
        }
    }

    func bindSelections(_ source: PhoneListPreferences, event: @escaping @Sendable (ListSelections) -> List.Event) async {
        guard !stopped, selectionsTask == nil else { return }
        let (selection, updates) = await source.subscription()
        guard !stopped, selectionsTask == nil else { return }
        updateSelections(event(selection))
        selectionsTask = Task { [weak self] in
            for await selection in updates {
                guard !Task.isCancelled else { break }
                await self?.updateSelections(event(selection))
            }
        }
    }

    private func updateSelections(_ event: List.Event) {
        guard !stopped else { return }
        let effects = list.update(event: event)
        if !effects.isEmpty { position = ListPosition() }
        for effect in effects { run(effect) }
        publish()
    }

    /// Makes a view only when a screen reads `views`.
    private func publish() {
        continuation?.yield(list.view(language: appLanguage))
        signal?.yield()
    }

    public func send(_ event: List.Event) {
        guard !stopped else { return }
        apply(event)
        continueAtEdges()
        publish()
        if List.isClosed(event) {
            sceneTask?.cancel()
            sceneTask = nil
            cancelOperations()
        }
    }

    /// Applies the current state of the scene and then each change, until the list closes or stops.
    func follow(_ scene: SceneActivity, paused: List.Event?,
                resumed: @escaping @Sendable (_ nowMs: UInt64, _ unixSecs: Int64) -> List.Event) async {
        guard !stopped, sceneTask == nil else { return }
        let (isActive, changes) = await scene.subscription()
        guard !stopped, sceneTask == nil else { return }
        sceneChanged(isActive: isActive, paused: paused, resumed: resumed)
        sceneTask = Task { [weak self] in
            for await isActive in changes {
                guard !Task.isCancelled else { break }
                await self?.sceneChanged(isActive: isActive, paused: paused, resumed: resumed)
            }
        }
    }

    private func sceneChanged(isActive: Bool, paused: List.Event?,
                              resumed: @Sendable (_ nowMs: UInt64, _ unixSecs: Int64) -> List.Event) {
        if isActive { send(resumed(clock(), unixClock())) }
        else if let paused { send(paused) }
    }

    /// Sends an open event before an options read ends. Known options go first, so the first track request is a group.
    /// The event `closed` stops the delivery of the options.
    private func send(_ open: List.Event, after first: [List.Event] = [], optionsOf client: MusicIndexClient?,
                      event: @escaping @Sendable (NodeOptions) -> List.Event) async {
        pageOptionsTask?.cancel()
        pageOpening &+= 1
        let opening = pageOpening
        let known = await client?.knownNodeOptions()
        guard !stopped, opening == pageOpening else { return }
        if let known { apply(event(known)) }
        for item in first { apply(item) }
        send(open)
        guard known == nil, let client else { return }
        readOptions(of: client, event: event)
    }

    /// The options read of the node waits while the app is not active. After a failed read, the list gets the
    /// default options.
    private func readOptions(of client: MusicIndexClient, event: @escaping @Sendable (NodeOptions) -> List.Event) {
        pageOptionsTask = Task {
            let view = await client.openNodeOptions()
            guard !Task.isCancelled else { return }
            pageOptionsTask = nil
            if let view { send(event(view.options ?? MusicIndexClient.defaultNodeOptions)) }
        }
    }

    private func apply(_ event: List.Event) {
        for effect in list.update(event: event) { run(effect) }
    }

    public func stop() {
        stopped = true
        sceneTask?.cancel()
        sceneTask = nil
        cancelOperations()
        filterTask?.cancel()
        selectionsTask?.cancel()
        recentOptionsTask?.cancel()
        continuation?.finish()
        signal?.finish()
    }

    public func replaceList(_ list: List) {
        cancelOperations()
        filterTask?.cancel()
        filterSource = nil
        position = ListPosition()
        self.list = list
        publish()
    }

    private func cancelOperations() {
        pageOpening &+= 1
        pageOptionsTask?.cancel()
        pageOptionsTask = nil
        for task in operations.values { task.cancel() }
        operations.removeAll()
    }

    public func perform(_ effects: [ListEffect]) {
        guard !stopped else { return }
        for effect in effects { run(effect) }
        continuation?.yield(list.view(language: appLanguage))
    }

    /// Continues the list before the screen gets the view, so a page with no visible row does not show as the end.
    private func continueAtEdges() {
        for event in list.continuations(at: &position) {
            for effect in list.update(event: event) { run(effect) }
        }
    }

    private func run(_ effect: ListEffect) {
        let token = UUID()
        switch effect {
        case .send(let request, let text, let body):
            operations[token] = Task {
                do {
                    guard let url = URL(string: text) else { throw URLError(.badURL) }
                    let response: (status: Int, retryAfter: String?, body: Data)
                    if let body { response = try await http.post(url, json: body) }
                    else { response = try await http.get(url) }
                    guard !Task.isCancelled else { return }
                    operations[token] = nil
                    send(List.response(request: request, status: UInt16(clamping: response.status),
                                   retryAfter: response.retryAfter, body: response.body, nowMs: clock(),
                                   unixSecs: unixClock()))
                } catch {
                    guard !Task.isCancelled else { return }
                    operations[token] = nil
                    send(List.networkFailed(request: request))
                }
            }
        case .wakeAt(let atMs):
            operations[token] = Task {
                let now = clock()
                do { try await sleep(.milliseconds(Int64(clamping: atMs > now ? atMs - now : 0))) }
                catch {
                    operations[token] = nil
                    return
                }
                guard !Task.isCancelled else { return }
                operations[token] = nil
                send(List.clock(nowMs: clock(), unixSecs: unixClock()))
            }
        }
    }
}

extension ListRunner where List == SearchList {
    public init(
        http: any MusicIndexHTTP, base: URL, options: SearchListOptions,
        clock: @escaping @Sendable () -> UInt64 = ListRunner.nowMs,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.init(list: SearchList(baseUrl: base.absoluteString, options: options), http: http, clock: clock, sleep: sleep)
    }

    /// The screen shows `scope`, or **All** for `nil`.
    public func show(_ scope: SearchListScope?) {
        position.scope = scope
        continueAtEdges()
        publish()
    }

    /// The last row of `view` appeared. A failed page loads again only here, because the person scrolled to it.
    public func reachedEnd(of view: SearchListScopeView) {
        position.ends[view.scope] = (lastRow: view.rows.last?.id, rows: UInt32(clamping: view.rows.count))
        send(.loadMore(scope: view.scope))
    }
}

extension ListRunner where List == RecentFeedsList {
    public func bindSelections(_ source: PhoneListPreferences) async {
        await bindSelections(source) { .lists(selections: $0) }
    }

    public func bindNodeOptions(_ client: MusicIndexClient) async {
        guard recentOptionsTask == nil, !stopped else { return }
        let opened = await client.openNodeOptions()
        let (known, changes) = await client.nodeOptionsSubscription()
        guard recentOptionsTask == nil, !stopped, !Task.isCancelled else { return }
        let initial = known.options ?? opened?.options
        if let initial { send(.nodeOptions(options: initial)) }
        recentOptionsTask = Task { [weak self] in
            var previous = initial
            for await view in changes {
                guard !Task.isCancelled else { break }
                guard let options = view.options, options != previous else { continue }
                previous = options
                await self?.send(.nodeOptions(options: options))
            }
        }
    }

    public func singlesPage(groupId: String, allCount: UInt32? = nil, language: String = appLanguage) -> SinglesPage? {
        list.singlesPage(groupId: groupId, allCount: allCount, language: language)
    }

    /// The screen keeps the runner and opens it only once. Thus a canceled task must also send the event.
    public func openReleases(_ filter: ReleaseFilter) {
        send(.open(query: SearchBrowse.releasesQuery(for: filter)))
    }

    /// Opens the releases of an artist name. The state of the scene goes first, so a page in the background sends no
    /// request (musicindex ADR 0125 R-VIEW-3 item 3). The page sends each subsequent change with `sendState(of:)`.
    public func openArtist(key: String, filter: SavedCatalogFilter, scene: SceneActivity) async {
        await bindFilter(filter)
        await sendState(of: scene)
        guard !Task.isCancelled else { return }
        send(.open(query: RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)))
    }

    public func loadMoreReleases(of view: RecentFeedsView) {
        guard !Task.isCancelled, list.view(language: appLanguage) == view else { return }
        reachedEnd(of: view)
    }

    /// A row near the end of `view` appeared. A failed page loads again only here, because the person scrolled to it.
    public func reachedEnd(of view: RecentFeedsView) {
        position.lastRow = view.rows.last?.id
        send(.loadMore)
    }
}

extension ListRunner where List == RecentTracksList {
    /// A row near the end of `view` appeared. A failed page loads again only here, because the person scrolled to it.
    public func reachedEnd(of view: RecentTracksView) {
        position.lastRow = view.rows.last?.id
        send(.loadMore)
    }
}

extension ListRunner where List == ArtistBrowseList {
    /// A row near the end of `view` appeared. A failed page loads again only here, because the person scrolled to it.
    public func reachedEnd(of view: ArtistBrowseView) {
        position.lastRow = view.rows.last?.id
        send(.loadMore)
    }

    /// A row near the start of `view` appeared. A failed page loads again only here, because the person scrolled to it.
    /// The call can wait for the actor while the earlier rows come in. Then `view` is old, and its start is not the start
    /// that the person sees, so it starts no load.
    public func reachedStart(of view: ArtistBrowseView) {
        guard view.rows.first?.id == list.view(language: appLanguage).rows.first?.id else { return }
        position.firstRow = view.rows.first?.id
        send(.loadEarlier)
    }

    /// The list no longer shows, so its edges ask for no page. A request that is open continues, and the crate continues
    /// a page with no visible row. Rainbrook for Android releases the row need of a closed list in the same way.
    public func releaseRows() {
        (position.firstRow, position.lastRow) = (nil, nil)
    }
}

extension SearchList: CrateList {
    public typealias Event = SearchListEvent
    public typealias View = SearchListView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
    public func continuations(at position: inout ListPosition) -> [Event] {
        for shown in view(language: appLanguage).scopes where shown.rows.isEmpty { position.ends[shown.scope] = nil }
        guard let scope = position.scope else { return [] }
        let end = position.ends[scope]
        return needsMore(scope: scope, lastRow: end?.lastRow, rows: end?.rows ?? 0) ? [.loadMore(scope: scope)] : []
    }
}

extension NodeOptionsRead: CrateList {
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> NodeOptionsEvent {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> NodeOptionsEvent { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> NodeOptionsEvent { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> NodeOptionsEvent? { nil }
    public static var closed: NodeOptionsEvent { .closed }
    public static func isClosed(_ event: NodeOptionsEvent) -> Bool { event == .closed }
}

extension RecentFeedsList: CrateList {
    public typealias Event = RecentFeedsEvent
    public typealias View = RecentFeedsView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
    public func continuations(at position: inout ListPosition) -> [Event] {
        if view(language: appLanguage).rows.isEmpty { position.lastRow = nil }
        return needsMore(lastRow: position.lastRow) ? [.loadMore] : []
    }
}

extension ArtistNamesList: CrateList {
    public typealias Event = ArtistNamesEvent
    public typealias View = ArtistNamesView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
}

extension ArtistBrowseList: CrateList {
    public typealias Event = ArtistBrowseEvent
    public typealias View = ArtistBrowseView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
    public func continuations(at position: inout ListPosition) -> [Event] {
        if view(language: appLanguage).rows.isEmpty { (position.firstRow, position.lastRow) = (nil, nil) }
        return (needsMore(lastRow: position.lastRow) ? [.loadMore] : [])
            + (needsEarlier(firstRow: position.firstRow) ? [.loadEarlier] : [])
    }
}

extension RecentTracksList: CrateList {
    public typealias Event = RecentTracksEvent
    public typealias View = RecentTracksView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
    public func continuations(at position: inout ListPosition) -> [Event] {
        if view(language: appLanguage).rows.isEmpty { position.lastRow = nil }
        return needsMore(lastRow: position.lastRow) ? [.loadMore] : []
    }
}

extension LiveTabList: CrateList {
    public typealias Event = LiveTabEvent
    public typealias View = LiveTabView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs, unixSecs: unixSecs) }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
}

extension SearchListRowTarget {
    public var route: BrowserRoute {
        switch self {
        case .release(let guid, let title): .release(feedGuid: guid, title: title)
        case .track(let feedGuid, let trackGuid, let title): .release(feedGuid: feedGuid, title: title, trackGuid: trackGuid)
        case .playlist(let guid, let title): .playlist(feedGuid: guid, title: title)
        case .curator(let guid, let name): .curator(feedGuid: guid, name: name)
        case .artistPublisher(let guid, let name): .artistPublisher(feedGuid: guid, name: name)
        case .artistName(let key, let name): .artistName(key: key, name: name)
        case .search(let query): .search(query: query)
        case .show, .episode: .podcast(target: self)
        }
    }
}

extension SearchListRow {
    public var trackGuid: String? { entity == .track ? entityId : nil }
}

extension SearchListScope {
    /// The crate gives the word of each scope (musicindex ADR 0158 R-AGREED-3 item 7).
    public var title: String { searchScopeTitle(scope: self, language: appLanguage) }
}

extension SearchListView {
    /// The states that **All** shows. musicindex ADR 0149: a failure of the scope Podcasts shows in that scope only.
    public var allStates: [ListState] {
        scopes.compactMap { shown in
            if shown.scope == .podcasts, case .failed = shown.state { return nil }
            return shown.state
        }
    }

    /// True when **All** has no row in a section.
    public var allIsEmpty: Bool {
        all.releases.isEmpty && all.tracks.isEmpty && all.publishers.isEmpty && (all.podcasts ?? []).isEmpty
    }
}

extension SearchListScopeView {
    public var countText: String? {
        guard !rows.isEmpty || !hasMore else { return nil }
        let count = rows.count.formatted(.number.locale(appLocale))
        return hasMore ? "\(count)+" : count
    }

    public var countLabel: String {
        guard countText != nil else { return scope.title }
        return Self.countLabel(title: scope.title, count: rows.count, hasMore: hasMore)
    }

    /// The VoiceOver name of a scope tab.
    public static func countLabel(title: String, count: Int, hasMore: Bool) -> String {
        if hasMore {
            return appText("%2$@, %1$lld or more results", count: count, title)
        }
        return appText("%2$@, %1$lld results", count: count, title)
    }
}

extension FeedPage: CrateList {
    public typealias Event = FeedPageEvent
    public typealias View = FeedPageView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs, unixSecs: unixSecs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs, unixSecs: unixSecs) }
    public static func filter(_ filter: ListFilter) -> Event? { nil }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
}

extension ListRunner where List == TrackInformation {
    /// Opens the sheet before an options read ends. The songs of an episode then use the group request of the node.
    public func openInformation(_ subject: TrackInformationSubject, client: MusicIndexClient) async {
        await send(subject.open, optionsOf: client) { .nodeOptions(options: $0) }
    }
}

extension TrackInformation: CrateList {
    public typealias Event = TrackInformationEvent
    public typealias View = TrackInformationView
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .clock(nowMs: nowMs) }
    public static func filter(_ filter: ListFilter) -> Event? { nil }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
}

public struct PageExplicitItems: Sendable {
    public let show: Bool
    public let saved: SavedItems

    public init(show: Bool, saved: SavedItems) {
        self.show = show
        self.saved = saved
    }

    public static let showAll = Self(show: true, saved: SavedItems(feedGuids: [], tracks: [:]))
}

extension ListRunner where List == FeedPage {
    /// Opens the page before an options read ends.
    public func openPage(kind: FeedPageKind, feedGuid: String, trackGuid: String? = nil, group: MediumGroup,
                         explicitItems: PageExplicitItems, client: MusicIndexClient?) async {
        await openPage(.open(kind: kind, feedGuid: feedGuid, trackGuid: trackGuid, group: group), explicitItems: explicitItems, client: client)
    }

    /// Opens the page of an open event. A track open reads no options.
    public func openPage(_ open: FeedPageEvent, explicitItems: PageExplicitItems, client: MusicIndexClient?) async {
        var client = client
        if case .open(_, _, let trackGuid, _) = open, trackGuid != nil { client = nil }
        await send(open, after: [.explicitItems(show: explicitItems.show, saved: explicitItems.saved)],
                   optionsOf: client) { .nodeOptions(options: $0) }
    }

    /// Reads the page until the task ends, and gives each view. No request goes while the app is not active.
    /// Each change of the saved items goes to the open page (musicindex ADR 0164 R-EXPLICIT-3 item 5).
    public func follow(kind: FeedPageKind, feedGuid: String, trackGuid: String? = nil, group: MediumGroup,
                       showExplicit: Bool, savedItems: ValueUpdates<SavedItems>, client: MusicIndexClient?,
                       scene: SceneActivity, preferences: PhoneListPreferences? = nil,
                       receive: @MainActor (FeedPageView) -> Void) async {
        let updates = views
        let (saved, savedChanges) = await savedItems.subscription()
        await sendState(of: scene)
        if let preferences { await bindSelections(preferences) { .lists(selections: $0) } }
        await openPage(kind: kind, feedGuid: feedGuid, trackGuid: trackGuid, group: group,
                       explicitItems: PageExplicitItems(show: showExplicit, saved: saved), client: client)
        let savedTask = Task {
            for await saved in savedChanges { send(.explicitItems(show: showExplicit, saved: saved)) }
        }
        defer { savedTask.cancel() }
        await withCancellationOffActor {
            for await view in updates {
                guard !Task.isCancelled else { break }
                await receive(view)
            }
        } onCancel: {
            Task { await self.send(.closed) }
        }
        send(.closed)
    }

    /// A failed page sends its failed request again. Each other state starts a full read.
    public nonisolated static func refreshEvents(state: ListState, kind: FeedPageKind, feedGuid: String,
                                                trackGuid: String? = nil, group: MediumGroup) -> [FeedPageEvent] {
        let open = FeedPageEvent.open(kind: kind, feedGuid: feedGuid, trackGuid: trackGuid, group: group)
        if case .failed = state { return [open] }
        return [.closed, open]
    }

    /// Reads the page until each track request ends. With a track GUID, the model reads only that track, and the
    /// view holds only its row. The view has no rows when no entry has the GUID.
    public func resolved(kind: FeedPageKind, feedGuid: String, trackGuid: String? = nil, group: MediumGroup,
                         explicitItems: PageExplicitItems, client: MusicIndexClient? = nil) async throws -> FeedPageView {
        try await resolved(open: .open(kind: kind, feedGuid: feedGuid, trackGuid: trackGuid, group: group), explicitItems: explicitItems, client: client)
    }

    /// Reads the page of an open event until each track request ends. A failed page gives `UnplayableRelease`.
    public func resolved(open: FeedPageEvent, explicitItems: PageExplicitItems, client: MusicIndexClient? = nil) async throws -> FeedPageView {
        let updates = views
        if let client { await follow(await client.sceneActivity()) }
        await openPage(open, explicitItems: explicitItems, client: client)
        defer { send(.closed) }
        for await view in updates {
            try Task.checkCancellation()
            if case .failed = view.state { throw LibraryAddError.UnplayableRelease }
            if view.header != nil && view.state == .idle && !view.rows.contains(where: \.pending) {
                return view
            }
        }
        throw CancellationError()
    }
}

extension QueueItem {
    public init?(_ item: FeedPageItem) {
        guard Self.accepts(item) else { return nil }
        self = queueItem(item: item, id: UUID().uuidString)
    }

    /// The player needs a URL, and Swift can refuse an audio URL that the crate accepts.
    static func accepts(_ item: FeedPageItem) -> Bool { URL(string: item.audioUrl) != nil }

    public var feedPageItem: FeedPageItem {
        FeedPageItem(isExplicit: isExplicit, group: group, feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                     imageUrl: imageUrl, audioUrl: audioUrl, candidates: candidates, versions: versions,
                     durationSecs: durationSeconds.map(Int64.init))
    }

    /// Add to Library of a queued item reads its page in the group of the item (musicindex ADR 0149 R-PODSEARCH-5).
    public var libraryAdd: LibraryAddTarget {
        .track(feedGuid: feedGuid, trackGuid: trackGuid, group: group)
    }
}

extension FeedPageView {
    public func queue(startingAt rowID: UInt64? = nil) -> (items: [QueueItem], start: Int)? {
        rows.queue(startingAt: rowID)
    }

    public var items: [QueueItem] { queue()?.items ?? [] }
}

extension [FeedPageRow] {
    /// The queue of the page from the crate, which starts at the row or at the first playable row. A row with an item
    /// that the player refuses goes to the crate with no item, so the start position stays correct. Nil when no row
    /// can play, or when the selected row cannot play.
    public func queue(startingAt rowID: UInt64? = nil) -> (items: [QueueItem], start: Int)? {
        let playable = map { row in
            var row = row
            if let item = row.item, !QueueItem.accepts(item) { row.item = nil }
            return row
        }
        guard let queue = pageQueue(rows: playable, rowId: rowID) else { return nil }
        return (queue.items.compactMap(QueueItem.init), Int(queue.start))
    }
}

extension ListState {
    /// The reason of a failed read, or nil in each other state. The error row of a page shows it with **Try Again**
    /// (ADR 0058 item 129).
    public var failureText: String? {
        if case .failed(let text, _) = self { return text }
        return nil
    }
}

extension FeedPageRow {
    /// A failed page has no open request, so its pending rows show no loading sign.
    public func showsLoading(state: ListState) -> Bool {
        if case .failed = state { return false }
        return pending
    }
}

/// The text of a page track row. musicindex ADR 0122 R-CLIENT-3 item 3: a fallback text has the muted color.
public struct FeedPageRowText: Equatable, Sendable {
    public let title: String
    public let titleIsMuted: Bool
    /// A public playlist row shows the credit line. A release row shows no credit line.
    public let subtitle: String
    /// The publish date of an episode on its show page. A music track has none.
    public let date: String?
    /// musicindex ADR 0141 R-TRACKROW-4: a release shows the tracks of one release, and a public playlist shows tracks
    /// from many releases.
    public let layout: TrackRowLayout

    public init(row: FeedPageRow, kind: FeedPageKind, locale: Locale = appLocale, timeZone: TimeZone = .current) {
        title = row.title
        layout = kind == .release ? .oneRelease : .manyReleases
        titleIsMuted = row.titleIsFallback
        let artist = kind == .publicPlaylist ? row.artist : nil
        subtitle = artist ?? ""
        date = kind == .release
            ? row.item.flatMap { EpisodeRowText.date(group: $0.group, pubDate: $0.pubDate, locale: locale, timeZone: timeZone) }
            : nil
    }
}

/// Runs Library I/O through the same transport and timer code as the other lists.
public struct LibraryIO: CrateList {
    public typealias Event = LibraryEvent
    public typealias View = MusicIndexFFI.LibraryView
    public let model: MusicIndexFFI.LibraryModel
    private let save: @Sendable (LibraryEffect) throws -> Void
    private let download: @Sendable ([LibraryTrack]) -> Void
    private let failed: @Sendable (any Error) -> Void
    /// The list runner and the main actor use one model. Without the lock, the older file can replace the newer one.
    private let lock = NSLock()

    public init(model: MusicIndexFFI.LibraryModel,
                save: @escaping @Sendable (LibraryEffect) throws -> Void,
                download: @escaping @Sendable ([LibraryTrack]) -> Void = { _ in },
                failed: @escaping @Sendable (any Error) -> Void = { _ in }) {
        self.model = model
        self.save = save
        self.download = download
        self.failed = failed
    }

    public func apply(_ event: Event) throws -> [ListEffect] { try apply([event]) }

    public func apply(_ events: [Event]) throws -> [ListEffect] { try lock.withLock { try applyAll(events) } }

    private func applyAll(_ events: [Event]) throws -> [ListEffect] {
        var transport: [ListEffect] = []
        var libraryBytes: Data?
        var followBytes: Data?
        var downloadBatches: [[LibraryTrack]] = []
        for event in events {
            for effect in try model.update(event: event) {
                switch effect {
                case .send(let request, let url): transport.append(.send(request: request, url: url, body: nil))
                case .wakeAt(let at): transport.append(.wakeAt(atMs: at))
                case .saveLibrary(let bytes): libraryBytes = bytes
                case .saveFollows(let bytes): followBytes = bytes
                case .download(let tracks): downloadBatches.append(tracks)
                }
            }
        }
        if let libraryBytes { try save(.saveLibrary(json: libraryBytes)) }
        if let followBytes { try save(.saveFollows(json: followBytes)) }
        for tracks in downloadBatches { download(tracks) }
        return transport
    }
    public func update(event: Event) -> [ListEffect] {
        do { return try apply(event) }
        catch { failed(error); return [] }
    }
    public func view(language: String) -> View { model.view(language: language) }
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event {
        let date = Date(timeIntervalSince1970: Double(unixSecs))
        let dayStart = Calendar.current.startOfDay(for: date)
        return .clock(nowMs: nowMs, unixSecs: unixSecs, dayStartSecs: Int64(dayStart.timeIntervalSince1970))
    }
    public static func filter(_ filter: ListFilter) -> Event? { .filter(filter: filter) }
    public static var closed: Event { .closed }
    public static func isClosed(_ event: Event) -> Bool { if case .closed = event { true } else { false } }
}

/// Runs station requests through the existing list transport (ADR 0058).
/// Only ListRunner accesses this adapter after initialization.
public final class StationIO: CrateList, @unchecked Sendable {
    public typealias Event = StationEvent
    public struct View: Sendable {
        public let stations: StationListView
        public let revision: UInt64
        public let result: StationResult?
    }
    private var model: MusicIndexFFI.StationList
    private let store: StationStore
    private var result: StationResult?
    private var revision: UInt64 = 0

    public init(model: MusicIndexFFI.StationList, store: StationStore) {
        self.model = model
        self.store = store
    }
    fileprivate func changeBase(_ base: URL) {
        model = store.read(baseURL: base)
        result = nil
        revision &+= 1
    }

    public func update(event: Event) -> [ListEffect] {
        let result = model.update(event: event)
        if result.changed { store.save(model) }
        self.result = result
        revision &+= 1
        return result.effects
    }
    public func view(language: String) -> View { View(stations: model.view(language: language), revision: revision, result: result) }
    public static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                                unixSecs: Int64) -> Event {
        .response(request: request, status: status, retryAfter: retryAfter, body: body, nowMs: nowMs)
    }
    public static func networkFailed(request: UInt64) -> Event { .networkFailed(request: request) }
    public static func clock(nowMs: UInt64, unixSecs: Int64) -> Event {
        .clock(nowMs: nowMs, unixSecs: unixSecs)
    }
    public static func filter(_ filter: ListFilter) -> Event? { nil }
    public static var closed: Event { .close }
    public static func isClosed(_ event: Event) -> Bool { event == .close }
}

extension ListRunner where List == StationIO {
    public func changeStationBase(_ base: URL) -> StationIO.View {
        cancelOperations()
        list.changeBase(base)
        let view = list.view(language: appLanguage)
        continuation?.yield(view)
        return view
    }

    public func stationSend(_ event: StationEvent) -> StationIO.View {
        send(event)
        return list.view(language: appLanguage)
    }
}

/// Sends the commands of the station list in the order of the calls. A command takes its place at the call, not when a
/// task runs. Else a late Close can end the reads of a list that opened again (musicindex ADR 0140 R-STATION-2).
@MainActor
public final class StationCommands {
    private let runner: ListRunner<StationIO>
    private var last: Task<StationIO.View, Never>?

    public init(runner: ListRunner<StationIO>) { self.runner = runner }

    public func send(_ event: StationEvent) -> Task<StationIO.View, Never> { add { await $0.stationSend(event) } }

    public func changeBase(_ base: URL) -> Task<StationIO.View, Never> { add { await $0.changeStationBase(base) } }

    private func add(_ command: @escaping @Sendable (ListRunner<StationIO>) async -> StationIO.View)
        -> Task<StationIO.View, Never> {
        let task = Task { [last, runner] in
            _ = await last?.value
            return await command(runner)
        }
        last = task
        return task
    }
}

extension MusicIndexClient {
    public func loadArtistReleases(_ feedGuids: [String], explicitItems: PageExplicitItems) async -> [ArtistRelease] {
        var releases: [ArtistRelease] = []
        for guid in feedGuids {
            guard !Task.isCancelled else { break }
            let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
            if let view = try? await runner.resolved(kind: .release, feedGuid: guid, group: .music,
                                                      explicitItems: explicitItems, client: self) {
                releases.append(ArtistRelease(releaseDate: view.release?.releaseDate, items: view.rows.compactMap(\.item)))
            }
        }
        return releases
    }

    public func singlesCount(for target: SearchListRowTarget, filter: ListFilter,
                             explicitItems: PageExplicitItems) async -> UInt32? {
        switch target {
        case .artistPublisher(let guid, _):
            let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
            let page = try? await runner.resolved(kind: .artistPublisher, feedGuid: guid, group: .music,
                                                   explicitItems: explicitItems, client: self)
            return page?.works?.sections.first { $0.kind == .singles }?.count
        case .artistName(let key, _):
            // A node without this list ignores the artist key and gives the releases of each artist (ADR 0050 item 19).
            guard await openNodeOptions()?.options?.artistNewest == true else { return nil }
            let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
            await runner.follow(await sceneActivity())
            await runner.send(.filter(filter: filter))
            await runner.send(.open(query: RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)))
            let updates = await runner.views
            var count: UInt32?
            for await view in updates {
                if Task.isCancelled { break }
                if view.state == .loading { continue }
                if case .paused = view.state { continue }
                if case .failed = view.state { break }
                count = view.sections.first { $0.kind == .singles }?.count
                break
            }
            await runner.send(.closed)
            return count
        default:
            return nil
        }
    }
}
