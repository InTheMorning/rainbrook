#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct LibraryView: View {
    let player: RadioPlayer
    @State private var selected = ListID.artists

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(selection: $selected, segments: [
                (.artists, "Artists"), (.releases, "Releases"), (.tracks, "Tracks")
            ])
            .padding(.horizontal)
            LibrarySegment(list: selected, player: player).id(selected)
        }
    }
}

@MainActor
private struct LibrarySegment: View {
    let list: ListID
    let player: RadioPlayer
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @State private var playlistTracks: [LibraryTrack]?
    @State private var sort: ListSort
    @State private var view: ListView
    @State private var selection = ListSelection()
    @State private var message: ActionMessage?
    @State private var beforeReleases: [LibraryRelease] = []
    @State private var beforeTracks: [LibraryTrack] = []
    private let preferences = ListPreferences()

    init(list: ListID, player: RadioPlayer) {
        self.list = list
        self.player = player
        _sort = State(initialValue: ListPreferences().sort(for: list))
        _view = State(initialValue: ListPreferences().view(for: list))
    }

    private var releases: [LibraryRelease] { LibraryLists.releases(library.contents, sort: sort) }
    private var tracks: [LibraryTrack] { LibraryLists.tracks(library.contents, sort: sort) }
    private var selectable: Set<String> {
        list == .releases ? Set(releases.filter { !$0.tracks.isEmpty }.map(\.id)) : Set(tracks.map(\.id))
    }

    private var footer: String {
        switch list {
        case .artists: "The artists of the items in your Library and the artists that you follow."
        case .releases: "The releases that you added. A release streams. The icon shows a release that you downloaded for offline play."
        default: "The tracks that you added, alone or with their release. A tap plays the track. A gray track cannot play."
        }
    }

    var body: some View {
        let artists = LibraryLists.artists(follows.list, sort: sort)
        List {
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if list == .artists {
                LibraryListSections(rows: artists, sort: sort, view: view) { row in
                    FollowListRow(row: row, view: view)
                }
            } else if list == .releases {
                LibraryListSections(rows: releases, sort: sort, view: view,
                                    before: beforeReleases, message: message, undo: undo) { release in
                    LibraryReleaseRow(release: release, view: view, selecting: selection.isActive,
                                      selected: selection.selected.contains(release.id)) {
                        selection.toggle(release.id, selectable: selectable)
                    }
                }
            } else {
                LibraryListSections(rows: tracks, sort: sort, view: view,
                                    before: beforeTracks, message: message, undo: undo) { track in
                    LibraryTrackRow(track: track, tracks: tracks, player: player, view: view,
                                    selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                    toggle: { selection.toggle(track.id, selectable: selectable) },
                                    perform: { action in act(action, tracks: [track]) })
                }
            }
            Section {
                if (list == .artists && artists.isEmpty) || (list == .releases && releases.isEmpty && message == nil)
                    || (list == .tracks && tracks.isEmpty && message == nil) {
                    Text("Add a release or a track with More or Select.").foregroundStyle(.secondary)
                }
            } footer: { Text(footer) }
        }
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks, anchorID: playlistTracks.first?.id) { message = $0 }
            }
        }
        .clearsActionMessage($message)
        .commitsDownloadDeletions(message, downloads: downloads)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selection.selected.count, unit: list == .releases ? .release : .track,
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
                    if list != .artists {
                        Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select") {
                            message = nil
                            if selection.isActive { selection.toggleAll(selectable: selectable) }
                            else { selection.start() }
                        }
                        .frame(minHeight: 44)
                    }
                    ListControls(list: list, sort: $sort, view: $view)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sort) { _, value in message = nil; preferences.setSort(value, for: list) }
        .onChange(of: view) { _, value in message = nil; preferences.setView(value, for: list) }
    }

    private func undo(_ captured: ActionMessage) {
        undoAction(captured, library: library, player: player, playlists: playlists)
        message = nil
    }

    private var selectedDownloadTracks: [LibraryTrack] {
        if list == .releases {
            return releases.filter { selection.selected.contains($0.id) }.flatMap(\.tracks)
        }
        return tracks.filter { selection.selected.contains($0.id) }
    }

    private func actOnSelection(_ action: MoreAction) {
        let selectedReleases = releases.filter { selection.selected.contains($0.id) }
        let selected = selectedDownloadTracks
        let titles = list == .releases ? selectedReleases.map(\.title) : selected.map(\.title)
        let anchor = list == .releases ? selectedReleases.first?.id : selected.first?.id
        beforeReleases = releases
        beforeTracks = tracks
        playlists.message = nil
        if let message { downloads.commit(message) }
        message = nil
        selection.end()
        Task { @MainActor in
            message = libraryActionMessage(action, release: nil, tracks: selected, titles: titles,
                                           unit: list == .releases ? .release : .track, anchorID: anchor,
                                           library: library, downloads: downloads)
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

@MainActor
private struct LibraryReleaseRow: View {
    @EnvironmentObject private var downloads: DownloadModel
    let release: LibraryRelease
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
                .disabled(release.tracks.isEmpty)
                .accessibilityAddTraits(selected ? .isSelected : [])
            } else {
                NavigationLink(value: BrowserRoute.release(feedGuid: release.feedGuid, title: release.title)) { label }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(selecting && release.tracks.isEmpty ? .secondary : .primary)
    }

    private var label: some View {
        LibraryItemLabel(title: release.title, subtitle: "\(release.typeWord) · \(release.artist)",
                         artworkURL: release.artworkURL, typeWord: release.typeWord, color: ColorTokens.feed,
                         date: release.releaseDate, view: view, inLibrary: true,
                         downloadState: downloads.state(release: release))
    }
}

@MainActor
private struct LibraryTrackRow: View {
    @EnvironmentObject private var downloads: DownloadModel
    let track: LibraryTrack
    let tracks: [LibraryTrack]
    let player: RadioPlayer
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void
    let perform: (MoreAction) -> Void
    @State private var showingMore = false

    var body: some View {
        HStack {
            Button {
                if selecting { toggle() }
                else if let index = tracks.firstIndex(where: { $0.id == track.id }) {
                    player.playContext(tracks.map(\.queueItem), at: index, title: "Tracks")
                }
            } label: {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    LibraryItemLabel(title: track.title, subtitle: "\(track.artist) · \(track.releaseTitle)",
                                     artworkURL: track.artworkURL, typeWord: "Track", color: ColorTokens.track,
                                     date: track.releaseDate, view: view, inLibrary: true, duration: track.durationSeconds,
                                     downloadState: downloads.state(trackGuid: track.trackGuid))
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
                            canAddToPlaylist: true, perform: perform))
    }
}
#endif
