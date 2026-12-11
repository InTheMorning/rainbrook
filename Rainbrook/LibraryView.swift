#if os(iOS)
import SwiftUI
import RainbrookCore

@MainActor
struct LibraryView: View {
    let player: RadioPlayer
    @State private var selected = LibraryList.initial
    @State private var showingPrivateFeed = false
    @State private var addedMessage: ActionMessage?

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(selection: $selected, segments: LibraryList.ordered.map { ($0, $0.title) })
                .padding(.horizontal)
            if selected == .playlists {
                PlaylistsView()
            } else {
                LibraryItemsView(list: selected.list, player: player, addedMessage: $addedMessage,
                                 addFeed: { showingPrivateFeed = true }).id(selected)
            }
        }
        .sheet(isPresented: $showingPrivateFeed) {
            PrivateFeedSheet { result in
                selected = .releases
                addedMessage = result
            }
        }
    }
}

@MainActor
private struct LibraryItemsView: View {
    let list: ListID
    let player: RadioPlayer
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @Binding private var addedMessage: ActionMessage?
    let addFeed: () -> Void
    @State private var playlistTracks: [LibraryTrack]?
    @State private var sort: ListSort
    @State private var view: ListView
    @State private var show: ReleaseShow
    @State private var selection = ListSelection()
    @State private var message: ActionMessage?
    @State private var beforeReleases: [LibraryRelease] = []
    @State private var beforeTracks: [LibraryTrack] = []
    private let preferences = ListPreferences()

    init(list: ListID, player: RadioPlayer, addedMessage: Binding<ActionMessage?>, addFeed: @escaping () -> Void) {
        _addedMessage = addedMessage
        self.addFeed = addFeed
        self.list = list
        self.player = player
        _sort = State(initialValue: ListPreferences().sort(for: list))
        _view = State(initialValue: ListPreferences().view(for: list))
        _show = State(initialValue: ListPreferences().show(for: list))
    }

    private var releases: [LibraryRelease] {
        LibraryPresentation.releases(library.contents.lists.releases, show: show) {
            downloads.state(release: $0, library: library)
        }
    }
    private var filterIsEmpty: Bool { list == .releases && show != .all && releases.isEmpty }
    private var tracks: [LibraryTrack] { library.contents.lists.tracks }
    private var artists: [LibraryArtistRow] { library.contents.lists.artists }
    private var sections: [LibrarySection] {
        let index = list == .artists ? 0 : list == .releases ? 1 : 2
        if let message {
            switch message.undo {
            case .library(let before), .download(let before, _):
                return LibraryPresentation.mergeSections(before: before.lists.sections[index],
                                                         current: library.contents.lists.sections[index])
            default: break
            }
        }
        return library.contents.lists.sections[index]
    }
    private var actionUnit: ActionUnit { list == .artists ? .artist : list == .releases ? .release : .track }
    private var selectable: Set<String> {
        if list == .artists { return Set(artists.filter(\.canSelect).map(\.id)) }
        return list == .releases ? Set(releases.filter { !$0.tracks.isEmpty }.map(\.id)) : Set(tracks.map(\.id))
    }

    private var footer: String {
        switch list {
        case .artists: "The artists of the items in your Library and the artists that you follow."
        case .releases: "The releases that you added. A release streams. The icon shows a release that you downloaded for offline play."
        default: "The tracks that you added, alone or with their release. A tap plays the track. A gray track cannot play."
        }
    }

    var body: some View {
        List {
            if list != .artists, let line = FilterStateText.libraryLine(library.contents.lists.missing) {
                Text(line).foregroundStyle(.secondary)
            }
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if list == .artists {
                LibraryListSections(rows: artists, sort: sort, view: view, librarySections: sections, trailingIDs: ["noArtist"],
                                    before: beforeArtists, message: message, undo: undo) { row in
                    LibraryArtistRowView(row: row, view: view, selecting: selection.isActive,
                                     selected: selection.selected.contains(row.id)) {
                        selection.toggle(row.id, selectable: selectable)
                    }
                }
            } else if list == .releases {
                LibraryListSections(rows: releases, sort: sort, view: view, librarySections: sections,
                                    before: beforeReleases, message: message, undo: undo,
                                    lastRowTitle: selection.isActive ? nil : PrivateFeedText.addRow,
                                    lastRowAction: addFeed) { release in
                    LibraryReleaseRow(release: release, view: view, selecting: selection.isActive,
                                      selected: selection.selected.contains(release.id)) {
                        selection.toggle(release.id, selectable: selectable)
                    }
                }
            } else {
                LibraryListSections(rows: tracks, sort: sort, view: view, librarySections: sections,
                                    before: beforeTracks, message: message, undo: undo) { track in
                    LibraryTrackRow(track: track, tracks: tracks, player: player, view: view,
                                    selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                    toggle: { selection.toggle(track.id, selectable: selectable) },
                                    perform: { action in act(action, tracks: [track]) })
                }
                .durationColumn(for: tracks.map { $0.durationSeconds.map(Int.init) })
            }
            Section {
                if filterIsEmpty {
                    Text("No release matches this filter.").foregroundStyle(.secondary)
                    Button("Show All Releases") { showBinding.wrappedValue = .all }
                        .frame(minHeight: 44)
                } else if (list == .artists && artists.isEmpty && message == nil) || (list == .releases && releases.isEmpty && message == nil)
                    || (list == .tracks && tracks.isEmpty && message == nil) {
                    Text("Add a release or a track with More or Select.").foregroundStyle(.secondary)
                }
                if list == .releases && !selection.isActive && releases.isEmpty && message == nil {
                    Button(PrivateFeedText.addRow, action: addFeed)
                        .foregroundStyle(Color(token: ColorTokens.accent))
                        .frame(minHeight: 44)
                }
            } footer: { Text(footer) }
        }
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks, anchorID: playlistTracks.first?.id) { message = $0 }
            }
        }
        .onAppear { library.send(.sort(list: list.libraryList, sort: sort)); showAddedMessage() }
        .onChange(of: addedMessage) { _, _ in showAddedMessage() }
        .clearsActionMessage($message)
        .commitsDownloadDeletions(message, downloads: downloads)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selection.selected.count, unit: actionUnit,
                             isLibrary: true, canAdd: false, canRemove: !selection.selected.isEmpty,
                             canDownload: selectedDownloadTracks.contains { downloads.canDownload($0.trackGuid) },
                             canRemoveDownload: selectedDownloadTracks.contains { downloads.hasDownload($0.trackGuid) },
                             download: { actOnSelection(.download) },
                             removeDownload: { actOnSelection(.removeDownload) },
                             done: { selection.end() }, add: {}, remove: { actOnSelection(.removeFromLibrary) })
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 0) {
                    Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select") {
                        message = nil
                        if selection.isActive { selection.toggleAll(selectable: selectable) }
                        else { selection.start() }
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    ListControls(list: list, sort: $sort, view: $view, show: list == .releases ? showBinding : nil)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task(id: ArtistReadID(follows: follows.list,
                             feedGuids: Set(library.contents.releases.map(\.feedGuid)
                                + library.contents.singleTracks.map(\.feedGuid)))) {
            guard list == .artists else { return }
            await follows.load()
            await library.loadArtists(client: follows.client)
        }
        .task { await follows.load(); await library.refreshPrivateFeeds() }
        .refreshable {
            await library.refreshPrivateFeeds()
            guard list == .artists else { return }
            await library.loadArtists(client: follows.client, refresh: true)
        }
        .onChange(of: sort) { _, value in message = nil; preferences.setSort(value, for: list); library.send(.sort(list: list.libraryList, sort: value)) }
        .onChange(of: view) { _, value in message = nil; preferences.setView(value, for: list) }
        .onChange(of: show) { _, value in preferences.setShow(value, for: list) }
    }

    private func showAddedMessage() {
        guard list == .releases, let addedMessage else { return }
        if let message { downloads.commit(message) }
        show = LibraryPresentation.show(show, keeping: addedMessage.anchorID, shownIDs: releases.map(\.id))
        message = addedMessage
        self.addedMessage = nil
    }

    private var showBinding: Binding<ReleaseShow> {
        Binding {
            show
        } set: { value in
            if let message { downloads.commit(message) }
            message = nil
            selection.end()
            show = value
        }
    }

    private var beforeArtists: [LibraryArtistRow] {
        guard let message else { return [] }
        switch message.undo {
        case .library(let before), .download(let before, _): return before.lists.artists
        default: return []
        }
    }

    private func undo(_ captured: ActionMessage) {
        undoAction(captured, library: library, player: player, playlists: playlists)
        message = nil
    }

    private var selectedDownloadTracks: [LibraryTrack] {
        if list == .artists {
            let feeds = Set(artists.filter { selection.selected.contains($0.id) }.flatMap(\.feedGuids))
            return library.contents.allTracks.filter { feeds.contains($0.feedGuid) }
        }
        if list == .releases {
            return releases.filter { selection.selected.contains($0.id) }.flatMap(\.tracks)
        }
        return tracks.filter { selection.selected.contains($0.id) }
    }

    private func actOnSelection(_ action: MoreAction) {
        let selectedReleases = releases.filter { selection.selected.contains($0.id) }
        let selected = selectedDownloadTracks
        let selectedArtists = artists.filter { selection.selected.contains($0.id) }
        let artistFeeds = Set(selectedArtists.flatMap(\.feedGuids))
        let titles = list == .artists ? selectedArtists.map(\.title)
            : list == .releases ? selectedReleases.map(\.title) : selected.map(\.title)
        let anchor = list == .artists ? selectedArtists.first?.id
            : list == .releases ? selectedReleases.first?.id : selected.first?.id
        beforeReleases = releases
        beforeTracks = tracks
        playlists.message = nil
        if let message { downloads.commit(message) }
        message = nil
        selection.end()
        Task { @MainActor in
            message = libraryActionMessage(action, release: nil, tracks: selected, titles: titles,
                                           unit: actionUnit, anchorID: anchor,
                                           library: library, downloads: downloads,
                                           artistFeedGuids: artistFeeds)
        }
    }

    private func act(_ action: MoreAction, tracks selected: [LibraryTrack]) {
        beforeTracks = tracks
        playlists.message = nil
        if action == .addToPlaylist {
            if let message { downloads.commit(message) }
            message = nil
            playlistTracks = selected
            return
        }
        if let message { downloads.commit(message) }
        message = nil
        selection.end()
        Task { @MainActor in
            if action == .playNext || action == .addToQueue {
                message = queueActionMessage(action, items: selected.map(\.queueItem), titles: selected.map(\.title),
                                             anchorID: selected.first?.id, player: player)
            } else {
                message = libraryActionMessage(action, release: nil, tracks: selected, titles: selected.map(\.title),
                                               unit: .track, anchorID: selected.first?.id,
                                               library: library, downloads: downloads)
            }
        }
    }
}

private struct ArtistReadID: Equatable {
    let follows: [Follow]
    let feedGuids: Set<String>
}

@MainActor
private struct LibraryArtistRowView: View {
    let row: LibraryArtistRow
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void

    var body: some View {
        Group {
            if selecting {
                Button(action: toggle) {
                    HStack {
                        SelectionCircle(selected: selected)
                        label
                    }
                }
                .disabled(!row.canSelect)
                .accessibilityAddTraits(selected ? .isSelected : [])
            } else if let route = row.browserRoute {
                LibraryRouteLink(route: route, view: view) { label }
            } else {
                label
            }
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.title, row.detail].joined(separator: ", "))
    }

    private var label: some View {
        LibraryItemLabel(title: row.title, subtitle: row.detail, cover: row.cover,
                         typeWord: "Artist", color: ColorTokens.artist, date: row.date, view: view,
                         showsTypeDotInRows: true, hollowDot: row.hollowDot)
    }
}

@MainActor
struct LibraryReleaseRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    let release: LibraryRelease
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void
    var matchedTrack: String? = nil

    var body: some View {
        Group {
            if selecting {
                Button(action: toggle) {
                    HStack {
                        SelectionCircle(selected: selected)
                        label
                    }
                }
                .disabled(release.tracks.isEmpty)
                .accessibilityAddTraits(selected ? .isSelected : [])
            } else {
                LibraryRouteLink(route: release.isPrivate
                                 ? BrowserRoute.privateRelease(feedGuid: release.feedGuid, title: release.title)
                                 : BrowserRoute.release(feedGuid: release.feedGuid, title: release.title),
                                 view: view) { label }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(selecting && release.tracks.isEmpty ? .secondary : .primary)
    }

    private var label: some View {
        LibraryItemLabel(title: release.title, subtitle: secondLine,
                         cover: release.cover, typeWord: release.typeWord, color: ColorTokens.feed,
                         date: release.date, view: view,
                         state: downloads.state(release: release, library: library),
                         stateTap: selecting || downloads.state(release: release, library: library).tap == .more ? nil : { tap in
                             switch tap {
                             case .stopDownload: downloads.stop(Set(release.tracks.map(\.trackGuid)))
                             case .retryDownload: _ = downloads.enqueue(release.tracks)
                             case .more: break
                             case .addToLibrary: break
                             }
                         }, isPrivate: release.isPrivate)
    }

    private var secondLine: String {
        let text = PrivateFeedText.row(release).secondLine
        guard let matchedTrack else { return text }
        return "\(text) · track \"\(matchedTrack)\""
    }
}

@MainActor
struct LibraryTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    let track: LibraryTrack
    let tracks: [LibraryTrack]
    let player: RadioPlayer
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void
    let perform: (MoreAction) -> Void
    var contextTitle = "Tracks"
    @State private var showingMore = false

    var body: some View {
        HStack {
            Button {
                if selecting { toggle() }
                else if let index = tracks.firstIndex(where: { $0.id == track.id }) {
                    player.playContext(tracks.map(\.queueItem), at: index, title: contextTitle)
                }
            } label: {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    LibraryItemLabel(title: track.title, subtitle: PrivateFeedText.row(track).secondLine,
                                     cover: track.cover, typeWord: track.isPrivate ? track.typeWord : "Track", color: ColorTokens.track,
                                     date: track.date, view: view, duration: track.durationSeconds.map(Int.init),
                                     state: downloads.state(trackGuid: track.trackGuid, library: library),
                                     stateTap: selecting ? nil : { tap in
                                         switch tap {
                                         case .more: showingMore = true
                                         case .stopDownload: downloads.stop([track.trackGuid])
                                         case .retryDownload: _ = downloads.enqueue([track])
                                         case .addToLibrary: break
                                         }
                                     }, isPrivate: track.isPrivate)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            if !selecting { MoreButton { showingMore = true } }
        }
        .contextMenu {
            if !selecting {
                Button("Play Next") { perform(.playNext) }
                Button("Add to Queue") { perform(.addToQueue) }
            }
        }
        .modifier(MoreSheet(title: track.title, isPresented: $showingMore, canPlay: true,
                            canAdd: false, canRemove: true,
                            canDownload: downloads.canDownload(track.trackGuid),
                            canRemoveDownload: downloads.hasDownload(track.trackGuid),
                            canAddToPlaylist: true,
                            copyURL: { if case .privateFeed(let source) = track.librarySource { source.url } else { nil } }(),
                            perform: perform))
    }
}
#endif
