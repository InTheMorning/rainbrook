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
                    PrivateReleasePage(feedGuid: guid, title: title, player: player)
                } else {
                    BrowserPage(route: route, player: player).id(route)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
        }
    }
}

@MainActor
struct BrowserFollowButton: View {
    @EnvironmentObject private var follows: FollowsModel
    let follow: Follow

    var body: some View {
        let selected = follows.contains(follow)
        Button { follows.toggle(follow) } label: {
            ZStack {
                Label("Following", systemImage: "checkmark").hidden().accessibilityHidden(true)
                Label(selected ? "Following" : "Follow", systemImage: selected ? "checkmark" : "plus")
            }
            .padding(.horizontal, 8)
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.tinted)
        .disabled(!follows.isLoaded)
        .accessibilityLabel(selected ? "Following" : "Follow")
        .accessibilityValue(follow.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// ADR 0044 item 51: a row link with its **Follow** button. At an accessibility text size, the button is below the link.
@MainActor
struct FollowableRow<Link: View>: View {
    let follow: Follow?
    @ViewBuilder let link: Link
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacks = dynamicTypeSize.isAccessibilitySize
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
                    BrowserFollowButton(follow: follow)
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
        ZStack {
            if let image, loadedCover == cover {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                MarkShape()
                    .fill(Color(token: color).opacity(MarkShape.entityOpacity))
                    .aspectRatio(MarkShape.aspectRatio, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 6))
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
    let route: BrowserRoute
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @State private var playlistTracks: [LibraryTrack]?
    @State private var selection = ListSelection()
    @State private var message: ActionMessage?
    @State private var failure: String?
    @State private var showingMore = false
    @State private var moreAnchor: String?
    @State private var operation: Task<Void, Never>?
    @State private var beforeRows: [PageTrack] = []
    @State private var showingOverride = false
    @State private var overrideChoice: BoostOverrideChoice?
    @State private var showingSupportLinks = false
    @State private var showsAll = false
    @State private var reversed = false
    @State private var pageImageURL: URL?
    @State private var fundingLinks: [RelaySupportLink] = []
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
        case .artistName(_, let title), .artistPublisher(_, let title), .release(_, let title),
             .privateRelease(_, let title), .playlist(_, let title), .personalPlaylist(_, let title), .curator(_, let title): title
        }
    }

    private var overrideTarget: BoostOverrideSheet.Target? {
        switch route {
        case .release(let guid, let name): .init(target: .release(feedGuid: guid), name: name)
        default: nil
        }
    }

    var body: some View {
        List {
            PageHeaderView(kind: headerKind, title: page?.header?.title ?? title,
                           subtitle: page?.header?.subtitle,
                           cover: Cover(page?.header?.imageUrl.flatMap(URL.init(string:)) ?? pageImageURL ?? imageURLs.first, source: .index),
                           covers: imageURLs.compactMap { Cover($0, source: .index) }, typeWord: headerTypeWord) {
                ForEach(Array((page?.header?.actions ?? pageActions(kind: headerKind, canPlay: false,
                                                 hasFunding: !supportLinks.isEmpty)).enumerated()), id: \.offset) { _, action in
                    headerAction(action)
                }
            }
            if let view = artistView, let line = FilterStateText.line(view.filter) { Text(line).foregroundStyle(.secondary) }
            if let page, case .failed(let text) = page.state {
                Text(text).foregroundStyle(.secondary)
            } else if isUnavailable { Text("musicindex is not available").foregroundStyle(.secondary) }
            if let message, message.anchorID == nil {
                ActionMessageRow(text: message.text) { undo(message) }
            }
            if let failure { ActionMessageRow(text: failure) }
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if isLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Loading") }
            if let follow = route.follow, follow.kind == .artistName || follow.kind == .artistPublisher {
                LiveItemsSection(title: "Live", rows: follows.liveRows(for: follow), player: player)
            }
            if let page {
                PageTracksSection(
                    rows: ActionRows.rows(before: beforeRows, after: shownRows, message: message),
                    releaseContext: page.release, state: page.state, section: trackSection, showsAll: $showsAll, reversed: $reversed, kind: page.kind ?? .release,
                    hasGrayTrack: pageRows.contains { $0.row.item == nil && !$0.row.pending },
                    selection: $selection, selectable: selectable,
                    select: {
                        clear()
                        if selection.isActive { selection.toggleAll(selectable: selectable) }
                        else { selection.start() }
                    },
                    play: { track in
                        clear()
                        if selection.isActive { selection.toggle(track.id, selectable: selectable) }
                        else if let index = page.queue.positions[track.row.id] {
                            player.playContext(page.queue.items, at: index, title: title)
                        }
                    },
                    more: { openMore(anchorID: $0.id) },
                    perform: { action, track in act(action, rows: [track], anchorID: track.id) },
                    undo: undo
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
                                                    if case .release(let guid, _) = link.route { return .releaseFeed(feedGuid: guid) }
                                                    return nil
                                                }(), anchorID: link.id)
                            }
                            .buttonStyle(.plain)
                        }
                        .libraryRowMessage(anchorID: link.id)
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
        .libraryRowActionMessages(player: player)
        .clearsActionMessage($message)
        .commitsDownloadDeletions(message, downloads: downloads)
        .clearsActionMessage($failure)
        .navigationTitle(title)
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
        .modifier(MoreSheet(title: moreTitle, isPresented: $showingMore,
                            canPlay: !moreRows.compactMap(\.row.item).isEmpty,
                            canAdd: canAddMore, canRemove: canRemoveMore,
                            canDownload: moreAllows(.download, anchorID: moreAnchor)
                                && moreTrackGuids.contains { downloads.canDownload($0) },
                            canRemoveDownload: moreTrackGuids.contains { downloads.hasDownload($0) },
                            canAddToPlaylist: moreAllows(.addToPlaylist, anchorID: moreAnchor) && !moreTrackGuids.isEmpty,
                            perform: { act($0, rows: moreRows, anchorID: moreAnchor) }))
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks, anchorID: moreAnchor) { result in
                    message = result
                }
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
            switch route {
            case .release(let guid, _), .playlist(let guid, _):
                // A failed page sends its failed request again. Each other state starts a full read.
                // With no runner, the load task has not started the page yet.
                guard let pageRunner else { return }
                for event in ListRunner<FeedPage>.refreshEvents(state: page?.state ?? .idle, kind: feedPageKind, feedGuid: guid) {
                    if case .open = event {
                        await pageRunner.openPage(kind: feedPageKind, feedGuid: guid, client: follows.client)
                    } else { await pageRunner.send(event) }
                }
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
        case .release, .privateRelease: .release
        case .playlist: .publicPlaylist
        case .curator: .curator
        case .personalPlaylist: .personalPlaylist
        }
    }

    private var feedPageKind: FeedPageKind { headerKind == .publicPlaylist ? .publicPlaylist : .release }

    private var headerTypeWord: String? {
        switch headerKind {
        case .artist: "Artist"
        case .curator: "Curator"
        case .personalPlaylist: "Your playlist · on this iPhone"
        case .release, .publicPlaylist: page?.header?.typeWord
        }
    }

    private var supportLinks: [RelaySupportLink] { page?.header?.fundingLinks ?? fundingLinks }
    private var imageURLs: [URL] {
        if let page { return [page.header?.imageUrl.flatMap(URL.init(string:))].compactMap { $0 } + page.rows.compactMap(\.imageURL) }
        return links.compactMap(\.imageURL)
    }
    private var trackSection: TrackSection { TrackSection(count: pageRows.count, reversible: true) }
    private var shownRows: [PageTrack] {
        trackSection.indexes(showsAll: showsAll, reversed: reversed).map { pageRows[$0] }
    }
    private var overrideTitle: String {
        switch overrideChoice {
        case .amount(let sats): "Auto-boost: \(sats) sats"
        case .never: "Auto-boost: Off"
        case nil: "Auto-boost"
        }
    }

    private func refreshOverride() {
        overrideChoice = overrideTarget.flatMap { BoostOverrides().choice(for: $0.target) }
    }

    @ViewBuilder
    private func headerAction(_ action: PageAction) -> some View {
        switch action {
        case .play:
            Button {
                clear()
                if let page { player.playContext(page.items, at: 0, title: title) }
            } label: {
                Label("Play", systemImage: "play.fill").frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(Color.onAccent)
            }
                .buttonStyle(.borderedProminent)
        case .library:
            if case .release(let guid, _) = route {
                ReleaseLibraryAction(state: release.map { downloads.state(release: $0, library: library) }
                                     ?? .release(inLibrary: library.contains(feedGuid: guid), tracks: []),
                                     release: release, canAdd: page?.canAddRelease == true,
                                     add: { act(.addToLibrary, rows: pageRows, anchorID: nil) },
                                     more: { openMore(anchorID: nil) })
            }
        case .follow:
            if let follow = route.follow { BrowserFollowButton(follow: follow) }
        case .autoBoost:
            Button { clear(); showingOverride = true } label: {
                Label(overrideTitle, systemImage: "bolt.fill").frame(minWidth: 44, minHeight: 44)
            }
        case .supportLinks:
            Button { clear(); showingSupportLinks = true } label: {
                Label("Support links", systemImage: "link").frame(minWidth: 44, minHeight: 44)
            }
        case .more:
            Button { openMore(anchorID: nil) } label: {
                Label("More", systemImage: "ellipsis").frame(minWidth: 44, minHeight: 44)
            }
        }
    }

    private var pageRows: [PageTrack] { page?.rows.map { PageTrack(row: $0) } ?? [] }
    private var selectable: Set<String> { Set(pageRows.filter { $0.row.item != nil }.map(\.id)) }
    private var selectedRows: [PageTrack] { pageRows.filter { selection.selected.contains($0.id) } }
    private var moreRows: [PageTrack] { pageRows.filter { moreAnchor == nil || $0.id == moreAnchor } }
    private var moreTitle: String { moreAnchor == nil ? title : moreRows.first?.row.title ?? title }
    private var release: LibraryRelease? {
        guard case .release(let guid, _) = route else { return nil }
        return .forActions(feedGuid: guid, page: page, library: library.contents.releases)
    }
    /// The tracks that the actions of **More** use. A release in the Library has them before its page is complete.
    private var moreTrackGuids: [String] {
        if moreAnchor == nil, let release { return release.tracks.map(\.trackGuid) }
        return moreRows.compactMap(\.row.item?.trackGuid)
    }
    /// **More** of one track has no limit. **More** of the header can need the full track list.
    private func moreAllows(_ action: MoreAction, anchorID: String?) -> Bool {
        anchorID != nil || FeedPageView.headerAllows(action, page: page, release: release)
    }
    private var canAddMore: Bool {
        if !moreAllows(.addToLibrary, anchorID: moreAnchor) { return false }
        if moreAnchor == nil, let release { return !library.contains(feedGuid: release.feedGuid) }
        return moreRows.contains { row in
            row.row.item.map { !library.contains(trackGuid: $0.trackGuid) } ?? false
        }
    }
    private var canRemoveMore: Bool {
        if moreAnchor == nil, let release { return library.contains(feedGuid: release.feedGuid) }
        return moreRows.contains { row in
            row.row.item.map { library.contains(trackGuid: $0.trackGuid) } ?? false
        }
    }

    private func clear() {
        operation?.cancel()
        if let message { downloads.commit(message) }
        message = nil
        failure = nil
        playlists.message = nil
    }

    private func openMore(anchorID: String?) {
        clear()
        moreAnchor = anchorID
        showingMore = true
    }

    private func undo(_ captured: ActionMessage) {
        operation?.cancel()
        undoAction(captured, library: library, player: player, playlists: playlists)
        message = nil
    }

    private func act(_ action: MoreAction, rows: [PageTrack], anchorID: String?) {
        clear()
        selection.end()
        moreAnchor = anchorID
        let items = rows.compactMap(\.row.item).compactMap(QueueItem.init)
        let pageRelease = anchorID == nil ? release : nil
        // The page can change while **More** is open. Do not save a part of a release or of a playlist.
        if !moreAllows(action, anchorID: anchorID) { return }
        beforeRows = pageRows
        operation = Task { @MainActor in
            guard !Task.isCancelled else { return }
            if action == .playNext || action == .addToQueue {
                message = queueActionMessage(action, items: items, titles: items.map(\.title),
                                             anchorID: anchorID, player: player)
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
                else if let release = page?.release {
                    tracks = affected.compactMap { LibraryTrack(item: $0.feedPageItem, release: release) }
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
                message = libraryActionMessage(action, release: pageRelease, tracks: tracks,
                                               titles: pageRelease.map { [$0.title] } ?? affected.map(\.title),
                                               unit: pageRelease == nil ? .track : .release, anchorID: anchorID,
                                               library: library, downloads: downloads)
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
            switch route {
            case .personalPlaylist, .privateRelease: break
            case .release(let guid, _), .playlist(let guid, _):
                if let pageRunner { await pageRunner.send(.closed) }
                let runner = ListRunner(list: FeedPage(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
                pageRunner = runner
                let updates = await runner.views
                await runner.openPage(kind: feedPageKind, feedGuid: guid, client: follows.client)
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
            case .artistPublisher(let guid, _), .curator(let guid, _):
                let feed: FeedResponse = try await follows.client.object(.feed(guid: guid), now: now)
                try Task.checkCancellation()
                pageImageURL = feed.imageURL.flatMap(URL.init(string:))
                fundingLinks = feed.fundingLinks
                let playlist: Bool
                if case .curator = route { playlist = true } else { playlist = false }
                let direction = playlist ? "publisher_to_playlist" : "publisher_to_music"
                var seen = Set<String>()
                links = (feed.publisher ?? []).compactMap { row in
                    guard row.direction == direction, let guid = row.musicFeedGuid, seen.insert(guid).inserted else { return nil }
                    let title = row.remoteFeedTitle ?? guid
                    let destination: BrowserRoute = playlist ? .playlist(feedGuid: guid, title: title) : .release(feedGuid: guid, title: title)
                    return PageLink(id: guid, title: title, route: destination, imageURL: nil)
                }
                // The publisher rows have no image. Read only the feeds that the glow can use.
                for index in links.indices.prefix(ColorTokens.glowCandidates) {
                    let link = links[index]
                    let linkedFeed: FeedResponse?
                    if link.id == guid { linkedFeed = feed }
                    else { linkedFeed = try? await follows.client.object(.feed(guid: link.id), now: now) }
                    try Task.checkCancellation()
                    links[index] = PageLink(id: link.id, title: link.title, route: link.route,
                                                    imageURL: linkedFeed?.imageURL.flatMap(URL.init(string:)))
                }
            }
            isUnavailable = false
        } catch {
            if !Task.isCancelled { isUnavailable = true }
        }
    }
}

private struct PageTrack: Identifiable, Sendable {
    let row: FeedPageRow
    var id: String { String(row.id) }
}

private struct PageTracksSection: View {
    let rows: [ActionRow<PageTrack>]
    let releaseContext: FeedPageRelease?
    let state: ListState
    let section: TrackSection
    @Binding var showsAll: Bool
    @Binding var reversed: Bool
    let kind: FeedPageKind
    let hasGrayTrack: Bool
    @Binding var selection: ListSelection
    let selectable: Set<String>
    let select: () -> Void
    let play: (PageTrack) -> Void
    let more: (PageTrack) -> Void
    let perform: (MoreAction, PageTrack) -> Void
    let undo: (ActionMessage) -> Void

    /// A row that waits for its data counts as a short duration, because its progress view is in the column.
    private var durations: [Int?] {
        rows.map { row in
            guard case .row(let track) = row else { return nil }
            return track.row.pending ? 0 : track.row.durationSecs.map(Int.init)
        }
    }

    var body: some View {
        Section {
            ForEach(rows) { actionRow in
                switch actionRow {
                case .row(let track):
                    BrowserTrackRow(row: track.row, showsLoading: track.row.showsLoading(state: state), text: FeedPageRowText(row: track.row, kind: kind),
                                    addTarget: track.row.item.map { item in
                                        if let releaseContext, let track = LibraryTrack(item: item, release: releaseContext) { return .tracks(tracks: [track]) }
                                        return .track(feedGuid: item.feedGuid, trackGuid: item.trackGuid)
                                    },
                                    selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                    play: { play(track) }, more: { more(track) },
                                    perform: { perform($0, track) })
                case .message(let captured, _):
                    ActionMessageRow(text: captured.text) { undo(captured) }
                }
            }
            .durationColumn(for: durations)
            if !showsAll, let title = section.showAllTitle {
                Button(title) { showsAll = true }.frame(minHeight: 44)
            }
        } header: {
            HStack {
                Text("Tracks")
                Spacer()
                Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select", action: select)
                    .frame(minHeight: 44)
                if section.hasReverse {
                    Button { reversed.toggle() } label: {
                        Image(systemName: "arrow.up.arrow.down").frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(TrackSection.reverseName(kind: kind, reversed: reversed))
                }
            }
        } footer: {
            if let text = TrackSection.footer(hasGrayTrack: hasGrayTrack) { Text(text) }
        }
    }
}

private struct ReleaseLibraryAction: View {
    @EnvironmentObject private var downloads: DownloadModel
    let state: LibraryItemState
    let release: LibraryRelease?
    let canAdd: Bool
    let add: () -> Void
    let more: () -> Void

    var body: some View {
        Button {
            switch state.tap {
            case .addToLibrary: add()
            case .more: more()
            case .stopDownload: downloads.stop(Set(release?.tracks.map(\.trackGuid) ?? []))
            case .retryDownload: _ = downloads.enqueue(release?.tracks ?? [])
            }
        } label: {
            HStack {
                LibraryStatePicture(state: state).accessibilityHidden(true)
                Text(state.pageWord)
            }
            .frame(minHeight: 44)
        }
        .accessibilityLabel(state.word)
        .accessibilityHint(state.tap.hint)
        .disabled(state == .notInLibrary && !canAdd)
    }
}

private struct BrowserTrackRow: View {
    let row: FeedPageRow
    let showsLoading: Bool
    let text: FeedPageRowText
    let addTarget: LibraryAddTarget?
    let selecting: Bool
    let selected: Bool
    let play: () -> Void
    let more: () -> Void
    let perform: (MoreAction) -> Void

    var body: some View {
        HStack {
            Button(action: play) {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    TrackRowLabel(trackGuid: row.item?.trackGuid, title: text.title, subtitle: text.subtitle,
                                  cover: Cover(row.imageURL, source: .index), duration: row.pending ? nil : row.durationSecs.map(Int.init), number: Int(row.id) + 1,
                                  pending: showsLoading, titleIsMuted: text.titleIsMuted, subtitleIsMuted: text.subtitleIsMuted,
                                  addTarget: addTarget, anchorID: String(row.id), more: more, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .disabled(row.item == nil)
            if !selecting { MoreButton(action: more) }
        }
        .libraryRowMessage(anchorID: String(row.id))
        .foregroundStyle(row.item == nil ? .secondary : .primary)
        .contextMenu { if !selecting { queueActions } }
        .swipeActions(edge: .leading) { if !selecting { queueActions } }
    }

    @ViewBuilder
    private var queueActions: some View {
        if row.item != nil {
            Button { perform(.playNext) } label: {
                Label("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button { perform(.addToQueue) } label: {
                Label("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward")
            }
        }
    }
}
#endif
