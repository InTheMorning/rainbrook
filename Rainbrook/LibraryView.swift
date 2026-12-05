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
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var follows: FollowsModel
    @State private var sort: ListSort
    @State private var view: ListView
    private let preferences = ListPreferences()

    init(list: ListID, player: RadioPlayer) {
        self.list = list
        self.player = player
        _sort = State(initialValue: ListPreferences().sort(for: list))
        _view = State(initialValue: ListPreferences().view(for: list))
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
        let releases = LibraryLists.releases(library.contents, sort: sort)
        let tracks = LibraryLists.tracks(library.contents, sort: sort)
        List {
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if list == .artists {
                LibraryListSections(rows: artists, sort: sort, view: view) { row in
                    FollowListRow(row: row, view: view)
                }
            } else if list == .releases {
                LibraryListSections(rows: releases, sort: sort, view: view) { release in
                    LibraryReleaseRow(release: release, view: view)
                }
            } else {
                LibraryListSections(rows: tracks, sort: sort, view: view) { track in
                    LibraryTrackRow(track: track, tracks: tracks, player: player, view: view)
                }
            }
            Section {
                if (list == .artists && artists.isEmpty) || (list == .releases && releases.isEmpty)
                    || (list == .tracks && tracks.isEmpty) {
                    Text("Add a release or a track with More or Select.").foregroundStyle(.secondary)
                }
            } footer: { Text(footer) }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { ListControls(list: list, sort: $sort, view: $view) }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sort) { _, value in preferences.setSort(value, for: list) }
        .onChange(of: view) { _, value in preferences.setView(value, for: list) }
    }
}

@MainActor
private struct LibraryReleaseRow: View {
    let release: LibraryRelease
    let view: ListView
    @EnvironmentObject private var library: LibraryModel

    var body: some View {
        NavigationLink(value: BrowserRoute.release(feedGuid: release.feedGuid, title: release.title)) {
            LibraryItemLabel(
                title: release.title, subtitle: "\(release.typeWord) · \(release.artist)",
                artworkURL: release.artworkURL, typeWord: release.typeWord, color: ColorTokens.feed,
                date: release.releaseDate, view: view, inLibrary: true
            )
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button("Remove from Library", role: .destructive) { library.removeRelease(release.feedGuid) }
        }
        .contextMenu {
            Button("Remove from Library", role: .destructive) { library.removeRelease(release.feedGuid) }
        }
    }
}

@MainActor
private struct LibraryTrackRow: View {
    let track: LibraryTrack
    let tracks: [LibraryTrack]
    let player: RadioPlayer
    let view: ListView
    @EnvironmentObject private var library: LibraryModel

    var body: some View {
        Button {
            guard let index = tracks.firstIndex(where: { $0.id == track.id }) else { return }
            player.playContext(tracks.map(\.queueItem), at: index, title: "Tracks")
        } label: {
            LibraryItemLabel(
                title: track.title, subtitle: "\(track.artist) · \(track.releaseTitle)",
                artworkURL: track.artworkURL, typeWord: "Track", color: ColorTokens.track,
                date: track.releaseDate, view: view, inLibrary: true, duration: track.durationSeconds
            )
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button("Remove from Library", role: .destructive) { library.removeTrack(track.trackGuid) }
        }
        .contextMenu {
            Button { player.playNext(track.queueItem) } label: {
                Label("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button { player.addToQueue(track.queueItem) } label: {
                Label("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward")
            }
            Button("Remove from Library", role: .destructive) { library.removeTrack(track.trackGuid) }
        }
    }
}
#endif
