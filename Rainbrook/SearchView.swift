#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

@MainActor
struct SearchView: View {
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    init(player: RadioPlayer, initialQuery: String = "") {
        self.player = player
        _text = State(initialValue: initialQuery)
    }

    @State private var text: String
    @FocusState private var fieldFocused: Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var scope: SearchListScope?
    @State private var runner: SearchListRunner?
    @State private var search: SearchListView?
    @State private var options: SearchListOptions?
    @State private var typingDelay = false
    @State private var openedText: String?
    @State private var submission = 0
    @State private var immediateRequest: Request?
    @State private var cursorRevision = 0
    @State private var cursorSelection: Range<Int>?
    /// A text with a selected placeholder runs no search (musicindex ADR 0118 R-QUERY-11 item 3).
    @State private var placeholderText: String?
    @State private var browse = SearchBrowse()
    /// ADR 0050 item 9: the **Releases** browse tab shares the stored view of the Library **Releases**.
    @AppStorage(ListPreferences.viewKey(for: .releases)) private var releasesView = ListID.releases.defaultView
    @State private var artists: ArtistBrowseView?
    @State private var artistLists = ArtistBrowseRunners()
    @State private var artistsOpened = false
    @State private var tracks: RecentTracksView?
    @State private var tracksRunner: ListRunner<RecentTracksList>?
    @State private var tracksOpened = false
    @State private var recent: RecentFeedsView?
    @Environment(\.openBrowserRoute) private var openBrowserRoute
    @State private var recentRunner: ListRunner<RecentFeedsList>?
    @State private var podcasts: RecentFeedsView?
    @State private var podcastsRunner: ListRunner<RecentFeedsList>?
    @State private var podcastsOpened = false
    @State private var backstage: ArtistBrowseView?
    @State private var backstageOpened = false
    @State private var playlistItem: LibraryMoreItem?
    private var libraryRows: [LibrarySearchRow] { library.contents.lists.search }

    private struct LibraryRequest: Equatable {
        let query: String
        let scope: SearchListScope?
        let contents: MusicIndexFFI.LibraryView
        let hasPlaceholder: Bool
    }

    private struct Request: Equatable {
        let text: String
        let hasRunner: Bool
        let submission: Int
    }

    private var parserText: String { SearchFields.straightQuotes(text) }
    private var query: String { parserText.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var hasPlaceholder: Bool { parserText == placeholderText }
    /// The browse tab on the screen, or nil while a search text shows the results.
    private var shownTab: BrowseTab? { query.isEmpty ? browse.tab : nil }

    private var shownReleases: RecentFeedsView? {
        let filter = recent?.releaseFilters.first(where: \.selected)?.filter ?? .all
        guard filter == browse.releaseFilter else { return nil }
        return recent
    }
    private var request: Request { Request(text: query, hasRunner: runner != nil, submission: submission) }
    private var libraryRequest: LibraryRequest { LibraryRequest(query: query, scope: scope, contents: library.contents,
                                                                hasPlaceholder: hasPlaceholder) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.textMuted).accessibilityHidden(true)
                TextField("Search", text: $text)
                    .submitLabel(.search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($fieldFocused)
                    .onSubmit { submit(text) }
                    .background(SearchCursor(revision: cursorRevision, selection: cursorSelection))
                if !text.isEmpty {
                    Button {
                        text = ""
                        fieldFocused = true
                        cursorSelection = nil
                        cursorRevision += 1
                    } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                    }
                    .foregroundStyle(.textMuted)
                    .accessibilityLabel("Clear")
                }
            }
            .frame(minHeight: 44)
            .padding(.leading, 12)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal)
            .padding(.vertical, 8)
            if !query.isEmpty {
                SegmentedControl(
                    selection: $scope,
                    segments: [(value: nil, title: appText("All"))] + (search?.scopes ?? []).map { value in
                        (value: Optional(value.scope), title: value.countText.map { "\(value.scope.title) \($0)" } ?? value.scope.title)
                    },
                    accessibilityName: { value in
                        search?.scopes.first { $0.scope == value }?.countLabel ?? value?.title ?? appText("All")
                    },
                    scrolls: true
                )
                .padding(.horizontal)
            } else {
                SegmentedControl(selection: $browse.tab,
                                 segments: browse.tabs.map { (value: $0, title: $0.title) }, scrollsWhenLabelsDoNotFit: true)
                    .padding(.horizontal)
                if browse.tab == .releases, let options = recent?.releaseFilters, !options.isEmpty {
                    SegmentedControl(selection: $browse.releaseFilter,
                                     segments: options.map { (value: $0.filter, title: $0.label) },
                                     scrollsWhenLabelsDoNotFit: true)
                        .padding(.horizontal)
                        .padding(.top, 8)
                }
            }
            ZStack {
                SearchBrowseView(tab: shownTab, releasesView: releasesView,
                                 recent: shownReleases, releaseFilter: browse.releaseFilter, artists: artists, tracks: tracks, podcasts: podcasts,
                                 backstage: backstage,
                                 reachedEnd: { view in
                                     Task {
                                         guard shownTab == .releases, shownReleases == view else { return }
                                         await recentRunner?.loadMoreReleases(of: view)
                                     }
                                 },
                                 retryReleases: { Task { await recentRunner?.openReleases(browse.releaseFilter) } },
                                 openSingles: openSingles,
                                 retryTracks: { Task { await tracksRunner?.send(.open) } },
                                 retryPodcasts: { Task { await podcastsRunner?.send(.open(query: SearchBrowse.podcastsQuery)) } },
                                 sendArtist: sendArtist,
                                 reachedArtistsEnd: { view in Task { await artistLists.runner(for: .artists)?.reachedEnd(of: view) } },
                                 reachedArtistsStart: { view in Task { await artistLists.runner(for: .artists)?.reachedStart(of: view) } },
                                 reachedTracksEnd: { view in Task { await tracksRunner?.reachedEnd(of: view) } },
                                 reachedPodcastsEnd: { view in Task { await podcastsRunner?.reachedEnd(of: view) } },
                                 sendBackstage: sendBackstage,
                                 reachedBackstageEnd: { view in Task { await artistLists.runner(for: .backstage)?.reachedEnd(of: view) } },
                                 reachedBackstageStart: { view in Task { await artistLists.runner(for: .backstage)?.reachedStart(of: view) } })
                if !query.isEmpty {
                    List {
                        SearchResults(
                            player: player, search: search, scope: scope, query: query,
                            typingDelay: typingDelay, isCompleted: openedText == query,
                            examples: options.map { SearchFields.examples(options: $0.plan) } ?? [], submit: submit,
                            reachedEnd: { view in Task { await runner?.reachedEnd(of: view) } },
                            libraryRows: libraryRows, playlistItem: $playlistItem
                        )
                    }
                }
            }
            .sheet(item: $playlistItem) { item in
                AddToPlaylistSheet(tracks: item.tracks, selected: item.selected) {}
            }
            .onChange(of: scope) { _, shown in
                Task { await runner?.show(shown) }
            }
            .task(id: libraryRequest) {
                let current = libraryRequest
                guard !current.hasPlaceholder else { return }
                library.send(.search(text: current.scope == nil ? current.query : ""))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if fieldFocused, let options {
                SearchFieldPanel(text: parserText, options: options.plan, client: follows.client, apply: { edit in
                    placeholderText = edit.selection == nil ? nil : edit.text
                    text = edit.text
                    fieldFocused = true
                    cursorSelection = edit.selection
                    cursorRevision += 1
                })
            }
        }
        .libraryRowActions(player: player)
        .keyboardDismissal(.screen)
        .toolbar {
            if !query.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    SearchSortMenu(sort: search?.sort ?? .relevance,
                                   sorts: [.relevance, .aToZ, .zToA, .newest, .oldest],
                                   title: searchSortTitle) { send(.sort(sort: $0)) }
                }
            } else if SearchBrowse.viewList(tab: browse.tab, hasQuery: false) == .releases {
                ToolbarItem(placement: .topBarTrailing) { ViewMenu(view: $releasesView) }
            } else if let shown = browse.tab == .backstage ? backstage : artists,
                      !SearchBrowse.sortMenu(tab: browse.tab, sorts: shown.menu?.sorts.map(\.sort) ?? []).isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    SearchSortMenu(sort: shown.sort,
                                   sorts: SearchBrowse.sortMenu(tab: browse.tab, sorts: shown.menu?.sorts.map(\.sort) ?? []),
                                   title: { $0.title }) { sort in
                        let selections = readListSelections(json: nil, browseLayout: .rows)
                        if browse.tab == .backstage {
                            sendBackstage(.lists(selections: selections.selectSort(list: .browseBackstage, sort: sort)))
                        } else {
                            sendArtist(.lists(selections: selections.selectSort(list: .browseArtists, sort: sort)))
                        }
                    }
                }
            }
        }
        .onChange(of: browse.tab) { _, tab in
            if tab == .artists { artistsOpened = true }
            if tab == .tracks { tracksOpened = true }
            if tab == .podcasts { podcastsOpened = true }
            if tab == .backstage { backstageOpened = true }
        }
        .onChange(of: shownTab) { old, _ in
            // A list that no longer shows asks for no page.
            guard let old, let hidden = artistLists.runner(for: old) else { return }
            Task { await hidden.releaseRows() }
        }
        .task(id: browse.releaseFilter) {
            await recentRunner?.openReleases(browse.releaseFilter)
        }
        .task(id: artistsOpened) {
            guard artistsOpened else { return }
            await showArtistList(of: .artists) { artists = $0 }
        }
        .task(id: backstageOpened) {
            // musicindex ADR 0158 R-AGREED-3 item 4: the crate reads the full publisher list for Backstage.
            guard backstageOpened else { return }
            await showArtistList(of: .backstage) { backstage = $0 }
        }
        .task(id: tracksOpened) {
            guard tracksOpened else { return }
            let current = tracksRunner ?? ListRunner(
                list: RecentTracksList(baseUrl: follows.client.base.absoluteString), http: follows.client.http
            )
            if tracksRunner == nil {
                await current.bindFilter(SavedCatalogFilter.shared)
                tracksRunner = current
                await current.sendState(of: .shared)
                await current.send(.open)
            }
            for await view in await current.views {
                guard !Task.isCancelled else { break }
                tracks = view
            }
        }
        .task(id: podcastsOpened) {
            // ADR 0050 item 31: the newest shows of the group podcast. The crate sends no filter for this group.
            guard podcastsOpened else { return }
            let current = podcastsRunner ?? ListRunner(
                list: RecentFeedsList(baseUrl: follows.client.base.absoluteString), http: follows.client.http
            )
            if podcastsRunner == nil {
                await current.bindFilter(SavedCatalogFilter.shared)
                podcastsRunner = current
                await current.sendState(of: .shared)
                await current.send(.open(query: SearchBrowse.podcastsQuery))
            }
            for await view in await current.views {
                guard !Task.isCancelled else { break }
                podcasts = view
            }
        }
        .task {
            // The recent releases stay open while the screen lives, so a page that the listener opens and closes
            // does not read them again.
            let current = recentRunner ?? ListRunner(
                list: RecentFeedsList(baseUrl: follows.client.base.absoluteString), http: follows.client.http
            )
            if recentRunner == nil {
                // The list needs the filter fields of the node.
                _ = await follows.client.openNodeOptions()
                await current.bindFilter(SavedCatalogFilter.shared)
                await current.sendState(of: .shared)
                guard !Task.isCancelled else { return }
                recentRunner = current
                await current.openReleases(browse.releaseFilter)
            }
            guard !Task.isCancelled else { return }
            for await view in await current.views {
                guard !Task.isCancelled else { break }
                if view.releaseFilters.isEmpty, browse.releaseFilter != .all { browse.releaseFilter = .all }
                recent = view
            }
        }
        .task {
            if runner == nil {
                // The scope row has each scope before the node options arrive.
                if search == nil { search = .first(baseUrl: follows.client.base.absoluteString) }
                let capabilities = await follows.client.openNodeOptions()?.options
                    ?? MusicIndexClient.defaultNodeOptions
                guard !Task.isCancelled else { return }
                options = capabilities.list
                let current = SearchListRunner(http: follows.client.http, base: follows.client.base, options: capabilities.list)
                await current.bindFilter(SavedCatalogFilter.shared)
                runner = current
            }
            guard let runner else { return }
            await runner.show(scope)
            await runner.sendState(of: .shared)
            for await view in await runner.views {
                guard !Task.isCancelled else { break }
                search = view
            }
        }
        .task {
            // ADR 0050 item 17: the node can get or lose the list of the newest tracks. A failed read gives no
            // options, so it removes no tab.
            for await view in await follows.client.nodeOptionsViews() {
                guard !Task.isCancelled else { break }
                if let options = view.options { browse.recentTracks = options.recentTracks }
            }
        }
        .task(id: request) {
            let current = request
            guard let runner else { typingDelay = false; return }
            // musicindex ADR 0125 R-VIEW-3: the search list leaves the screen when the text is empty. A row that
            // opens a page does not close the list, so the rows stay when the listener comes back.
            guard !current.text.isEmpty else {
                typingDelay = false
                if openedText != nil {
                    openedText = nil
                    await runner.send(.closed)
                }
                return
            }
            guard !hasPlaceholder else { typingDelay = false; return }
            typingDelay = true
            if current != immediateRequest {
                do { try await Task.sleep(for: .milliseconds(500)) }
                catch { return }
            }
            guard !Task.isCancelled, current == request else { return }
            openedText = current.text
            await runner.send(.open(text: current.text))
            typingDelay = false
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active { send(.appResumed(nowMs: SearchListRunner.nowMs())) }
            else if oldPhase == .active { send(.appPaused) }
            Task {
                if newPhase == .active { await recentRunner?.send(.appResumed(nowMs: SearchListRunner.nowMs())) }
                else if oldPhase == .active { await recentRunner?.send(.appPaused) }
                for tab in [BrowseTab.artists, .backstage] {
                    if newPhase == .active { await artistLists.runner(for: tab)?.send(.appResumed(nowMs: SearchListRunner.nowMs())) }
                    else if oldPhase == .active { await artistLists.runner(for: tab)?.send(.appPaused) }
                }
                if newPhase == .active { await tracksRunner?.send(.appResumed(nowMs: SearchListRunner.nowMs())) }
                else if oldPhase == .active { await tracksRunner?.send(.appPaused) }
                if newPhase == .active { await podcastsRunner?.send(.appResumed(nowMs: SearchListRunner.nowMs())) }
                else if oldPhase == .active { await podcastsRunner?.send(.appPaused) }
                // ADR 0050 item 17: the node can get or lose the list of the newest tracks while the app runs.
                if newPhase == .active { await follows.client.reloadNodeOptions() }
            }
        }
    }

    private func openSingles(_ groupID: String) {
        let filter = browse.releaseFilter
        Task {
            guard let recentRunner, let page = await recentRunner.singlesPage(groupId: groupID),
                  shownTab == .releases, browse.releaseFilter == filter else { return }
            openBrowserRoute(.singles(SinglesRoute(groupID: groupID, page: page, runner: recentRunner)))
        }
    }

    private func sendArtist(_ event: ArtistBrowseEvent) {
        Task { await artistLists.runner(for: .artists)?.send(event) }
    }

    private func sendBackstage(_ event: ArtistBrowseEvent) {
        Task { await artistLists.runner(for: .backstage)?.send(event) }
    }

    /// Opens the artist list of the tab at its first selection, then gives each view of the list.
    private func showArtistList(of tab: BrowseTab, show: (ArtistBrowseView) -> Void) async {
        var current = artistLists.runner(for: tab)
        if current == nil {
            let capabilities = await follows.client.openNodeOptions()?.options ?? MusicIndexClient.defaultNodeOptions
            guard !Task.isCancelled else { return }
            current = await artistLists.open(tab, baseUrl: follows.client.base.absoluteString,
                                             options: capabilities, http: follows.client.http,
                                             filter: SavedCatalogFilter.shared, scene: .shared)
        }
        guard let current else { return }
        for await view in await current.views {
            guard !Task.isCancelled else { break }
            show(view)
        }
    }

    private func send(_ event: SearchListEvent) {
        guard let runner else { return }
        Task { await runner.send(event) }
    }

    private func submit(_ value: String) {
        text = value
        placeholderText = nil
        submission += 1
        immediateRequest = request
        fieldFocused = false
    }
}

private func searchSortTitle(_ value: SearchListSort) -> String {
    switch value {
    case .relevance: appText("Relevance")
    case .aToZ: ListSort.aToZ.title
    case .zToA: ListSort.zToA.title
    case .newest: ListSort.newest.title
    case .oldest: ListSort.oldest.title
    }
}

private struct SearchSortMenu<Sort: Hashable>: View {
    let sort: Sort
    let sorts: [Sort]
    let title: (Sort) -> String
    let select: (Sort) -> Void

    var body: some View {
        Menu {
            ForEach(sorts, id: \.self) { value in
                Button { select(value) } label: {
                    if sort == value { Label(title(value), systemImage: "checkmark") }
                    else { Text(title(value)) }
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Sort")
        .accessibilityValue(title(sort))
    }
}

@MainActor
private struct SearchResults: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let player: RadioPlayer
    let search: SearchListView?
    let scope: SearchListScope?
    let query: String
    let typingDelay: Bool
    let isCompleted: Bool
    let examples: [String]
    let submit: (String) -> Void
    let reachedEnd: (SearchListScopeView) -> Void
    let libraryRows: [LibrarySearchRow]
    @Binding var playlistItem: LibraryMoreItem?
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    private var selected: SearchListScopeView? { search?.scopes.first { $0.scope == scope } }
    private var note: SearchNote? { scope == nil ? search?.all.note : selected?.note }
    private var states: [ListState] {
        if let selected { return [selected.state] }
        return search?.allStates ?? []
    }
    private var failure: String? {
        states.lazy.compactMap(\.failureText).first
    }
    private var isEmpty: Bool {
        if let selected { return selected.rows.isEmpty }
        guard let search else { return true }
        return search.allIsEmpty
    }

    var body: some View {
        Group {
            librarySection
            if let state = selected?.filter ?? search?.filter, let line = FilterStateText.line(state) {
                Text(line).foregroundStyle(.textMuted)
            }
            if let note {
                VStack(alignment: .leading, spacing: 8) {
                    Text(note.title).font(.headline)
                    // musicindex ADR 0149 R-PODSEARCH-2: the note of a 404 has a title and no text.
                    if !note.text.isEmpty { Text(note.text).foregroundStyle(.textMuted) }
                }
            }
            if let failure { Text(failure).foregroundStyle(.textMuted) }
            if typingDelay || states.contains(.loading) {
                ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Search")
            }
            if let selected {
                ForEach(selected.rows, id: \.id) { row in
                    BrowserResultRow(row: row)
                        .earlyCoverRow(row.id, section: "scope")
                        .onAppear {
                            if row.id == selected.rows.last?.id { reachedEnd(selected) }
                        }
                }
            } else {
                SearchResultSection(title: appText("Releases"), key: "releases", rows: search?.all.releases ?? [])
                SearchResultSection(title: appText("Tracks"), key: "tracks", rows: search?.all.tracks ?? [])
                SearchResultSection(title: appText("Artists and labels"), key: "publishers", rows: search?.all.publishers ?? [])
                SearchResultSection(title: appText("Podcasts"), key: "podcasts", rows: search?.all.podcasts ?? [])
            }
            if !typingDelay && isCompleted && states.allSatisfy({ $0 == .idle }) && isEmpty && libraryRows.isEmpty && note == nil {
                Text(appText("No results for %@.", query)).foregroundStyle(.textMuted)
                SearchExamples(examples: examples, submit: submit)
            }
        }
        .durationColumn(for: durations)
        .moreColumn(hasLibraryTrack)
        .earlyCoverList(earlyRows)
    }

    private var earlyRows: [EarlyCoverRow] {
        func indexRows(_ rows: [SearchListRow], section: String) -> [EarlyCoverRow] {
            EarlyCoverRow.rows(rows, id: \.id, section: section) { Cover($0.imageUrl, source: .index) }
        }
        if let selected { return indexRows(selected.rows, section: "scope") }
        let saved = scope == nil ? EarlyCoverRow.rows(libraryRows, id: \.id, section: "library") { row in
            switch row {
            case .release(_, let release, _): release.cover
            case .track(_, let track): track.cover
            }
        } : []
        guard let all = search?.all else { return saved }
        return saved + indexRows(all.releases, section: "releases") + indexRows(all.tracks, section: "tracks")
            + indexRows(all.publishers, section: "publishers") + indexRows(all.podcasts ?? [], section: "podcasts")
    }

    private var hasLibraryTrack: Bool {
        scope == nil && libraryRows.contains { if case .track = $0 { true } else { false } }
    }

    private var durations: [Int?] {
        let found = (selected?.rows ?? search?.all.tracks ?? []).map { $0.durationSecs.map { Int(clamping: $0) } }
        guard scope == nil else { return found }
        return found + libraryRows.map { row in
            if case .track(_, let track) = row { track.durationSeconds.map(Int.init) } else { nil }
        }
    }

    @ViewBuilder
    private var librarySection: some View {
        let rows = libraryRows
        let tracks = rows.compactMap { row -> LibraryTrack? in
            if case .track(_, let track) = row { track } else { nil }
        }
        // ADR 0046 item 27: with no match, the section does not show, also with an error.
        if scope == nil && !rows.isEmpty {
            Section(mutedTitle: appText("In your Library")) {
                if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                ForEach(rows) { row in
                    HStack(spacing: 0) {
                        switch row {
                        case .release(_, let release, let matchedTrack):
                            LibraryReleaseRow(release: release, view: .rows, selecting: false, selected: false,
                                              toggle: {}, perform: { act($0, item: LibraryMoreItem(release: release, anchorID: row.id)) },
                                              matchedTrack: matchedTrack)
                        case .track(_, let track):
                            LibraryTrackRow(track: track, tracks: tracks, player: player, view: .rows,
                                            selecting: false, selected: false, toggle: {},
                                            perform: { act($0, item: LibraryMoreItem(track: track, anchorID: row.id)) }, contextTitle: QueueContextTitle.library.rawValue)
                        }
                    }
                    .earlyCoverRow(row.id, section: "library")
                }
            }
        }
    }

    private func act(_ action: MoreAction, item: LibraryMoreItem) {
        if action == .addToPlaylist { playlistItem = item }
        else {
            performMoreAction(action, item: item, player: player, library: library,
                              downloads: downloads, undoCenter: undoCenter)
        }
    }
}

private struct SearchResultSection: View {
    let title: String
    let key: String
    let rows: [SearchListRow]

    var body: some View {
        if !rows.isEmpty {
            Section(mutedTitle: title) {
                ForEach(rows, id: \.id) { row in
                    BrowserResultRow(row: row).earlyCoverRow(row.id, section: key)
                }
            }
        }
    }
}

struct RecentSearchReleaseRow: View {
    let row: RecentFeedRow
    var view: ListView = .rows
    /// ADR 0050 item 33: a row of the group podcast is a show. It opens the show page, and Add reads the page in that
    /// group (musicindex ADR 0149 R-PODSEARCH-1 item 5).
    var group: MediumGroup = .music

    var body: some View {
        let route = group == .podcast
            ? BrowserRoute.podcast(target: .show(feedGuid: row.feedGuid, title: row.title))
            : BrowserRoute.release(feedGuid: row.feedGuid, title: row.title)
        // A tile is a Button (LibraryRouteLink). With a NavigationLink, a tap on the left tile of a grid row opened the
        // right tile. The UI test of the browse tab Podcasts found this on 2026-12-19.
        LibraryRouteLink(route: route, view: view) {
            ReleaseRowLabel(route: route, title: row.title, isExplicit: row.isExplicit, subtitle: row.subtitle ?? "",
                            cover: Cover(row.imageUrl, source: .index), typeWord: row.typeWord ?? "",
                            addTarget: .releaseFeed(feedGuid: row.feedGuid, group: group == .podcast ? .podcast : .music),
                            view: view)
        }
        .buttonStyle(.plain)
        .libraryRowFailure(anchorID: row.feedGuid)
    }
}

// ADR 0042 item 12: a panel edit puts the cursor at the end on iOS 17.
/// Puts the cursor at the end of the search field, or selects a UTF-16 range of its text.
private struct SearchCursor: UIViewRepresentable {
    let revision: Int
    let selection: Range<Int>?

    final class Coordinator {
        var revision = 0
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ view: UIView, context: Context) {
        guard context.coordinator.revision != revision else { return }
        context.coordinator.revision = revision
        DispatchQueue.main.async {
            guard let field = Self.focusedField(in: view.window) else { return }
            let end = field.endOfDocument
            if let selection,
               let first = field.position(from: field.beginningOfDocument, offset: selection.lowerBound),
               let last = field.position(from: field.beginningOfDocument, offset: selection.upperBound) {
                field.selectedTextRange = field.textRange(from: first, to: last)
            } else {
                field.selectedTextRange = field.textRange(from: end, to: end)
            }
        }
    }

    private static func focusedField(in view: UIView?) -> UITextField? {
        guard let view else { return nil }
        if let field = view as? UITextField, field.isFirstResponder { return field }
        return view.subviews.lazy.compactMap { focusedField(in: $0) }.first
    }
}

@MainActor
private struct BrowserResultRow: View {
    let row: SearchListRow

    var body: some View {
        Group {
            if let subject = TrackInformationSubject(target: addTarget) {
                SearchTrackActions(subject: subject, title: row.title, anchorID: row.id) { more in
                    rowLink(more: more)
                }
            } else {
                FollowableRow(follow: row.target.route.follow, surface: .groupedRow) {
                    rowLink()
                }
            }
        }
        .libraryRowFailure(anchorID: row.id)
    }

    private func rowLink(more: (() -> Void)? = nil) -> some View {
        Group {
            if let more {
                NavigationLink(value: row.target.route) { label(more: more) }
                    .navigationLinkIndicatorVisibility(.hidden)
            } else {
                RowLink(route: row.target.route, hasStateIcon: addTarget != nil) { label(more: nil) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(row.linkState.map { linkStateView(state: $0, language: appLanguage).helpText } ?? "")
    }

    /// ADR 0044 items 51 and 52: a track row and a release row use the shared label. musicindex ADR 0122 R-CLIENT-4
    /// item 4: the dot has the entity color, and a ring for a role that nothing confirms.
    @ViewBuilder
    private func label(more: (() -> Void)?) -> some View {
        let color = ColorTokens.entity(row.dot)
        if let trackGuid = row.trackGuid ?? TrackInformationSubject(target: addTarget)?.trackGuid {
            TrackRowLabel(trackGuid: trackGuid, title: row.title, isExplicit: row.isExplicit, subtitle: row.subtitle ?? "",
                          cover: Cover(row.imageUrl, source: .index), duration: row.durationSecs.map { Int(clamping: $0) }, episodeDate: episodeDate, color: color,
                          typeWord: row.typeWord ?? "", showsTypeDotInRows: true, marker: rowLinkMarker(state: row.linkState, hollow: row.hollow),
                          showsTypeWordInRows: true,
                          addTarget: addTarget, anchorID: row.id, more: more)
        } else {
            ReleaseRowLabel(route: row.target.route, title: row.title, isExplicit: row.isExplicit, subtitle: row.subtitle ?? "", cover: Cover(row.imageUrl, source: .index),
                            color: color, typeWord: row.typeWord ?? "", showsTypeDotInRows: true,
                            marker: rowLinkMarker(state: row.linkState, hollow: row.hollow), showsTypeWordInRows: true,
                            addTarget: addTarget, anchorID: row.id)
        }
    }
    private var addTarget: LibraryAddTarget? { row.libraryAdd }

    private var episodeDate: String? {
        guard case .episode = row.target else { return nil }
        return EpisodeRowText.date(group: .podcast, pubDate: row.pubDate)
    }
}
#endif
