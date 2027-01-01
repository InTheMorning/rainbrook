#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

@MainActor
struct BrowserDestinations<MiniPlayerView: View>: ViewModifier {
    let player: RadioPlayer
    /// ADR 0058 item 2: the inset of each page holds the mini player, below the bottom bar of the page.
    let miniPlayer: MiniPlayerView

    func body(content: Content) -> some View {
        content.navigationDestination(for: BrowserRoute.self) { route in
            Group {
                if case .personalPlaylist(let id, let name) = route {
                    PersonalPlaylistPage(id: id, name: name, player: player)
                } else if case .privateRelease(let guid, let title) = route {
                    LibraryReleasePage(feedGuid: guid, title: title, player: player)
                } else if case .libraryShow(let show) = route {
                    LibraryReleasePage(feedGuid: show.feedGuid, title: show.title, player: player, show: show)
                } else if case .singles(let group) = route {
                    SinglesPageView(route: group, player: player).id(route)
                } else if case .search(let query) = route {
                    SearchView(player: player, initialQuery: query).id(route)
                } else {
                    BrowserPage(route: route, player: player).id(route)
                }
            }
            .miniPlayerInset(miniPlayer)
        }
    }
}

@MainActor
struct BrowserFollowButton: View {
    @EnvironmentObject private var follows: FollowsModel
    let follow: Follow
    var circular = false

    var body: some View {
        let selected = follows.contains(follow)
        Group {
            if circular {
                Button { follows.toggle(follow) } label: {
                    Image(systemName: FollowControl.symbolName(isFollowing: selected)).frame(width: 44, height: 44)
                }
                .buttonStyle(.round)
            } else {
                Button { follows.toggle(follow) } label: {
                    ZStack {
                        Label(FollowControl.label(isFollowing: true), systemImage: FollowControl.symbolName(isFollowing: true))
                            .hidden().accessibilityHidden(true)
                        Label(FollowControl.label(isFollowing: selected), systemImage: FollowControl.symbolName(isFollowing: selected))
                    }
                    .padding(.horizontal, 8)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.tinted)
            }
        }
        .disabled(!follows.isLoaded)
        .accessibilityLabel(FollowControl.label(isFollowing: selected))
        .accessibilityValue(follow.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// ADR 0044 item 51: a row link with its **Follow** control. At a default text size, the control is the symbol in a
/// circle at the right. At an accessibility text size, the control has its word and is below the link.
/// The control has a tint plate, because a press on the link highlights the row (musicindex ADR 0131 R-ACT-14 item 4).
@MainActor
struct FollowableRow<Link: View>: View {
    let follow: Follow?
    /// The surface of the List that holds the row.
    let surface: ColorTokens.TintedButtonLook.Plate
    @ViewBuilder let link: Link
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacks = FollowControl.control(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) == .symbolAndWord
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        layout {
            link
            if let follow {
                if stacks {
                    ViewThatFits(in: .horizontal) {
                        BrowserFollowButton(follow: follow).padding(.leading, ItemRow.textInset)
                        // A narrow phone makes the text smaller before it cuts the text.
                        BrowserFollowButton(follow: follow).minimumScaleFactor(0.5)
                    }
                    // The automatic label style measures only the icon here. The button then cuts its text.
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                } else {
                    BrowserFollowButton(follow: follow, circular: true)
                }
            }
        }
        .environment(\.tintedButtonLook, .row(surface))
        // The list selects the separator edge from the button text. The stacked row keeps it at the row text.
        .alignmentGuide(.listRowSeparatorLeading) { stacks ? ItemRow.textInset : $0[.listRowSeparatorLeading] }
    }
}

@MainActor
private struct BrowserPage: View {
    private var report = ContentReport()
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.openBrowserRoute) private var openBrowserRoute
    @Environment(\.scenePhase) private var scenePhase
    let route: BrowserRoute
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var library: LibraryModel
    @State private var playlistItem: LibraryMoreItem?
    @State private var selection = ListSelection()
    @State private var failure: String?
    @State private var operation: Task<Void, Never>?
    @State private var showingOverride = false
    @State private var overrideChoice: BoostOverrideChoice?
    @State private var showingSupportLinks = false
    @State private var showingInformation = false
    @State private var informationRoute: BrowserRoute?
    @State private var showsAll = false
    @State private var headerTitleVisible = true
    @State private var artistLoading = false
    @State private var reversed = false
    @State private var page: FeedPageView?
    @State private var pageRunner: ListRunner<FeedPage>?
    @State private var links: [PageLink] = []
    @State private var artistRunner: ListRunner<RecentFeedsList>?
    @State private var artistView: RecentFeedsView?
    @State private var loadRevision = 0
    @State private var isUnavailable = false
    /// The reason of a failed options read on an artist name page.
    @State private var optionsFailure: String?
    /// The node has no list of an artist name, so a new try cannot help.
    @State private var lacksArtistList = false
    @State private var isLoading = false
    @State private var placedReleaseSection = false
    @State private var artistDemand = ArtistRowDemand()

    private var requestedReleaseSection: ReleaseSectionKind? {
        switch route {
        case .artistName(_, _, let section), .artistPublisher(_, _, let section): section
        default: nil
        }
    }

    private var targetReleaseSection: ReleaseSectionKind? {
        let sections = page?.works?.sections ?? artistView?.sections ?? []
        guard let target = requestedReleaseSection, sections.contains(where: { $0.kind == target && !$0.rows.isEmpty }) else { return nil }
        return target
    }

    /// A new value starts the load again: a changed saved filter, or a refresh before the node answered.
    private struct LoadID: Hashable {
        let filter: ListFilter
        let revision: Int
    }

    private struct LiveLoadID: Equatable {
        let follow: Follow?
        let base: URL
        let filter: ListFilter
    }

    private struct PageLink: Identifiable {
        let id: String
        let title: String
        let route: BrowserRoute
        let imageAddress: String?
        let isExplicit: Bool
        let lines: [RowLine]
    }

    private var title: String {
        switch route {
        case .search(let query): query
        case .singles(let group): group.page.artist
        case .artistName(_, let title, _), .artistPublisher(_, let title, _), .release(_, let title, _),
             .privateRelease(_, let title), .playlist(_, let title), .personalPlaylist(_, let title), .curator(_, let title): title
        case .libraryShow(let show): show.title
        case .podcast(let target):
            switch target {
            case .show(_, let title), .episode(_, _, let title): title
            default: ""
            }
        }
    }

    /// The open event of a feed page, or nil for a route with no feed page. A show and an episode take the event of
    /// the crate (musicindex ADR 0149 R-PODSEARCH-1 item 5).
    private var pageOpen: (kind: FeedPageKind, feedGuid: String, trackGuid: String?, group: MediumGroup)? {
        switch route {
        case .release(let guid, _, let trackGuid):
            return (.release, guid, trackGuid, .music)
        case .playlist(let guid, _), .artistPublisher(let guid, _, _), .curator(let guid, _):
            return (feedPageKind, guid, nil, .music)
        case .podcast(let target):
            guard case .open(let kind, let guid, let trackGuid, let group)? = rowTargetPageOpen(target: target) else { return nil }
            return (kind, guid, trackGuid, group)
        case .artistName, .privateRelease, .libraryShow, .personalPlaylist, .search, .singles:
            return nil
        }
    }

    private var reportSubject: ReportSubject? {
        .page(route: route, title: pageTitle)
    }

    private var overrideTarget: BoostOverrideSheet.Target? {
        switch route {
        case .release(let guid, let name, _): .init(target: .release(feedGuid: guid), name: name)
        default: nil
        }
    }

    private var releaseFollow: Follow? {
        guard case .release(let guid, _, _) = route else { return nil }
        return Follow(kind: .release, key: guid, name: pageTitle)
    }

    private var explicitItems: PageExplicitItems {
        PageExplicitItems(show: SavedCatalogFilter.shared.showExplicit, saved: library.savedItems())
    }

    var body: some View {
        ScrollViewReader { proxy in
            pageList
                .task(id: targetReleaseSection) {
                    guard let section = targetReleaseSection, !placedReleaseSection else { return }
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    proxy.scrollTo(section, anchor: .top)
                    placedReleaseSection = true
                }
                .onChange(of: artistView?.rows.count) { continueArtistReleases() }
                .onChange(of: artistView?.state) { continueArtistReleases() }
        }
    }

    private var pageList: some View {
        let actions = actions
        return List {
            PageHeaderView(kind: headerKind, title: pageTitle, isExplicit: page?.header?.isExplicit ?? storedRelease?.isExplicit ?? false,
                           subtitle: page?.header?.subtitle ?? storedRelease?.storedSubtitle,
                           cover: headerCover,
                           entityArtwork: artistArtwork,
                           covers: pageCovers,
                           metadata: headerMetadata, description: page?.header?.description,
                           showsArtwork: page?.isWithheld != true,
                           titleVisible: $headerTitleVisible) {
                if page?.isWithheld != true {
                    PageActionRow(playState: actions.play, loading: artistLoading,
                                  play: { action in
                        withPagePlayItems { items, title in
                            performPagePlay(action, items: items, selected: headerKind == .artist ? nil : pageRows.count { $0.row.playBlock == nil },
                                            title: title, page: route.queuePage(title: title), player: player, undoCenter: undoCenter)
                        }
                    }, shuffle: {
                        withPagePlayItems { items, title in
                            playPageItems(shuffledQueueItems(items), title: title, page: route.queuePage(title: title),
                                          player: player, undoCenter: undoCenter)
                        }
                    }) {
                        if actions.right == .library, let pageLibrary, let guid = route.libraryFeedGuid {
                            releaseButton(library: pageLibrary, feedGuid: guid)
                        } else if actions.right == .follow, let follow = route.follow {
                            BrowserFollowButton(follow: follow, circular: true)
                        } else { Color.clear }
                    }
                    if let live = page?.liveRow, let open = pageOpen {
                        FeedLiveRowView(live: live, feedGuid: open.feedGuid, player: player)
                    }
                }
            }
            if let page, page.isWithheld {
                if let note = page.explicitNote { Text(note).foregroundStyle(.textMuted) }
            } else {
                pageContent
            }
        }
        .earlyCoverList(earlyRows)
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .libraryRowActions(player: player)
        .navigationTitle(PageHeaderText.barTitle(pageTitle: pageTitle, headerTitleVisible: headerTitleVisible) ?? "")
        .toolbarRole(.editor)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if selection.isActive {
                    Button(selection.toggleAllTitle(selectable: selectable)) { selection.toggleAll(selectable: selectable) }
                } else {
                    // musicindex ADR 0172 R-PUSH-11 item 11.
                    if let open = pageOpen, open.kind == .release, open.trackGuid == nil, page?.hasLiveItem == true {
                        LiveBellButton(feedGuid: open.feedGuid, title: pageTitle, group: open.group)
                    }
                    if actions.information {
                        Button { showingInformation = true } label: {
                            Image(systemName: "info.circle")
                        }
                        .accessibilityLabel("Information")
                        .accessibilityIdentifier("pageInformation")
                    }
                    if let menu = page?.episodes?.menu { CrateListMenu(menu: menu, list: .episodes) }
                    PageHeaderMenu(actions: actions, overrideTitle: overrideTitle,
                                   reverse: trackSection.reverseItem(reversed: reversed),
                                   following: releaseFollow.map { follows.contains($0) },
                                   canReport: reportSubject != nil, perform: menuAction)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selection.selected.count, unit: .track, removal: .fromLibrary(isPrivate: false),
                             canAdd: selectedRows.contains { row in
                                 row.row.item.map { !library.contains(trackGuid: $0.trackGuid) } ?? false
                             },
                             canRemove: selectedRows.contains { row in
                                 row.row.item.map { library.contains(trackGuid: $0.trackGuid) } ?? false
                             },
                             canDownload: selectedRows.contains { row in
                                 row.row.item.map { downloads.canDownload($0.trackGuid, isExplicit: row.row.isExplicit) } ?? false
                             },
                             canRemoveDownload: selectedRows.contains { row in
                                 row.row.item.map { downloads.hasDownload($0.trackGuid) } ?? false
                             },
                             download: { act(.download, rows: selectedRows, anchorID: selectedRows.first?.id) },
                             removeDownload: { act(.removeDownload, rows: selectedRows, anchorID: selectedRows.first?.id) },
                             done: { selection.end() },
                             add: { act(.addToLibrary, rows: selectedRows, anchorID: selectedRows.first?.id) },
                             remove: { act(.removeFromLibrary, rows: selectedRows, anchorID: selectedRows.first?.id) })
            }
        }
        // The IDs of the stored rows and of the rows of the index can name different tracks.
        .onChange(of: storedRelease == nil) { selection.end() }
        .contentReportSheet(report)
        .sheet(item: $playlistItem) { item in
            AddToPlaylistSheet(tracks: item.tracks, selected: item.selected) {}
        }
        // musicindex ADR 0125 R-VIEW-3 item 3: the page sends no request while the app is in the background.
        .onChange(of: scenePhase) {
            if let pageRunner { Task { await pageRunner.sendState(of: .shared) } }
            if let artistRunner { Task { await artistRunner.sendState(of: .shared) } }
            if liveFollow != nil { Task { await follows.sendArtistLiveState() } }
        }
        .task(id: LiveLoadID(follow: liveFollow, base: follows.indexBase, filter: SavedCatalogFilter.shared.filter)) {
            if liveFollow != nil { await follows.runArtistLive() }
        }
        .onDisappear {
            operation?.cancel()
            if let pageRunner { Task { await pageRunner.send(.closed) } }
        }
        .sheet(isPresented: $showingInformation, onDismiss: openInformationRoute) {
            if let information = page?.header?.information {
                InformationSheet(information: information, open: { informationRoute = $0 })
            }
        }
        .sheet(isPresented: $showingSupportLinks) {
            SupportLinksSheet(title: title, links: supportLinks)
        }
        .sheet(isPresented: $showingOverride, onDismiss: refreshOverride) {
            if let overrideTarget { BoostOverrideSheet(targets: [overrideTarget]) }
        }
        .task(id: LoadID(filter: SavedCatalogFilter.shared.filter, revision: loadRevision)) { refreshOverride(); await load() }
        .refreshable { await refresh() }
    }

    /// The action of the pull down and of **Try Again** (ADR 0058 item 129).
    private func refresh() async {
        if let open = pageOpen {
            // A failed page sends its failed request again. Each other state starts a full read.
            // With no runner, the load task has not started the page yet.
            guard let pageRunner else { return }
            for event in ListRunner<FeedPage>.refreshEvents(state: page?.state ?? .idle, kind: open.kind,
                                                            feedGuid: open.feedGuid, trackGuid: open.trackGuid,
                                                            group: open.group) {
                if case .open = event {
                    await pageRunner.openPage(kind: open.kind, feedGuid: open.feedGuid, trackGuid: open.trackGuid,
                                              group: open.group, explicitItems: explicitItems, client: follows.client)
                } else { await pageRunner.send(event) }
            }
            return
        }
        switch route {
        case .artistName(let key, _, _):
            guard let artistRunner else {
                // The load task follows the options read, so it gets the answer.
                if optionsFailure != nil { _ = await follows.client.openNodeOptions() }
                else { await follows.client.reloadNodeOptions() }
                return
            }
            await artistRunner.send(.closed)
            await artistRunner.send(.open(query: RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)))
        default: await load()
        }
    }

    /// The reason of a failed index read. The error row shows it with **Try Again**.
    private var loadFailure: String? {
        page?.state.failureText ?? optionsFailure ?? (isUnavailable ? appText("musicindex is not available") : nil)
    }

    @ViewBuilder
    private var pageContent: some View {
        if let view = artistView, let line = FilterStateText.line(view.filter) { Text(line).foregroundStyle(.textMuted) }
        if let loadFailure { LoadFailureRow(text: loadFailure) { Task { await refresh() } } }
        if lacksArtistList { LoadFailureRow(text: appText("musicindex is not available")) }

        if let failure { Text(failure).onAppear { AccessibilityNotification.Announcement(failure).post() } }
        if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
        if isLoading, pageRows.isEmpty { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Loading") }
        if let follow = liveFollow {
            LiveItemsSection(title: appText("Live"), rows: follows.liveRows(for: follow), player: player)
        }
        if let works = page?.works {
            if headerKind == .curator {
                PageWorksSection(title: appText("Playlists"), works: works.listed, id: \.feedGuid) { work, view in PageWorkRow(work: work, view: view) }
            } else {
                ForEach(works.sections, id: \.kind) { section in
                    PageWorksSection(title: section.title, works: section.listedRows(in: works.listed), id: \.feedGuid,
                                     section: section) { PageWorkRow(work: $0, view: $1) }
                }
            }
            if !works.claims.isEmpty {
                PageWorksSection(title: appText("Claims"), works: works.claims, id: \.feedGuid, earlySection: "claims",
                                 note: linkStateView(state: .claim, language: appLanguage).helpText) { work, view in PageWorkRow(work: work, view: view) }
            }
        } else if let page, page.kind == .release, page.group == .podcast, pageOpen?.trackGuid == nil,
                  page.header != nil, page.state == .idle, pageRows.isEmpty, page.completeTracks, !page.isWithheld, page.hiddenCount == 0 {
            Text("No episodes.").font(.footnote).foregroundStyle(.textMuted)
        } else if let page {
            PageTracksSection(
                rows: shownRows,
                releasePage: page.release == nil ? nil : page, state: page.state, section: trackSection, showsAll: $showsAll, reversed: $reversed, kind: page.kind ?? .release,
                group: storedRelease?.group ?? page.group,
                hasGrayTrack: pageRows.contains { $0.row.item == nil && !$0.row.pending }, footer: storedRelease?.storedFooter ?? page.footer,
                selection: $selection, selectable: selectable,
                play: { track in
                    clear()
                    if selection.isActive { selection.toggle(track.id, selectable: selectable) }
                    else if let reason = track.row.playBlock { undoCenter.notice(reason) }
                    else if let queue = pageRows.map(\.row).queue(startingAt: track.row.id) {
                        player.playContext(queue.items, at: queue.start, title: pageTitle, page: route.queuePage(title: pageTitle))
                    }
                },
                perform: { action, track in act(action, rows: [track], anchorID: track.id) }
            )
        } else if let view = artistView {
            ForEach(view.sections, id: \.kind) { section in
                PageWorksSection(title: section.title, works: section.listedRows(in: links), id: \.id,
                                 section: section) { link, view in
                    artistLink(link, view: view)
                        .onAppear { loadMoreArtistReleases(whenShowing: link.id) }
                        .onDisappear { artistDemand.disappeared(link.id) }
                }
            }
        }
        if let note = page?.explicitNote { Text(note).foregroundStyle(.textMuted) }
    }

    private func artistLink(_ link: PageLink, view: ListView) -> some View {
        FollowableRow(follow: link.route.follow, surface: .plainRow) {
            LibraryRouteLink(route: link.route, view: view) {
                ReleaseRowLabel(route: link.route, title: link.title, isExplicit: link.isExplicit, lines: link.lines,
                                cover: Cover(link.imageAddress, source: .index),
                                addTarget: link.route.libraryFeedGuid.map { .releaseFeed(feedGuid: $0, group: .music) },
                                anchorID: link.id, view: view)
            }
            .buttonStyle(.plain)
        }
        .libraryRowFailure(anchorID: link.id)
    }

    private func loadMoreArtistReleases(whenShowing id: String) {
        guard let view = artistView, let runner = artistRunner else { return }
        setArtistDemandRows(of: view)
        guard artistDemand.appeared(id, isShown: true).later else { return }
        Task { await runner.reachedEnd(of: view) }
    }

    /// A new page can put its releases above the rows on the screen. Then no row appears, so the page reads the visible
    /// rows again. A route to a section also reads more pages until the section has a release.
    private func continueArtistReleases() {
        guard let view = artistView, let runner = artistRunner, view.state == .idle, view.hasMore else { return }
        setArtistDemandRows(of: view)
        guard artistDemand.shownAgain().later || (requestedReleaseSection != nil && targetReleaseSection == nil) else { return }
        Task { await runner.reachedEnd(of: view) }
    }

    private func setArtistDemandRows(of view: RecentFeedsView) {
        let displayed = view.sections.flatMap { $0.listedRows(in: view.rows) }
        artistDemand.setRows((displayed.suffix(10) + view.rows.suffix(10)).map(\.id))
    }

    private var earlyRows: [EarlyCoverRow] {
        guard page?.isWithheld != true else { return [] }
        let live = if let follow = liveFollow {
            LiveItemsSection.earlyRows(follows.liveRows(for: follow), section: "live")
        } else { [EarlyCoverRow]() }
        if let works = page?.works {
            let listed = if headerKind == .curator {
                EarlyCoverRow.rows(works.listed, id: \.feedGuid, section: "works") { Cover($0.imageUrl, source: .index) }
            } else {
                works.sections.flatMap { section in
                    let rows = section.listedRows(in: works.listed).map { PhoneListRow(value: $0, id: $0.feedGuid) }
                    return phoneListEarlyCovers(rows, view: section.layout.listView, section: section.earlyCoverSection) {
                        Cover($0.value.imageUrl, source: .index)
                    }
                }
            }
            return live + listed + EarlyCoverRow.rows(works.claims, id: \.feedGuid, section: "claims") {
                Cover($0.imageUrl, source: .index)
            }
        }
        if let page {
            let layout = TrackRowLayout.feedPage(kind: page.kind ?? .release, group: storedRelease?.group ?? page.group)
            return live + EarlyCoverRow.rows(shownRows, id: \.id, section: "tracks", width: TrackRowLayout.coverSize(layout)) {
                Cover($0.row.imageUrl, source: .index)
            }
        }
        return live + (artistView?.sections ?? []).flatMap { section in
            phoneListEarlyCovers(section.listedRows(in: links), view: section.layout.listView, section: section.earlyCoverSection) {
                Cover($0.imageAddress, source: .index)
            }
        }
    }

    private var headerKind: PageKind {
        switch route {
        case .artistName, .artistPublisher: .artist
        case .release, .privateRelease, .libraryShow, .podcast: .release
        case .playlist: .publicPlaylist
        case .curator: .curator
        case .personalPlaylist: .personalPlaylist
        case .search, .singles: .artist
        }
    }

    private var feedPageKind: FeedPageKind {
        switch route {
        case .artistPublisher: .artistPublisher
        case .curator: .curator
        case .playlist: .publicPlaylist
        default: .release
        }
    }

    /// The followed artist of the page. Only this page has a Live section (ADR 0058 item 34).
    private var liveFollow: Follow? {
        guard let follow = route.follow, follow.kind == .artistName || follow.kind == .artistPublisher else { return nil }
        return follows.contains(follow) ? follow : nil
    }

    private func openInformationRoute() {
        guard let informationRoute else { return }
        self.informationRoute = nil
        openBrowserRoute(informationRoute)
    }

    private var actions: PageActions {
        if let page, page.isWithheld, let header = page.header { return header.actions }
        if headerKind == .artist {
            let summary = artistDownloads
            // `canPlay` of the page reads its track rows. An artist page plays its releases, so the header gives the
            // answer (musicindex ADR 0166 R-PAGEHEADER-5 item 2).
            return pageActions(kind: .artist, group: .music,
                               canPlay: page.map { $0.header?.actions.play == .available } ?? !links.isEmpty,
                               hasFunding: !supportLinks.isEmpty, hasInformation: page?.header?.information != nil,
                               trackCount: UInt32(clamping: summary.trackCount), completeTracks: false,
                               downloads: summary.downloads, library: nil, privateFeed: false, language: appLanguage)
        }
        if let page, let header = page.header {
            guard header.kind == .release || header.kind == .publicPlaylist else { return header.actions }
            let trackCount = pageTrackCount
            let tracks = page.rows.filter { !$0.pending }.map { ($0.item?.trackGuid, $0.playBlock) }
            let states = pageDownloads(tracks: tracks, trackCount: trackCount) {
                downloads.state(trackGuid: $0, library: library)
            }
            return pageActions(kind: header.kind, group: pageOpen?.group ?? .music, canPlay: page.canPlay,
                               hasFunding: !header.fundingLinks.isEmpty,
                               hasInformation: header.information != nil,
                               trackCount: UInt32(clamping: trackCount), completeTracks: page.completeTracks,
                               downloads: states,
                               library: pageLibrary, privateFeed: false, language: appLanguage)
        }
        // With no answer of the index, a release of the Library has the actions of its stored tracks.
        let saved = release.map { release in
            pageDownloads(tracks: release.tracks.map { ($0.trackGuid, playBlock(isExplicit: $0.isExplicit)) },
                          trackCount: release.tracks.count) { downloads.state(trackGuid: $0, library: library) }
        }
        return pageActionsWithNoAnswer(kind: headerKind, rows: pageRows.map(\.row), downloads: saved, library: pageLibrary,
                                      group: pageOpen?.group ?? .music)
    }

    private var pageTrackCount: Int { pageRows.count }

    /// The number of tracks that ⋯ reads, so that the button and ⋯ have the same word.
    private var releaseTrackCount: Int {
        pageRows.isEmpty ? route.libraryFeedGuid.map { downloadTracks($0).count } ?? 0 : pageTrackCount
    }

    private func releaseButton(library pageLibrary: PageLibrary, feedGuid: String) -> some View {
        // A saved track that the feed does not have now can also have a download.
        var guids = Set(downloadTracks(feedGuid).map(\.trackGuid))
        guids.formUnion(pageLibrary.inLibrary ? Set((release?.tracks ?? []).map(\.trackGuid)) : pageTrackGuids)
        let states = guids.map { downloads.state(trackGuid: $0, library: library) }
        let state = releaseItemState(inLibrary: pageLibrary.inLibrary, tracks: states)
        return ReleaseStateIcon(state: state, library: pageLibrary, addReason: page?.addReleaseReason,
                                waitReason: downloads.releaseWaitReason(trackGuids: guids),
                                trackCount: releaseTrackCount, perform: menuAction)
    }

    /// The tracks whose downloads the button removes. A saved track can have a download when the release has no audio
    /// address for it now. A page of one track has only that track.
    private func downloadTracks(_ feedGuid: String) -> [LibraryTrack] {
        let saved = library.contents.allTracks.filter { $0.feedGuid == feedGuid }
        if let trackGuid = pageOpen?.trackGuid { return saved.filter { $0.trackGuid == trackGuid } }
        let listed = release?.tracks ?? []
        let guids = Set(listed.map(\.trackGuid))
        return listed + saved.filter { !guids.contains($0.trackGuid) }
    }

    /// Nil for a page that is not a public release page (musicindex ADR 0166 R-PAGEHEADER-1 item 3).
    private var pageLibrary: PageLibrary? {
        route.libraryFeedGuid.map {
            PageLibrary(inLibrary: library.contains(feedGuid: $0), canAdd: page?.canAddRelease == true)
        }
    }

    private var artistDownloads: (trackCount: Int, downloads: PageDownloads) {
        artistPageDownloads(releaseGuids: listedArtistReleaseGuids, releases: library.contents.releases,
                            playBlock: { playBlock(isExplicit: $0.isExplicit) }) {
            downloads.state(trackGuid: $0, library: library)
        }
    }

    private var headerMetadata: String? {
        if case .artistName = route {
            return PageHeaderText.metadata(artistMetadataLine(releases: artistView?.hasMore == false ? Int64(links.count) : nil, language: appLanguage))
        }
        return (page?.header?.metadataLine ?? storedRelease?.storedMetadataLine).map { PageHeaderText.metadata($0) }
    }

    private var supportLinks: [RelaySupportLink] { page?.header?.fundingLinks ?? [] }
    private var artistArtwork: EntityCoverArtwork? {
        guard page?.isWithheld != true else { return nil }
        return switch route {
        case .artistPublisher:
            EntityArtworkInput.publisherArtist(ownImage: page?.header?.imageUrl, works: page?.works).resolve()
        case .artistName:
            EntityArtworkInput.namedArtist(linkImages: links.map(\.imageAddress)).resolve()
        default:
            nil
        }
    }

    private var headerCover: Cover? { pageCovers.first }

    private var pageCovers: [Cover] {
        if let storedRelease { return ([storedRelease.cover] + storedRelease.tracks.map(\.cover)).compactMap { $0 } }
        if let page {
            guard !page.isWithheld else { return [] }
            let addresses = [page.header?.imageUrl] + page.rows.map(\.imageUrl)
                + ((page.works?.listed ?? []) + (page.works?.claims ?? [])).map(\.imageUrl)
            return addresses.compactMap { Cover($0, source: .index) }
        }
        return links.compactMap { Cover($0.imageAddress, source: .index) }
    }
    private var trackSection: TrackSection { TrackSection(kind: headerKind, count: pageRows.count) }
    private var shownRows: [PageTrack] {
        let source = pageRows
        let order = storedRelease == nil ? page?.episodes?.order : nil
        return trackSection.indexes(showsAll: showsAll, reversed: reversed, order: order).map { source[$0] }
    }
    private var overrideTitle: String {
        switch overrideChoice {
        case .amount(let sats): appText("Auto-boost: %@", boostCountText(count: Int64(sats), unit: .sat, language: appLanguage))
        case .never: appText("Auto-boost: Off")
        case nil: appText("Auto-boost")
        }
    }

    private func refreshOverride() {
        overrideChoice = overrideTarget.flatMap { BoostOverrides().choice(for: $0.target) }
    }

    private func menuAction(_ item: PageMenuItem) {
        switch item {
        case .playNext, .addToQueue, .download, .addToPlaylist:
            let action: MoreAction
            switch item {
            case .playNext: action = .playNext
            case .addToQueue: action = .addToQueue
            case .download: action = .download
            default: action = .addToPlaylist
            }
            if headerKind == .artist {
                loadArtistItems { items in
                    addToUpNext(action, items: items, player: player, undoCenter: undoCenter)
                }
            } else { act(action, rows: pageRows, anchorID: nil) }
        case .autoBoost: clear(); showingOverride = true
        case .removeDownloads:
            if headerKind == .artist {
                removeArtistDownloads(item: artistDownloads.trackCount == 1 ? .download : .allDownloads)
            } else if let feedGuid = route.libraryFeedGuid {
                clear()
                selection.end()
                performLibraryAction(.removeDownload, release: nil, tracks: downloadTracks(feedGuid),
                                     titles: [], unit: .release, library: library, downloads: downloads,
                                     undoCenter: undoCenter, removedItem: releaseTrackCount == 1 ? .download : .allDownloads)
            } else {
                act(.removeDownload, rows: pageRows, anchorID: nil,
                    removedItem: pageRows.count > 1 ? .allDownloads : .download)
            }
        case .addToLibrary: act(.addToLibrary, rows: pageRows, anchorID: nil)
        case .stopDownloads: clear(); downloads.stop(pageTrackGuids)
        case .removeFromLibrary: act(.removeFromLibrary, rows: pageRows, anchorID: nil)
        case .supportLinks: clear(); showingSupportLinks = true
        case .select: clear(); selection.start()
        case .reverseOrder: reversed.toggle()
        case .follow: if let releaseFollow { follows.toggle(releaseFollow) }
        case .report: if let reportSubject { report.open(reportSubject) }
        case .share, .deletePlaylist: break
        }
    }

    private func removeArtistDownloads(item: RemovedItem) {
        clear()
        operation = Task { @MainActor in
            let guids = Set(await artistReleaseGuids())
            guard !Task.isCancelled else { return }
            let tracks = library.contents.allTracks.filter { guids.contains($0.feedGuid) }
            performLibraryAction(.removeDownload, release: nil, tracks: tracks, titles: [], unit: .artist,
                                 library: library, downloads: downloads, undoCenter: undoCenter, removedItem: item)
        }
    }

    private func withPagePlayItems(_ perform: @escaping ([QueueItem], String) -> Void) {
        if headerKind == .artist {
            loadArtistItems { perform($0, pageTitle) }
        } else {
            clear()
            perform(pageRows.map(\.row).queue()?.items ?? [], pageTitle)
        }
    }

    private func loadArtistItems(perform: @escaping ([QueueItem]) -> Void) {
        guard !artistLoading else { return }
        clear()
        artistLoading = true
        operation = Task { @MainActor in
            defer { artistLoading = false }
            let releases = await follows.client.loadArtistReleases(await artistReleaseGuids(), explicitItems: explicitItems)
            guard !Task.isCancelled else { return }
            perform(artistPlayItems(releases: releases).compactMap(QueueItem.init))
        }
    }

    private var listedArtistReleaseGuids: [String] {
        if let works = page?.works { return works.listed.map(\.feedGuid) }
        return links.compactMap { link -> String? in
            if case .release(let guid, _, _) = link.route { return guid }
            return nil
        }
    }

    /// Play of an artist uses all releases (ADR 0166 R-PAGEHEADER-5).
    /// The runner loads the remaining releases.
    private func artistReleaseGuids() async -> [String] {
        let shown = listedArtistReleaseGuids
        guard case .artistName(let key, _, _) = route, artistView?.hasMore == true else { return shown }
        let runner = ListRunner(list: RecentFeedsList(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
        await runner.bindFilter(SavedCatalogFilter.shared)
        await runner.follow(.shared)
        let updates = await runner.views
        await runner.send(.open(query: RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)))
        var guids = shown
        // The stream first gives the list before the open. Read the rows only after a request starts and ends.
        var requestSeen = false
        for await view in updates {
            guard !Task.isCancelled else { break }
            switch view.state {
            case .loading, .paused: requestSeen = true; continue
            case .failed: break
            case .idle: guard requestSeen else { continue }
            }
            if view.rows.count >= guids.count { guids = view.rows.map(\.feedGuid) }
            if case .failed = view.state { break }
            // Request a page only when the list can send one. Otherwise no request starts and the loop waits.
            guard view.hasMore, view.canLoadMore else { break }
            requestSeen = false
            await runner.reachedEnd(of: view)
        }
        await runner.send(.closed)
        return guids
    }

    private var pageTitle: String { page?.header?.title ?? storedRelease?.title ?? title }
    /// The Library release that gives the header, the rows and the footer while the index gives no answer (ADR 0044 item 54).
    private var storedRelease: LibraryRelease? { page?.header == nil ? release : nil }
    private var pageRows: [PageTrack] {
        let rows = storedRelease?.storedRows(showExplicit: SavedCatalogFilter.shared.showExplicit) ?? page?.rows ?? []
        return rows.map { PageTrack(row: $0) }
    }
    private var selectable: Set<String> { Set(pageRows.filter { $0.row.item != nil }.map(\.id)) }
    private var selectedRows: [PageTrack] { pageRows.filter { selection.selected.contains($0.id) } }
    private var release: LibraryRelease? {
        guard page?.isWithheld != true, let guid = route.libraryFeedGuid else { return nil }
        return .forActions(feedGuid: guid, page: page, library: library.contents.releases)
    }
    /// The tracks of the page. A release in the Library has them before its page is complete.
    private var pageTrackGuids: Set<String> {
        if let release { return Set(release.tracks.map(\.trackGuid)) }
        return Set(pageRows.compactMap { $0.row.item?.trackGuid })
    }
    /// **More** of one track has no limit. **More** of the header can need the full track list.
    private func moreAllows(_ action: MoreAction, anchorID: String?) -> Bool {
        anchorID != nil || FeedPageView.headerAllows(action, page: page, release: release)
    }

    private func clear() {
        operation?.cancel()
        failure = nil
    }

    /// The page hides explicit tracks, so the app reads the release again to save each track (musicindex ADR 0164
    /// R-EXPLICIT-3 item 10).
    private func addWholeRelease(feedGuid: String, group: MediumGroup, download: Bool, selected: Int) {
        operation = Task { @MainActor in
            do {
                try await addToLibrary(target: .releaseFeed(feedGuid: feedGuid, group: group), client: follows.client,
                                       library: library, downloads: downloads, undoCenter: undoCenter,
                                       download: download, selected: selected)
            } catch {
                // The page shows the error of the Library itself.
                if !Task.isCancelled, library.error == nil { failure = appText("musicindex is not available") }
            }
        }
    }

    private func act(_ action: MoreAction, rows: [PageTrack], anchorID: String?, removedItem: RemovedItem = .download) {
        clear()
        selection.end()
        let items = rows.compactMap(\.row.item).compactMap(QueueItem.init)
        let pageRelease = anchorID == nil ? release : nil
        // The page can change while **More** is open. Do not save a part of a release or of a playlist.
        if !moreAllows(action, anchorID: anchorID) { return }
        // The person selected each row, also a row that is in the Library or that the app cannot play (musicindex ADR 0174
        // R-NOTICE-6 item 3). For Add to Library, one release is one item (item 2). The queue takes no blocked track.
        let selected = pageRelease != nil && action == .addToLibrary ? 1
            : action == .playNext || action == .addToQueue ? rows.count { $0.row.playBlock == nil } : rows.count
        if anchorID == nil, pageRelease == nil, let page, page.savesHiddenTracks(action),
           let feedGuid = route.libraryFeedGuid {
            addWholeRelease(feedGuid: feedGuid, group: page.group, download: action == .download,
                            selected: action == .download ? rows.count : 1)
            return
        }
        operation = Task { @MainActor in
            guard !Task.isCancelled else { return }
            if action == .playNext || action == .addToQueue {
                addToUpNext(action, items: items, selected: selected, player: player, undoCenter: undoCenter)
                return
            }
            let removing = action == .removeFromLibrary
            let affected = items.filter {
                if action == .addToLibrary { return !library.contains(trackGuid: $0.trackGuid) }
                if removing { return library.contains(trackGuid: $0.trackGuid) }
                return true
            }
            guard pageRelease != nil || !affected.isEmpty else { return }
            do {
                let tracks: [LibraryTrack]
                if let pageRelease { tracks = pageRelease.tracks }
                else if let page, page.release != nil {
                    tracks = affected.compactMap { LibraryTrack(item: $0.feedPageItem, page: page) }
                } else if removing || action == .removeDownload || storedRelease != nil {
                    let guids = Set(affected.map(\.trackGuid))
                    tracks = library.contents.allTracks.filter { guids.contains($0.trackGuid) }
                } else {
                    tracks = try await follows.client.libraryTracks(for: affected)
                }
                try Task.checkCancellation()
                if action == .addToPlaylist {
                    playlistItem = LibraryMoreItem(items: .tracks(tracks: tracks), anchorID: anchorID ?? title,
                                                   selected: selected)
                    return
                }
                performLibraryAction(action, release: pageRelease, tracks: tracks,
                                               titles: pageRelease.map { [$0.title] } ?? affected.map(\.title),
                                               unit: pageRelease == nil ? .track : .release,
                                               library: library, downloads: downloads, undoCenter: undoCenter,
                                               removedItem: removedItem, selected: selected)
            } catch {
                if !Task.isCancelled { failure = appText("musicindex is not available") }
            }
        }
    }

    private func load() async {
        clear()
        selection.end()
        showsAll = false
        isLoading = artistView?.rows.isEmpty ?? true
        defer { if !Task.isCancelled { isLoading = false } }
        do {
            if let open = pageOpen {
                if let pageRunner { await pageRunner.send(.closed) }
                guard !Task.isCancelled else { return }
                let runner = ListRunner(list: FeedPage(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
                pageRunner = runner
                await runner.follow(kind: open.kind, feedGuid: open.feedGuid, trackGuid: open.trackGuid, group: open.group,
                                    showExplicit: SavedCatalogFilter.shared.showExplicit, savedItems: library.savedItemsUpdates,
                                    client: follows.client, scene: .shared, preferences: .shared) { view in
                    page = view
                    isLoading = view.header == nil && view.state == .loading
                    if case .failed = view.state { isUnavailable = true } else { isUnavailable = false }
                }
                return
            }
            switch route {
            case .personalPlaylist, .privateRelease, .libraryShow, .search, .release, .playlist, .artistPublisher, .curator, .podcast, .singles:
                break
            case .artistName(let key, _, _):
                let runner: ListRunner<RecentFeedsList>
                if let artistRunner {
                    runner = artistRunner
                } else {
                    let hasList = await waitsForArtistList()
                    try Task.checkCancellation()
                    guard hasList else { return }
                    runner = ListRunner(list: RecentFeedsList(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
                    await runner.bindNodeOptions(follows.client)
                    await runner.bindSelections(.shared)
                    try Task.checkCancellation()
                    artistRunner = runner
                }
                let updates = await runner.views
                await runner.openArtist(key: key, filter: .shared, scene: .shared)
                for await view in updates {
                    guard !Task.isCancelled else { return }
                    artistView = view
                    links = view.rows.map {
                        PageLink(id: $0.id, title: $0.title, route: .release(feedGuid: $0.feedGuid, title: $0.title),
                                 imageAddress: $0.imageUrl, isExplicit: $0.isExplicit, lines: $0.lines)
                    }
                    isLoading = view.rows.isEmpty && view.state == .loading
                    if case .failed = view.state { isUnavailable = true } else { isUnavailable = false }
                }
                return
            }
            isUnavailable = false
        } catch {
            if !Task.isCancelled { isUnavailable = true }
        }
    }

    /// Follows the options read until the node has the list of an artist name (musicindex ADR 0125 R-API-4).
    /// A later good answer, for example after the app comes back, then opens the list. False when the task stops.
    private func waitsForArtistList() async -> Bool {
        // The views end when the node changes. The page stays open in the Library tab, so it then follows the new node.
        while !Task.isCancelled {
            let views = await follows.client.nodeOptionsViews()
            let opening = Task { _ = await follows.client.openNodeOptions() }
            defer { opening.cancel() }
            for await view in views {
                guard !Task.isCancelled else { return false }
                lacksArtistList = view.options.map { !$0.artistNewest } ?? false
                if case .failed(let text, _) = view.state { optionsFailure = text } else { optionsFailure = nil }
                isUnavailable = false
                isLoading = view.options == nil && optionsFailure == nil
                if view.options?.artistNewest == true { return true }
            }
        }
        return false
    }
}

private extension ReleaseSection {
    var earlyCoverSection: String { String(describing: kind) }

    var phoneList: PhoneList {
        switch kind {
        case .albumsAndEps: .albumsAndEps
        case .singles: .singles
        }
    }
}

private struct PageWorksSection<Work, ID: Hashable, Row: View>: View {
    let title: String
    let works: [Work]
    let id: KeyPath<Work, ID>
    var section: ReleaseSection?
    var earlySection = "works"
    var note: String?
    @ViewBuilder let row: (Work, ListView) -> Row
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if section == nil || !works.isEmpty {
            let view = section?.layout.listView ?? .rows
            let coverSection = section?.earlyCoverSection ?? earlySection
            Section {
                if view == .tiles {
                    TileRows(rows: works.map { PhoneListRow(value: $0, id: $0[keyPath: id]) },
                             earlySection: coverSection) { row($0.value, view) }
                } else {
                    ForEach(works, id: id) { work in
                        row(work, view).earlyCoverRow(work[keyPath: id], section: coverSection)
                    }
                }
            } header: {
                if let section {
                    sectionHeading(section).id(section.kind)
                } else {
                    heading
                }
            } footer: {
                if let note { Text(note).foregroundStyle(.textMuted) }
            }
        }
    }

    private func sectionHeading(_ section: ReleaseSection) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0))
            : AnyLayout(HStackLayout())
        return layout {
            heading.frame(maxWidth: .infinity, alignment: .leading)
            if let menu = section.menu {
                CrateListMenu(menu: menu, list: section.phoneList)
            }
        }
    }

    private var heading: some View {
        HStack {
            Text(title)
            if let count = section?.count { Text(count, format: .number.locale(appLocale)) }
        }
        .foregroundStyle(.textMuted)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct PageWorkRow: View {
    let work: PageWork
    let view: ListView

    var body: some View {
        let state = linkStateView(state: work.state, language: appLanguage)
        FollowableRow(follow: work.target.route.follow, surface: .plainRow) {
            LibraryRouteLink(route: work.target.route, view: view) {
                ReleaseRowLabel(route: work.target.route, title: work.title, isExplicit: work.isExplicit,
                                lines: work.line.map { [$0] } ?? [],
                                cover: Cover(work.imageUrl, source: .index),
                                color: ColorTokens.entity(work.line?.dot?.color ?? .feed),
                                addTarget: addTarget, anchorID: work.feedGuid, view: view)
            }
            .buttonStyle(.plain)
            .accessibilityHint(state.helpText)
        }
        .libraryRowFailure(anchorID: work.feedGuid)
    }

    private var addTarget: LibraryAddTarget? {
        if case .release(let guid, _, _) = work.target.route { return .releaseFeed(feedGuid: guid, group: .music) }
        return nil
    }
}

private struct PageTrack: Identifiable, Sendable {
    let row: FeedPageRow
    var id: String { String(row.id) }
}

private struct PageTracksSection: View {
    @EnvironmentObject private var library: LibraryModel
    let rows: [PageTrack]
    /// The loaded page when it is a release page, or nil.
    let releasePage: FeedPageView?
    let state: ListState
    let section: TrackSection
    @Binding var showsAll: Bool
    @Binding var reversed: Bool
    let kind: FeedPageKind
    let group: MediumGroup
    let hasGrayTrack: Bool
    let footer: PageFooter?
    @Binding var selection: ListSelection
    let selectable: Set<String>
    let play: (PageTrack) -> Void
    let perform: (MoreAction, PageTrack) -> Void

    var body: some View {
        let layout = TrackRowLayout.feedPage(kind: kind, group: group)
        let newTracks = kind == .release || kind == .publicPlaylist ? library.contents.lists.new.newTrackGuids : []
        let hasNewTrack = rows.contains { $0.row.item.map { newTracks.contains($0.trackGuid) } == true }
        Section {
            ForEach(rows) { track in
                BrowserTrackRow(row: track.row, group: group, isNew: track.row.item.map { newTracks.contains($0.trackGuid) } == true,
                                hasNewColumn: hasNewTrack,
                                showsLoading: track.row.showsLoading(state: state),
                                text: FeedPageRowText(row: track.row, kind: kind, group: group),
                                addTarget: track.row.item.map { item in
                                    if let releasePage, let track = LibraryTrack(item: item, page: releasePage) {
                                        return .tracks(tracks: [track])
                                    }
                                    return .track(feedGuid: item.feedGuid, trackGuid: item.trackGuid, group: item.group)
                                },
                                selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                play: { play(track) },
                                perform: { perform($0, track) })
                    .earlyCoverRow(track.id, section: "tracks")
            }
            .numberColumn(for: TrackRowLayout.showsNumber(layout) ? rows.map { Int($0.row.id) + 1 } : [])
            if !showsAll, let title = section.showAllTitle {
                Button(title) { showsAll = true }.frame(minHeight: 44)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let footer {
                    if let date = footer.date { Text(PageHeaderText.date(unixSecs: date, part: nil)) }
                    Text(footer.total)
                }
                if let text = TrackSection.footer(hasGrayTrack: hasGrayTrack) { Text(text) }
            }
            .foregroundStyle(.textMuted)
        }
    }
}

/// The Library button of a release page or a show page (musicindex ADR 0179 R-LIBRARY-7).
struct ReleaseStateIcon: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var undoCenter: UndoCenter
    let state: LibraryItemState
    let library: PageLibrary
    var addReason: String? = nil
    var waitReason: String?
    let trackCount: Int
    let perform: (PageMenuItem) -> Void

    var body: some View {
        let button = pageButton(state: .release(state: state, library: library, addReason: addReason,
                                               trackCount: UInt32(clamping: trackCount)), language: appLanguage)
        let control = control(for: button)
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 0) {
                control.frame(height: 64)
                countLine
            }
            .frame(width: 64)
        } else {
            control.frame(width: 64, height: 64)
                .overlay(alignment: .bottom) { countLine }
        }
    }

    private func control(for button: PageButton) -> some View {
        let isAvailable = button.action != .notAvailable
        return Button {
            switch button.action {
            case .addToLibrary: perform(.addToLibrary)
            case .removeFromLibrary: perform(.removeFromLibrary)
            case .removeDownloads: perform(.removeDownloads)
            case .notAvailable: if let reason = button.reason { undoCenter.notice(reason) }
            case .follow, .unfollow: break
            }
        } label: {
            LibraryStatePicture(state: state, showsStop: false)
                .frame(width: 44, height: 44)
                .opacity(isAvailable ? 1 : 0.5)
        }
        .buttonStyle(.round)
        .accessibilityLabel(libraryItemWordWithReason(state: state, reason: waitReason, language: appLanguage))
        .accessibilityValue(isAvailable ? Text(verbatim: "") : Text("Not available"))
        .accessibilityHint(Text(verbatim: button.hint ?? ""))
        .accessibilityIdentifier("releaseState")
    }

    private var countLine: some View {
        Text(" ").font(.caption).hidden()
            .overlay {
                if let count = state.countText {
                    Text(count).font(.caption).monospacedDigit().lineLimit(1).fixedSize().foregroundStyle(state.color)
                }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

private struct BrowserTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @State private var showingMore = false
    let row: FeedPageRow
    let group: MediumGroup
    let isNew: Bool
    /// A track of the list is new. Each row then keeps the space of the dot, so the state icons are in one column.
    let hasNewColumn: Bool
    let showsLoading: Bool
    let text: FeedPageRowText
    let addTarget: LibraryAddTarget?
    let selecting: Bool
    let selected: Bool
    let play: () -> Void
    let perform: (MoreAction) -> Void

    var body: some View {
        let state = row.item.map { downloads.state(trackGuid: $0.trackGuid, library: library) } ?? .notInLibrary
        let track = library.contents.allTracks.first { $0.trackGuid == row.item?.trackGuid }
        let subject = TrackInformationSubject(feedGuid: row.feedGuid, trackGuid: row.trackGuid,
                                              group: row.item?.group ?? group, isPrivate: track?.isPrivate == true)
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            playBlock: row.playBlock, place: .list, state: state, selecting: selecting,
            playable: row.item.flatMap(QueueItem.init) != nil, privateFeed: track?.isPrivate == true, hasGuids: subject != nil
        ), language: appLanguage)
        HStack {
            Button(action: play) {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    TrackRowLabel(feedGuid: row.item?.feedGuid, trackGuid: row.item?.trackGuid, title: text.title, isExplicit: row.isExplicit, lines: row.visibleLines,
                                  cover: Cover(row.imageUrl, source: .index), number: Int(row.id) + 1,
                                  layout: text.layout, listening: row.listening, pending: showsLoading, titleIsMuted: text.titleIsMuted,
                                  addTarget: addTarget, anchorID: String(row.id), more: { showingMore = true }, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .newTrackAccessibilityLabel(isNew: isNew, isExplicit: row.isExplicit, title: text.title,
                                        lines: row.visibleLines)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .disabled(row.item == nil)
            .blockedValue(row.playBlock)
            if !actions.menu.isEmpty { MoreButton { showingMore = true } }
            if hasNewColumn { LibraryNewDot().opacity(isNew ? 1 : 0) }
        }
        .libraryRowFailure(anchorID: String(row.id))
        .grayRow(row.item == nil || row.playBlock != nil)
        .trackRowActions(actions, title: text.title, isPresented: $showingMore,
                         reportSubject: row.item?.reportSubject ?? subject?.reportSubject(title: text.title),
                         informationSubject: subject, isPrivate: track?.isPrivate == true, isEnabled: { action in
            addTarget != nil || !(action == .addToLibrary || (action == .download && state == .notInLibrary))
        }) { action in
            let anchorID = String(row.id)
            if action == .addToLibrary || (action == .download && state == .notInLibrary) {
                if let addTarget {
                    libraryActions?.add(addTarget, anchorID: anchorID, client: follows.client,
                                        library: library, downloads: downloads, undoCenter: undoCenter,
                                        download: action == .download)
                }
            } else if action == .copyRssUrl, let track {
                UIPasteboard.general.string = LibraryMoreItem(track: track, anchorID: anchorID).copyURL
            } else if let mapped = MoreAction(action) {
                perform(mapped)
            }
        }
    }
}
#endif
