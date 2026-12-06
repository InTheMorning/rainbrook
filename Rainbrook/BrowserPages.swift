#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct BrowserDestinations: ViewModifier {
    let player: RadioPlayer

    func body(content: Content) -> some View {
        content.navigationDestination(for: BrowserRoute.self) { route in
            if case .personalPlaylist(let id, let name) = route {
                PersonalPlaylistPage(id: id, name: name, player: player)
            } else {
                BrowserPage(route: route, player: player).id(route)
            }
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
                Text("Following").hidden().accessibilityHidden(true)
                Text(selected ? "Following" : "Follow")
            }
            .padding(.horizontal, 8)
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(!follows.isLoaded)
        .accessibilityLabel(selected ? "Following" : "Follow")
        .accessibilityValue(follow.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct BrowserArtwork: View {
    let url: URL?
    var size: CGFloat? = 44

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Image(systemName: "music.note").frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.secondary).background(.quaternary)
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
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
    @State private var context: BrowserContext?
    @State private var links: [PageLink] = []
    @State private var isUnavailable = false
    @State private var isLoading = false

    private struct PageLink: Identifiable {
        let id: String
        let title: String
        let route: BrowserRoute
        let imageURL: URL?
    }

    private var title: String {
        switch route {
        case .artistName(_, let title), .artistPublisher(_, let title), .release(_, let title),
             .playlist(_, let title), .personalPlaylist(_, let title), .curator(_, let title): title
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
            if isUnavailable { Text("musicindex is not available").foregroundStyle(.secondary) }
            if let follow = route.follow { BrowserFollowButton(follow: follow) }
            if case .release(let guid, _) = route {
                ReleaseLibraryAction(inLibrary: library.contents.contains(feedGuid: guid),
                                     canAdd: context?.canPlay == true,
                                     downloadState: release.flatMap { downloads.state(release: $0) },
                                     add: { act(.addToLibrary, rows: pageRows, anchorID: nil) },
                                     more: { openMore(anchorID: nil) })
            }
            if overrideTarget != nil {
                Button { clear(); showingOverride = true } label: {
                    Text("Auto-boost")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if isLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Loading") }
            if let follow = route.follow, follow.kind == .artistName || follow.kind == .artistPublisher {
                LiveItemsSection(title: "Live", rows: follows.liveRows(for: follow), player: player)
            }
            if let context {
                PagePlaybackActions(
                    canPlay: context.canPlay,
                    play: { clear(); player.playContext(context.items, at: 0, title: title) },
                    more: { openMore(anchorID: nil) }
                )
                if let message, message.anchorID == nil {
                    ActionMessageRow(text: message.text) { undo(message) }
                }
                if let failure { ActionMessageRow(text: failure) }
                PageTracksSection(
                    rows: ActionRows.rows(before: beforeRows, after: pageRows, message: message),
                    contents: library.contents, selection: $selection, selectable: selectable,
                    select: {
                        clear()
                        if selection.isActive { selection.toggleAll(selectable: selectable) }
                        else { selection.start() }
                    },
                    play: { track in
                        clear()
                        if selection.isActive { selection.toggle(track.id, selectable: selectable) }
                        else if let index = track.row.contextIndex {
                            player.playContext(context.items, at: index, title: title)
                        }
                    },
                    more: { openMore(anchorID: $0.id) },
                    perform: { action, track in act(action, rows: [track], anchorID: track.id) },
                    undo: undo
                )
            } else {
                ForEach(links) { link in
                    HStack {
                        NavigationLink(value: link.route) {
                            HStack {
                                BrowserArtwork(url: link.imageURL)
                                Text(link.title)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if let follow = link.route.follow { BrowserFollowButton(follow: follow) }
                    }
                }
            }
        }
        .clearsActionMessage($message)
        .commitsDownloadDeletions(message, downloads: downloads)
        .clearsActionMessage($failure)
        .navigationTitle(title)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selection.selected.count, unit: .track,
                             canAdd: selectedRows.contains { row in
                                 row.row.item.map { !library.contents.contains(trackGuid: $0.trackGuid) } ?? false
                             },
                             canRemove: selectedRows.contains { row in
                                 row.row.item.map { library.contents.contains(trackGuid: $0.trackGuid) } ?? false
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
                            canDownload: moreRows.contains { $0.row.item.map { downloads.canDownload($0.trackGuid) } ?? false },
                            canRemoveDownload: moreRows.contains { $0.row.item.map { downloads.hasDownload($0.trackGuid) } ?? false },
                            canAddToPlaylist: !moreRows.compactMap(\.row.item).isEmpty,
                            perform: { act($0, rows: moreRows, anchorID: moreAnchor) }))
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks, anchorID: moreAnchor) { result in
                    message = result
                }
            }
        }
        .onDisappear { operation?.cancel() }
        .sheet(isPresented: $showingOverride) {
            if let overrideTarget { BoostOverrideSheet(targets: [overrideTarget]) }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private var pageRows: [PageTrack] { context?.rows.map { PageTrack(row: $0) } ?? [] }
    private var selectable: Set<String> { Set(pageRows.filter { $0.row.item != nil }.map(\.id)) }
    private var selectedRows: [PageTrack] { pageRows.filter { selection.selected.contains($0.id) } }
    private var moreRows: [PageTrack] { pageRows.filter { moreAnchor == nil || $0.id == moreAnchor } }
    private var moreTitle: String { moreAnchor == nil ? title : moreRows.first?.row.title ?? title }
    private var release: LibraryRelease? {
        guard case .release(let guid, _) = route else { return nil }
        return context.flatMap { LibraryRelease(feedGuid: guid, context: $0) }
            ?? library.contents.releases.first { $0.feedGuid == guid }
    }
    private var canAddMore: Bool {
        if moreAnchor == nil, let release { return !library.contents.contains(feedGuid: release.feedGuid) }
        return moreRows.contains { row in
            row.row.item.map { !library.contents.contains(trackGuid: $0.trackGuid) } ?? false
        }
    }
    private var canRemoveMore: Bool {
        if moreAnchor == nil, let release { return library.contents.contains(feedGuid: release.feedGuid) }
        return moreRows.contains { row in
            row.row.item.map { library.contents.contains(trackGuid: $0.trackGuid) } ?? false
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
        let items = rows.compactMap(\.row.item)
        let pageRelease = anchorID == nil ? release : nil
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
                if action == .addToLibrary { return !library.contents.contains(trackGuid: $0.trackGuid) }
                if removing { return library.contents.contains(trackGuid: $0.trackGuid) }
                return true
            }
            guard pageRelease != nil || !affected.isEmpty else { return }
            do {
                let tracks: [LibraryTrack]
                if let pageRelease { tracks = pageRelease.tracks }
                else if let release = context?.release {
                    tracks = affected.map { LibraryTrack(item: $0, release: release) }
                } else if removing || action == .removeDownload {
                    let guids = Set(affected.map(\.trackGuid))
                    tracks = library.contents.allTracks.filter { guids.contains($0.trackGuid) }
                } else {
                    tracks = try await LibraryTrackSource.tracks(
                        for: affected, client: follows.client, now: ProcessInfo.processInfo.systemUptime
                    )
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
        isLoading = true
        defer { isLoading = false }
        let now = ProcessInfo.processInfo.systemUptime
        do {
            switch route {
            case .personalPlaylist: break
            case .release(let guid, _), .playlist(let guid, _):
                let kind: BrowserContext.Kind
                if case .playlist = route { kind = .playlist } else { kind = .album }
                let loaded = try await BrowserContext.load(kind: kind, feedGuid: guid, client: follows.client, now: now)
                try Task.checkCancellation()
                context = loaded
            case .artistName(let key, _):
                let feeds: [FeedSummaryRow] = try await follows.client.all(.feedsByName(artistKey: key), now: now)
                try Task.checkCancellation()
                links = feeds.map {
                    PageLink(id: $0.feedGuid, title: $0.title, route: .release(feedGuid: $0.feedGuid, title: $0.title),
                             imageURL: $0.imageURL.flatMap(URL.init(string:)))
                }
            case .artistPublisher(let guid, _), .curator(let guid, _):
                let feed: FeedResponse = try await follows.client.object(.feed(guid: guid), now: now)
                try Task.checkCancellation()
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
            }
            isUnavailable = false
        } catch {
            if !Task.isCancelled { isUnavailable = true }
        }
    }
}

private struct PageTrack: Identifiable, Sendable {
    let row: BrowserContext.Row
    var id: String { String(row.id) }
}

private struct PageTracksSection: View {
    @EnvironmentObject private var downloads: DownloadModel
    let rows: [ActionRow<PageTrack>]
    let contents: LibraryContents
    @Binding var selection: ListSelection
    let selectable: Set<String>
    let select: () -> Void
    let play: (PageTrack) -> Void
    let more: (PageTrack) -> Void
    let perform: (MoreAction, PageTrack) -> Void
    let undo: (ActionMessage) -> Void

    var body: some View {
        Section {
            ForEach(rows) { actionRow in
                switch actionRow {
                case .row(let track):
                    BrowserTrackRow(row: track.row,
                                    inLibrary: track.row.item.map { contents.contains(trackGuid: $0.trackGuid) } ?? false,
                                    downloadState: track.row.item.flatMap { downloads.state(trackGuid: $0.trackGuid) },
                                    selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                    play: { play(track) }, more: { more(track) },
                                    perform: { perform($0, track) })
                case .message(let captured, _):
                    ActionMessageRow(text: captured.text) { undo(captured) }
                }
            }
        } header: {
            HStack {
                Text("Tracks")
                Spacer()
                Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select", action: select)
                    .frame(minHeight: 44)
            }
        }
    }
}

struct PagePlaybackActions: View {
    let canPlay: Bool
    let play: () -> Void
    let more: () -> Void

    var body: some View {
        HStack {
            Button(action: play) {
                Label("Play", systemImage: "play.fill").frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canPlay)
            Button("More", action: more).frame(minWidth: 44, minHeight: 44)
        }
    }
}

private struct ReleaseLibraryAction: View {
    let inLibrary: Bool
    let canAdd: Bool
    let downloadState: DownloadDisplay?
    let add: () -> Void
    let more: () -> Void

    var body: some View {
        Button(action: inLibrary ? more : add) {
            Label(inLibrary ? (downloadState?.pageWord ?? "In Library") : "Add to Library",
                  systemImage: inLibrary ? (downloadState?.symbol ?? "checkmark.circle.fill") : "plus.circle")
                .frame(minHeight: 44)
        }
        .disabled(!inLibrary && !canAdd)
    }
}

private struct BrowserTrackRow: View {
    let row: BrowserContext.Row
    let inLibrary: Bool
    let downloadState: DownloadDisplay?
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
                    Text(row.title).multilineTextAlignment(.leading)
                    Spacer()
                    if inLibrary { InLibraryIcon() }
                    if let downloadState { DownloadStateIcon(state: downloadState) }
                    if let duration = row.durationSeconds {
                        Text(PlayTimeText.text(seconds: duration)).monospacedDigit()
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .disabled(row.item == nil)
            if !selecting { MoreButton(action: more) }
        }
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
