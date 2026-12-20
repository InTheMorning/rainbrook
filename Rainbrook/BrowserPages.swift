#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

@MainActor
struct BrowserDestinations<MiniPlayerView: View>: ViewModifier {
    let player: RadioPlayer
    /// ADR 0048 item 2: the inset of each page holds the mini player, below the bottom bar of the page.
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
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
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
@MainActor
struct FollowableRow<Link: View>: View {
    let follow: Follow?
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
        // The list selects the separator edge from the button text. The stacked row keeps it at the row text.
        .alignmentGuide(.listRowSeparatorLeading) { stacks ? ItemRow.textInset : $0[.listRowSeparatorLeading] }
    }
}

/// musicindex ADR 0021 R-ART-2 and ADR 0122 R-CLIENT-5: missing art shows the logo shape in the entity color of the
/// item, at each dimension. The shape has no icon and no letters.
struct BrowserArtwork: View {
    let cover: Cover?
    let color: ColorTokens.Pair
    var size: CGFloat? = 44
    @Environment(\.displayScale) private var displayScale
    @State private var measuredWidth: CGFloat = 0
    @State private var image: UIImage?
    @State private var loadedCover: Cover?

    private var request: CoverRequest? {
        guard let cover, let width = size ?? (measuredWidth > 0 ? measuredWidth : nil) else { return nil }
        return CoverRequest(cover: cover, side: CoverSide.side(forPixels: Double(width * displayScale)))
    }

    var body: some View {
        // Tile task 001: the box is the base, and the image is an overlay on it. Thus a wide or tall cover fills
        // the box and does not make it larger. Without a size, the box is a square at the proposed width.
        box
            .overlay {
                if let image, loadedCover == cover {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    MarkShape()
                        .fill(Color(token: color).opacity(MarkShape.entityOpacity))
                        .aspectRatio(MarkShape.aspectRatio, contentMode: .fit)
                }
            }
            .clipped()
            .artCorners()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { measuredWidth = $0 }
            .task(id: request) {
                guard let request else { return }
                let loaded = await ArtworkLoader.shared.cover(request)
                guard !Task.isCancelled else { return }
                image = loaded
                loadedCover = request.cover
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder private var box: some View {
        if let size {
            Color.clear.frame(width: size, height: size)
        } else {
            Color.clear.aspectRatio(1, contentMode: .fit)
        }
    }
}

/// The Music Index mark of `brand/musicindex-mark-shape.svg` in musicindex-assets, cropped to its box of 735 by 681.
struct MarkShape: Shape {
    /// The width of the box divided by its height.
    static let aspectRatio: CGFloat = 735.0 / 681.0
    /// The site mixes 45 percent of the entity color with its surface color.
    static let entityOpacity = 0.45

    private static let parts: [[(CGFloat, CGFloat)]] = [
        [(132, 274), (177, 274), (249, 304), (249, 841), (132, 841)],
        [(339, 160), (489, 160), (657, 280), (657, 841), (546, 841), (546, 388), (456, 331), (456, 841), (339, 841)],
        [(867, 250), (867, 790), (759, 841), (750, 841), (750, 304), (858, 250)]
    ]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for part in Self.parts {
            let points = part.map { x, y in
                CGPoint(x: rect.minX + (x - 132) / 735 * rect.width, y: rect.minY + (y - 160) / 681 * rect.height)
            }
            path.addLines(points)
            path.closeSubpath()
        }
        return path
    }
}

@MainActor
private struct BrowserPage: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let route: BrowserRoute
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var library: LibraryModel
    @State private var playlistTracks: [LibraryTrack]?
    @State private var selection = ListSelection()
    @State private var failure: String?
    @State private var showingMore = false
    @State private var operation: Task<Void, Never>?
    @State private var showingOverride = false
    @State private var overrideChoice: BoostOverrideChoice?
    @State private var showingSupportLinks = false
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
    @State private var isLoading = false

    /// A new value starts the load again: a changed saved filter, or a refresh before the node answered.
    private struct LoadID: Hashable {
        let filter: ListFilter?
        let revision: Int
    }

    private struct PageLink: Identifiable {
        let id: String
        let title: String
        let route: BrowserRoute
        let imageURL: URL?
    }

    private var title: String {
        switch route {
        case .search(let query): query
        case .artistName(_, let title), .artistPublisher(_, let title), .release(_, let title),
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
        case .release(let guid, _), .playlist(let guid, _), .artistPublisher(let guid, _), .curator(let guid, _):
            return (feedPageKind, guid, nil, .music)
        case .podcast(let target):
            guard case .open(let kind, let guid, let trackGuid, let group)? = rowTargetPageOpen(target: target) else { return nil }
            return (kind, guid, trackGuid, group)
        case .artistName, .privateRelease, .libraryShow, .personalPlaylist, .search:
            return nil
        }
    }

    private var overrideTarget: BoostOverrideSheet.Target? {
        switch route {
        case .release(let guid, let name): .init(target: .release(feedGuid: guid), name: name)
        default: nil
        }
    }

    var body: some View {
        let actions = actions
        List {
            PageHeaderView(kind: headerKind, title: page?.header?.title ?? title,
                           subtitle: page?.header?.subtitle,
                           cover: Cover(page?.header?.imageUrl.flatMap(URL.init(string:)) ?? imageURLs.first, source: .index),
                           covers: imageURLs.compactMap { Cover($0, source: .index) },
                           metadata: headerMetadata, description: page?.header?.description,
                           titleVisible: $headerTitleVisible) {
                PageActionRow(playState: actions.play, loading: artistLoading,
                              play: { playPage(shuffled: false) }, shuffle: { playPage(shuffled: true) }) {
                    if actions.right == .library, let guid = route.libraryFeedGuid {
                        ReleaseLibraryAction(state: release.map { downloads.state(release: $0, library: library) }
                                             ?? releaseItemState(inLibrary: library.contains(feedGuid: guid), tracks: []),
                                             release: release, canAdd: page?.canAddRelease == true,
                                             add: { act(.addToLibrary, rows: pageRows, anchorID: nil) },
                                             more: { openMore() })
                    } else if actions.right == .follow, let follow = route.follow {
                        BrowserFollowButton(follow: follow, circular: true)
                    } else { Color.clear }
                }
            }
            if let view = artistView, let line = FilterStateText.line(view.filter) { Text(line).foregroundStyle(.secondary) }
            if let page, case .failed(let text) = page.state {
                Text(text).foregroundStyle(.secondary)
            } else if isUnavailable { Text("musicindex is not available").foregroundStyle(.secondary) }

            if let failure { Text(failure).onAppear { AccessibilityNotification.Announcement(failure).post() } }
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if isLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Loading") }
            if let follow = route.follow, follow.kind == .artistName || follow.kind == .artistPublisher {
                LiveItemsSection(title: "Live", rows: follows.liveRows(for: follow), player: player)
            }
            if let works = page?.works {
                PageWorksSection(title: headerKind == .curator ? "Playlists" : "Releases", works: works.listed)
                if !works.claims.isEmpty {
                    PageWorksSection(title: "Claims", works: works.claims,
                                     note: linkStateView(state: .claim).helpText)
                }
            } else if let page {
                PageTracksSection(
                    rows: shownRows,
                    releasePage: page.release == nil ? nil : page, state: page.state, section: trackSection, showsAll: $showsAll, reversed: $reversed, kind: page.kind ?? .release,
                    hasGrayTrack: pageRows.contains { $0.row.item == nil && !$0.row.pending }, footer: page.footer,
                    selection: $selection, selectable: selectable,
                    play: { track in
                        clear()
                        if selection.isActive { selection.toggle(track.id, selectable: selectable) }
                        else if let index = page.queue.positions[track.row.id] {
                            player.playContext(page.queue.items, at: index, title: title)
                        }
                    },
                    perform: { action, track in act(action, rows: [track], anchorID: track.id) }
                )
            } else {
                Section(headerKind == .curator ? "Playlists" : "Releases") {
                    ForEach(links) { link in
                        FollowableRow(follow: link.route.follow) {
                            NavigationLink(value: link.route) {
                                ReleaseRowLabel(route: link.route, title: link.title, subtitle: "",
                                                cover: Cover(link.imageURL, source: .index),
                                                color: headerKind == .curator ? ColorTokens.playlist : ColorTokens.feed,
                                                addTarget: {
                                                    if case .release(let guid, _) = link.route { return .releaseFeed(feedGuid: guid, group: .music) }
                                                    return nil
                                                }(), anchorID: link.id)
                            }
                            .buttonStyle(.plain)
                        }
                        .libraryRowFailure(anchorID: link.id)
                        .onAppear {
                            if let view = artistView, let runner = artistRunner,
                               view.rows.suffix(10).contains(where: { $0.id == link.id }) {
                                Task { await runner.reachedEnd(of: view) }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .libraryRowActions(player: player)
        .navigationTitle(PageHeaderText.barTitle(pageTitle: page?.header?.title ?? title, headerTitleVisible: headerTitleVisible) ?? "")
        .toolbarRole(.editor)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if selection.isActive {
                    Button(selection.toggleAllTitle(selectable: selectable)) { selection.toggleAll(selectable: selectable) }
                } else {
                    PageHeaderMenu(actions: actions, overrideTitle: overrideTitle,
                                   reverse: trackSection.reverseItem(reversed: reversed), perform: menuAction)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selection.selected.count, unit: .track,
                             canAdd: selectedRows.contains { row in
                                 row.row.item.map { !library.contains(trackGuid: $0.trackGuid) } ?? false
                             },
                             canRemove: selectedRows.contains { row in
                                 row.row.item.map { library.contains(trackGuid: $0.trackGuid) } ?? false
                             },
                             canDownload: selectedRows.contains { row in
                                 row.row.item.map { downloads.canDownload($0.trackGuid) } ?? false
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
        .modifier(MoreSheet(title: title, isPresented: $showingMore,
                            canPlay: !pageRows.compactMap(\.row.item).isEmpty,
                            canAdd: canAddMore, canRemove: canRemoveMore,
                            canDownload: moreAllows(.download, anchorID: nil)
                                && moreTrackGuids.contains { downloads.canDownload($0) },
                            canRemoveDownload: moreTrackGuids.contains { downloads.hasDownload($0) },
                            canAddToPlaylist: moreAllows(.addToPlaylist, anchorID: nil) && !moreTrackGuids.isEmpty,
                            perform: { act($0, rows: pageRows, anchorID: nil) }))
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks) {}
            }
        }
        .onDisappear {
            operation?.cancel()
            if let pageRunner { Task { await pageRunner.send(.closed) } }
        }
        .sheet(isPresented: $showingSupportLinks) {
            SupportLinksSheet(title: title, links: supportLinks)
        }
        .sheet(isPresented: $showingOverride, onDismiss: refreshOverride) {
            if let overrideTarget { BoostOverrideSheet(targets: [overrideTarget]) }
        }
        .task(id: LoadID(filter: SavedCatalogFilter.shared.filter, revision: loadRevision)) { refreshOverride(); await load() }
        .refreshable {
            if let open = pageOpen {
                // A failed page sends its failed request again. Each other state starts a full read.
                // With no runner, the load task has not started the page yet.
                guard let pageRunner else { return }
                for event in ListRunner<FeedPage>.refreshEvents(state: page?.state ?? .idle, kind: open.kind,
                                                                feedGuid: open.feedGuid, trackGuid: open.trackGuid,
                                                                group: open.group) {
                    if case .open = event {
                        await pageRunner.openPage(kind: open.kind, feedGuid: open.feedGuid, trackGuid: open.trackGuid,
                                                  group: open.group, client: follows.client)
                    } else { await pageRunner.send(event) }
                }
                return
            }
            switch route {
            case .artistName(let key, _):
                guard let artistRunner else { loadRevision += 1; return }
                await artistRunner.send(.closed)
                await artistRunner.send(.open(query: RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)))
            default: await load()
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
        case .search: .artist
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

    private var actions: PageActions {
        if let page, let header = page.header {
            guard header.kind == .release || header.kind == .publicPlaylist else { return header.actions }
            let trackCount = page.rows.count
            let trackGuids = page.rows.filter { !$0.pending }.map(\.item?.trackGuid)
            let states = pageDownloads(trackGuids: trackGuids, trackCount: trackCount) {
                downloads.state(trackGuid: $0, library: library)
            }
            return pageActions(kind: header.kind, canPlay: page.canPlay, hasFunding: !header.fundingLinks.isEmpty,
                               trackCount: UInt32(clamping: trackCount), downloads: states)
        }
        return pageActions(kind: headerKind, canPlay: headerKind == .artist && !links.isEmpty,
                           hasFunding: !supportLinks.isEmpty, trackCount: UInt32(clamping: pageRows.count))
    }

    private var headerMetadata: String? {
        if case .artistName = route {
            return PageHeaderText.metadata(artistMetadataLine(releases: artistView?.hasMore == false ? Int64(links.count) : nil))
        }
        return page?.header?.metadataLine.map { PageHeaderText.metadata($0) }
    }

    private var supportLinks: [RelaySupportLink] { page?.header?.fundingLinks ?? [] }
    private var imageURLs: [URL] {
        if let page { return [page.header?.imageUrl.flatMap(URL.init(string:))].compactMap { $0 } + page.rows.compactMap(\.imageURL)
            + ((page.works?.listed ?? []) + (page.works?.claims ?? [])).compactMap { $0.imageUrl.flatMap(URL.init(string:)) } }
        return links.compactMap(\.imageURL)
    }
    private var trackSection: TrackSection { TrackSection(kind: headerKind, count: pageRows.count) }
    private var shownRows: [PageTrack] {
        trackSection.indexes(showsAll: showsAll, reversed: reversed).map { pageRows[$0] }
    }
    private var overrideTitle: String {
        switch overrideChoice {
        case .amount(let sats): "Auto-boost: \(boostCountText(count: Int64(sats), singular: "sat", plural: "sats"))"
        case .never: "Auto-boost: Off"
        case nil: "Auto-boost"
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
        case .removeDownloads: act(.removeDownload, rows: pageRows, anchorID: nil)
        case .supportLinks: clear(); showingSupportLinks = true
        case .select: clear(); selection.start()
        case .reverseOrder: reversed.toggle()
        case .share: break
        }
    }

    private func playPage(shuffled: Bool) {
        guard !artistLoading else { return }
        clear()
        let start: ([QueueItem]) -> Void = { items in
            let ordered = shuffled
                ? shuffleOrder(count: UInt32(items.count), seed: UInt64.random(in: .min ... .max)).map { items[Int($0)] }
                : items
            player.playContext(ordered, at: 0, title: title)
        }
        if headerKind == .artist { loadArtistItems(perform: start) }
        else { start(page?.items ?? []) }
    }

    private func loadArtistItems(perform: @escaping ([QueueItem]) -> Void) {
        guard !artistLoading else { return }
        clear()
        artistLoading = true
        operation = Task { @MainActor in
            defer { artistLoading = false }
            var releases: [ArtistRelease] = []
            for guid in await artistReleaseGuids() {
                guard !Task.isCancelled else { return }
                let runner = ListRunner(list: FeedPage(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
                if let view = try? await runner.resolved(kind: .release, feedGuid: guid, group: .music, client: follows.client) {
                    releases.append(ArtistRelease(releaseDate: view.release?.releaseDate,
                                                  items: view.rows.compactMap(\.item)))
                }
                await runner.send(.closed)
            }
            guard !Task.isCancelled else { return }
            perform(artistPlayItems(releases: releases).compactMap(QueueItem.init))
        }
    }

    /// ADR 0142 R-PAGEHEADER-5: Play of an artist uses all releases. The page shows only the loaded part of the
    /// artist list, so a separate runner loads each page of the list before Play starts.
    private func artistReleaseGuids() async -> [String] {
        if let works = page?.works { return works.listed.map(\.feedGuid) }
        let shown = links.compactMap { link -> String? in
            if case .release(let guid, _) = link.route { return guid }
            return nil
        }
        guard case .artistName(let key, _) = route, artistView?.hasMore == true else { return shown }
        let runner = ListRunner(list: RecentFeedsList(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
        await runner.bindFilter(SavedCatalogFilter.shared)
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

    private var pageRows: [PageTrack] { page?.rows.map { PageTrack(row: $0) } ?? [] }
    private var selectable: Set<String> { Set(pageRows.filter { $0.row.item != nil }.map(\.id)) }
    private var selectedRows: [PageTrack] { pageRows.filter { selection.selected.contains($0.id) } }
    private var release: LibraryRelease? {
        guard let guid = route.libraryFeedGuid else { return nil }
        return .forActions(feedGuid: guid, page: page, library: library.contents.releases)
    }
    /// The tracks that the actions of **More** use. A release in the Library has them before its page is complete.
    private var moreTrackGuids: [String] {
        if let release { return release.tracks.map(\.trackGuid) }
        return pageRows.compactMap(\.row.item?.trackGuid)
    }
    /// **More** of one track has no limit. **More** of the header can need the full track list.
    private func moreAllows(_ action: MoreAction, anchorID: String?) -> Bool {
        anchorID != nil || FeedPageView.headerAllows(action, page: page, release: release)
    }
    private var canAddMore: Bool {
        if !moreAllows(.addToLibrary, anchorID: nil) { return false }
        if let release { return !library.contains(feedGuid: release.feedGuid) }
        return pageRows.contains { row in
            row.row.item.map { !library.contains(trackGuid: $0.trackGuid) } ?? false
        }
    }
    private var canRemoveMore: Bool {
        if let release { return library.contains(feedGuid: release.feedGuid) }
        return pageRows.contains { row in
            row.row.item.map { library.contains(trackGuid: $0.trackGuid) } ?? false
        }
    }

    private func clear() {
        operation?.cancel()
        failure = nil
    }

    private func openMore() {
        clear()
        showingMore = true
    }

    private func act(_ action: MoreAction, rows: [PageTrack], anchorID: String?) {
        clear()
        selection.end()
        let items = rows.compactMap(\.row.item).compactMap(QueueItem.init)
        let pageRelease = anchorID == nil ? release : nil
        // The page can change while **More** is open. Do not save a part of a release or of a playlist.
        if !moreAllows(action, anchorID: anchorID) { return }
        operation = Task { @MainActor in
            guard !Task.isCancelled else { return }
            if action == .playNext || action == .addToQueue {
                addToUpNext(action, items: items, player: player, undoCenter: undoCenter)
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
                } else if removing || action == .removeDownload {
                    let guids = Set(affected.map(\.trackGuid))
                    tracks = library.contents.allTracks.filter { guids.contains($0.trackGuid) }
                } else {
                    tracks = try await follows.client.libraryTracks(for: affected)
                }
                try Task.checkCancellation()
                if action == .addToPlaylist {
                    playlistTracks = tracks
                    return
                }
                performLibraryAction(action, release: pageRelease, tracks: tracks,
                                               titles: pageRelease.map { [$0.title] } ?? affected.map(\.title),
                                               unit: pageRelease == nil ? .track : .release,
                                               library: library, downloads: downloads, undoCenter: undoCenter)
            } catch {
                if !Task.isCancelled { failure = "musicindex is not available" }
            }
        }
    }

    private func load() async {
        clear()
        selection.end()
        showsAll = false
        isLoading = artistView?.rows.isEmpty ?? true
        defer { isLoading = false }
        let now = ProcessInfo.processInfo.systemUptime
        do {
            if let open = pageOpen {
                if let pageRunner { await pageRunner.send(.closed) }
                let runner = ListRunner(list: FeedPage(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
                pageRunner = runner
                let updates = await runner.views
                await runner.openPage(kind: open.kind, feedGuid: open.feedGuid, trackGuid: open.trackGuid,
                                      group: open.group, client: follows.client)
                await withTaskCancellationHandler {
                    for await view in updates {
                        guard !Task.isCancelled else { break }
                        page = view
                        isLoading = view.header == nil && view.state == .loading
                        if case .failed = view.state { isUnavailable = true } else { isUnavailable = false }
                    }
                } onCancel: {
                    Task { await runner.send(.closed) }
                }
                await runner.send(.closed)
                return
            }
            switch route {
            case .personalPlaylist, .privateRelease, .libraryShow, .search, .release, .playlist, .artistPublisher, .curator, .podcast:
                break
            case .artistName(let key, _):
                let runner: ListRunner<RecentFeedsList>
                if let artistRunner {
                    runner = artistRunner
                } else {
                    let options = await follows.client.readNodeOptions(now: now)
                    try Task.checkCancellation()
                    guard options.artistNewest else { isUnavailable = true; return }
                    runner = ListRunner(list: RecentFeedsList(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
                    artistRunner = runner
                    await runner.bindFilter(SavedCatalogFilter.shared)
                }
                let updates = await runner.views
                await runner.send(.open(query: RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)))
                for await view in updates {
                    guard !Task.isCancelled else { return }
                    artistView = view
                    links = view.rows.map {
                        PageLink(id: $0.id, title: $0.title, route: .release(feedGuid: $0.feedGuid, title: $0.title),
                                 imageURL: $0.imageUrl.flatMap(URL.init(string:)))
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
}

private struct PageWorksSection: View {
    let title: String
    let works: [PageWork]
    var note: String? = nil

    var body: some View {
        Section {
            ForEach(works, id: \.feedGuid) { work in
                PageWorkRow(work: work)
            }
        } header: {
            Text(title)
        } footer: {
            if let note { Text(note).foregroundStyle(.secondary) }
        }
    }
}

private struct PageWorkRow: View {
    let work: PageWork

    var body: some View {
        let state = linkStateView(state: work.state)
        FollowableRow(follow: work.target.route.follow) {
            NavigationLink(value: work.target.route) {
                ReleaseRowLabel(route: work.target.route, title: work.title,
                                subtitle: work.rowText,
                                cover: Cover(work.imageUrl.flatMap(URL.init(string:)), source: .index),
                                color: ColorTokens.entity(work.dot),
                                showsTypeDotInRows: true, marker: rowLinkMarker(state: work.state, hollow: work.hollow), subtitleIsMuted: true,
                                addTarget: addTarget, anchorID: work.feedGuid)
            }
            .buttonStyle(.plain)
            .accessibilityHint(state.helpText)
        }
        .libraryRowFailure(anchorID: work.feedGuid)
    }

    private var addTarget: LibraryAddTarget? {
        if case .release(let guid, _) = work.target.route { return .releaseFeed(feedGuid: guid, group: .music) }
        return nil
    }
}

private struct PageTrack: Identifiable, Sendable {
    let row: FeedPageRow
    var id: String { String(row.id) }
}

private struct PageTracksSection: View {
    let rows: [PageTrack]
    /// The loaded page when it is a release page, or nil.
    let releasePage: FeedPageView?
    let state: ListState
    let section: TrackSection
    @Binding var showsAll: Bool
    @Binding var reversed: Bool
    let kind: FeedPageKind
    let hasGrayTrack: Bool
    let footer: PageFooter?
    @Binding var selection: ListSelection
    let selectable: Set<String>
    let play: (PageTrack) -> Void
    let perform: (MoreAction, PageTrack) -> Void

    var body: some View {
        Section {
            ForEach(rows) { track in
                BrowserTrackRow(row: track.row, showsLoading: track.row.showsLoading(state: state), text: FeedPageRowText(row: track.row, kind: kind),
                                addTarget: track.row.item.map { item in
                                    if let releasePage, let track = LibraryTrack(item: item, page: releasePage) {
                                        return .tracks(tracks: [track])
                                    }
                                    return .track(feedGuid: item.feedGuid, trackGuid: item.trackGuid, group: item.group)
                                },
                                selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                play: { play(track) },
                                perform: { perform($0, track) })
            }
            .numberColumn(for: kind == .release ? rows.map { Int($0.row.id) + 1 } : [])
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
            .foregroundStyle(.secondary)
        }
    }
}

struct ReleaseLibraryAction: View {
    @EnvironmentObject private var downloads: DownloadModel
    let state: LibraryItemState
    let release: LibraryRelease?
    let canAdd: Bool
    let add: () -> Void
    let more: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let count = state.countText {
                countLabel(count).hidden().accessibilityHidden(true)
            }
            button
            if let count = state.countText {
                countLabel(count).accessibilityHidden(true)
            }
        }
    }

    private func countLabel(_ count: String) -> some View {
        Text(count).font(.caption).monospacedDigit().lineLimit(1).fixedSize()
            .foregroundStyle(state.color)
    }

    private var button: some View {
        Button {
            switch libraryItemTap(state: state) {
            case .addToLibrary: add()
            case .more: more()
            case .stopDownload: downloads.stop(Set(release?.tracks.map(\.trackGuid) ?? []))
            case .retryDownload: _ = downloads.enqueue(release?.tracks ?? [])
            }
        } label: {
            LibraryStatePicture(state: state).accessibilityHidden(true)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .accessibilityLabel(libraryItemWord(state: state))
        .accessibilityHint(libraryItemTap(state: state).hint)
        .disabled(state == .notInLibrary && !canAdd)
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
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            place: .list, state: state, selecting: selecting,
            playable: row.item.flatMap(QueueItem.init) != nil, privateFeed: track?.isPrivate == true
        ))
        HStack {
            Button(action: play) {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    TrackRowLabel(trackGuid: row.item?.trackGuid, title: text.title, subtitle: text.subtitle,
                                  cover: Cover(row.imageURL, source: .index), duration: row.pending ? nil : row.durationSecs.map(Int.init), number: Int(row.id) + 1,
                                  layout: text.layout, pending: showsLoading, titleIsMuted: text.titleIsMuted, subtitleIsMuted: text.subtitleIsMuted,
                                  addTarget: addTarget, anchorID: String(row.id), more: { showingMore = true }, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .disabled(row.item == nil)
            if !actions.menu.isEmpty { MoreButton { showingMore = true } }
        }
        .libraryRowFailure(anchorID: String(row.id))
        .foregroundStyle(row.item == nil ? .secondary : .primary)
        .trackRowActions(actions, title: text.title, isPresented: $showingMore, isEnabled: { action in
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
