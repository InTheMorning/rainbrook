#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct LibraryView: View {
    let player: RadioPlayer
    @EnvironmentObject private var library: LibraryModel
    @State private var selection: LibrarySegment?
    /// The value is true after the view asked for the first segment. Before that, the view shows no segment. Thus the control
    /// does not show Artists and then New.
    @State private var hasAppeared = false
    @State private var showingPrivateFeed = false
    @State private var addedFeedID: String?

    private var segments: [LibrarySegment] { library.contents.lists.segments }

    var body: some View {
        VStack(spacing: 0) {
            // With no value from the crate, the view shows Artists and does not keep it. Thus a Library file that the
            // crate cannot read does not give an empty screen.
            if let selected = selection ?? (hasAppeared ? .artists : nil) {
                SegmentedControl(selection: Binding(get: { selection ?? selected }, set: { selection = $0 }),
                                 segments: segments.map { ($0, title(of: $0)) }, scrollsWhenLabelsDoNotFit: true)
                    .padding(.horizontal)
                Group {
                    switch selected {
                    case .new: LibraryNewView(view: library.contents.lists.new)
                    case .playlists: PlaylistsView()
                    case .podcasts: LibraryPodcastsList(player: player)
                    case .artists: items(.artists)
                    case .releases: items(.releases)
                    case .tracks: items(.tracks)
                    }
                }
                .environment(\.isLibraryList, true)
                // musicindex ADR 0124 R-PRIVATE-2 item 3. A segment with more data to read has its own refresh.
                .refreshable { await library.refreshPrivateFeeds() }
            } else {
                Color.clear
            }
        }
        // musicindex ADR 0155 R-NEW-1, Rainbrook ADR 0046 item 6.
        .onAppear {
            takeFirstSegment()
            hasAppeared = true
        }
        .onChange(of: library.contents) { takeFirstSegment() }
        .libraryRowActions(player: player)
        // musicindex ADR 0124 R-PRIVATE-2 item 3: the crate limits each feed to one fetch each hour.
        .task { await library.refreshPrivateFeeds() }
        .sheet(isPresented: $showingPrivateFeed) {
            PrivateFeedSheet { result in
                selection = .releases
                addedFeedID = result
            }
        }
    }

    /// Puts the first segment of the crate in `selection`. A segment that is there stays, so the selection of the person
    /// wins.
    private func takeFirstSegment() {
        guard selection == nil else { return }
        selection = library.firstSegment()
    }

    private func title(of segment: LibrarySegment) -> String {
        switch segment {
        case .new: LibraryPresentation.newSegmentTitle(count: library.contents.lists.new.count)
        case .artists: ListID.artists.title
        case .releases: ListID.releases.title
        case .tracks: ListID.tracks.title
        case .playlists: ListID.playlists.title
        case .podcasts: appText("Podcasts")
        }
    }

    private func items(_ list: ListID) -> some View {
        LibraryItemsView(list: list, player: player, addedFeedID: $addedFeedID,
                         addFeed: { showingPrivateFeed = true }).id(list)
    }
}

@MainActor
private struct LibraryPodcastsList: View {
    let player: RadioPlayer
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @State private var playlistItem: LibraryMoreItem?

    private var podcasts: LibraryPodcastsView { library.contents.lists.podcasts }

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(
                selection: Binding(get: { podcasts.view }, set: { library.send(.podcastView(view: $0)) }),
                segments: podcasts.views.map { ($0, title(of: $0)) }
            )
            .padding(.horizontal)
            .padding(.top, 8)

            List {
                if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                switch podcasts.view {
                case .shows:
                    ForEach(podcasts.shows, id: \.feedGuid) { show in
                        LibraryRouteLink(route: .libraryShow(show), view: .rows) {
                            LibraryItemLabel(title: show.title, isExplicit: show.isExplicit, lines: show.rowLines(), cover: show.cover,
                                             color: ColorTokens.feed, view: .rows)
                        }
                        .buttonStyle(.plain)
                        .earlyCoverRow(show.feedGuid, section: "shows")
                    }
                    if podcasts.showsEmpty { LibraryEmptyState(appText("Add a show or an episode with More.")) }
                case .episodes:
                    let episodes = podcasts.episodes
                    ForEach(episodes) { episode in
                        LibraryTrackRow(track: episode, tracks: episodes, player: player, view: .rows,
                                        selecting: false, selected: false, toggle: {},
                                        perform: { act($0, episode: episode) }, rowList: .libraryEpisodes,
                                        contextTitle: QueueContextTitle.episodes.rawValue)
                            .earlyCoverRow(episode.id, section: "episodes")
                    }
                    if podcasts.episodesEmpty { LibraryEmptyState(appText("Add an episode with More.")) }
                }
            }
            .earlyCoverList(podcasts.view == .shows
                ? EarlyCoverRow.rows(podcasts.shows, id: \.feedGuid, section: "shows", cover: \.cover)
                : EarlyCoverRow.rows(podcasts.episodes, id: \.id, section: "episodes", width: TrackRowLayout.coverSize(.episode), cover: \.cover))
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $playlistItem) { item in
            AddToPlaylistSheet(tracks: item.tracks, selected: item.selected) {}
        }
    }

    private func title(of view: PodcastView) -> String {
        switch view {
        case .shows: appText("Shows")
        case .episodes: appText("Episodes")
        }
    }

    private func act(_ action: MoreAction, episode: LibraryTrack) {
        let item = LibraryMoreItem(track: episode, anchorID: episode.id)
        if action == .addToPlaylist {
            playlistItem = item
        } else {
            performMoreAction(action, item: item, player: player, library: library,
                              downloads: downloads, undoCenter: undoCenter)
        }
    }
}

private struct LibraryEmptyState: View {
    let message: String

    init(_ message: String) { self.message = message }

    var body: some View { Text(message).foregroundStyle(.textMuted) }
}

@MainActor
private struct LibraryItemsView: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let list: ListID
    let player: RadioPlayer
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var follows: FollowsModel
    @Binding private var addedFeedID: String?
    let addFeed: () -> Void
    @State private var playlistItem: LibraryMoreItem?
    @State private var sort: ListSort
    /// ADR 0050 item 9: the browse tabs of Search show and change the same stored view.
    @AppStorage private var view: ListView
    @State private var show: ListShow
    @State private var selection = ListSelection()
    private let preferences = ListPreferences()

    init(list: ListID, player: RadioPlayer, addedFeedID: Binding<String?>, addFeed: @escaping () -> Void) {
        _addedFeedID = addedFeedID
        self.addFeed = addFeed
        self.list = list
        self.player = player
        _sort = State(initialValue: ListPreferences().sort(for: list))
        _view = AppStorage(wrappedValue: list.defaultView, ListPreferences.viewKey(for: list))
        _show = State(initialValue: ListPreferences().show(for: list))
    }

    private var releases: [LibraryRelease] {
        LibraryPresentation.releases(library.contents.lists.releases, show: show) {
            downloads.state(release: $0, library: library)
        }
    }
    private var filterIsEmpty: Bool { list == .releases && show != .allReleases && releases.isEmpty }
    private var tracks: [LibraryTrack] { library.contents.lists.tracks }
    private var artists: [LibraryArtistRow] { library.contents.lists.artists }
    private var sections: [LibrarySection] {
        let index = list == .artists ? 0 : list == .releases ? 1 : 2

        return library.contents.lists.sections[index]
    }
    private var actionUnit: CountUnit { list == .artists ? .artist : list == .releases ? .release : .track }
    private var selectable: Set<String> {
        if list == .artists { return Set(artists.filter(\.canSelect).map(\.id)) }
        return list == .releases ? Set(releases.filter { !$0.tracks.isEmpty }.map(\.id)) : selectableIDs(tracks)
    }

    private var footer: String {
        switch list {
        case .artists: appText("The artists of the items in your Library and the artists that you follow.")
        case .releases: appText("The releases that you added. A release streams. The icon shows a release that you downloaded for offline play.")
        default: appText("The tracks that you added, alone or with their release. A tap plays the track. A gray track cannot play.")
        }
    }

    var body: some View {
        List {
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if list == .artists {
                let releasesByID = Dictionary(library.contents.releases.filter { $0.group == .music }.map {
                    ($0.id, $0)
                }, uniquingKeysWith: { first, _ in first })
                LibraryListSections(rows: artists, sort: sort, view: view, librarySections: sections, trailingIDs: ["noArtist"], artwork: { row in
                    EntityArtworkInput.libraryArtist(row, releasesByID: releasesByID).resolve()
                }) { row in
                    LibraryArtistRowView(row: row, releasesByID: releasesByID, view: view,
                                         selecting: selection.isActive, selected: selection.selected.contains(row.id)) {
                        selection.toggle(row.id, selectable: selectable)
                    }
                }
            } else if list == .releases {
                LibraryListSections(rows: releases, sort: sort, view: view, librarySections: sections,
                                    lastRowTitle: selection.isActive ? nil : PrivateFeedText.addRow,
                                    lastRowAction: addFeed, artwork: { EntityCoverArtwork(cover: $0.cover) }) { release in
                    LibraryReleaseRow(release: release, view: view, selecting: selection.isActive,
                                      selected: selection.selected.contains(release.id),
                                      toggle: { selection.toggle(release.id, selectable: selectable) },
                                      perform: { act($0, item: LibraryMoreItem(release: release, anchorID: release.id)) })
                }
            } else {
                LibraryListSections(rows: tracks, sort: sort, view: view, librarySections: sections,
                                    artwork: { EntityCoverArtwork(cover: $0.cover) }) { track in
                    LibraryTrackRow(track: track, tracks: tracks, player: player, view: view,
                                    selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                    toggle: { selection.toggle(track.id, selectable: selectable) },
                                    perform: { act($0, item: LibraryMoreItem(track: track, anchorID: track.id)) })
                }
            }
            Section {
                if filterIsEmpty {
                    Text("No release matches this filter.").foregroundStyle(.textMuted)
                    Button("Show All Releases") { selectListOption(.show(show: .allReleases)) }
                        .frame(minHeight: 44)
                } else if (list == .artists && artists.isEmpty) || (list == .releases && releases.isEmpty)
                    || (list == .tracks && tracks.isEmpty) {
                    LibraryEmptyState(appText("Add a release or a track with More or Select."))
                }
                if list == .releases && !selection.isActive && releases.isEmpty {
                    Button(PrivateFeedText.addRow, action: addFeed)
                        .foregroundStyle(Color(token: ColorTokens.accent))
                        .frame(minHeight: 44)
                }
            } footer: { Text(footer).foregroundStyle(.textMuted) }
        }
        .sheet(item: $playlistItem) { item in
            AddToPlaylistSheet(tracks: item.tracks, selected: item.selected) {}
        }
        .onAppear { library.send(.sort(list: list.libraryList, sort: sort)); showAddedFeed() }
        .onChange(of: addedFeedID) { _, _ in showAddedFeed() }
        .keepsSelection($selection, in: selectable)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selection.selected.count, unit: actionUnit,
                             isLibrary: true, removal: .fromLibrary(isPrivate: selectionHasPrivateItem),
                             canAdd: false, canRemove: !selection.selected.isEmpty,
                             canDownload: selectedDownloadTracks.contains { downloads.canDownload($0) },
                             canRemoveDownload: selectedDownloadTracks.contains { downloads.hasDownload($0.trackGuid) },
                             download: { actOnSelection(.download) },
                             removeDownload: { actOnSelection(.removeDownload) },
                             done: { selection.end() }, add: {}, remove: { actOnSelection(.removeFromLibrary) })
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if selection.isActive {
                    Button(selection.toggleAllTitle(selectable: selectable)) {
                        selection.toggleAll(selectable: selectable)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
                if let menu = listMenu {
                    CrateListMenu(menu: menu, select: selectListOption)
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
        .task { await follows.load() }
        .refreshable {
            await library.refreshPrivateFeeds()
            guard list == .artists else { return }
            await library.loadArtists(client: follows.client, refresh: true)
        }
        .onChange(of: sort) { _, value in preferences.setSort(value, for: list); library.send(.sort(list: list.libraryList, sort: value)) }
        .onChange(of: show) { _, value in preferences.setShow(value, for: list) }
    }

    private func showAddedFeed() {
        guard list == .releases, let addedFeedID else { return }
        show = LibraryPresentation.show(show, keeping: addedFeedID, shownIDs: releases.map(\.id))
        self.addedFeedID = nil
    }

    private var listMenu: ListMenu? {
        let rowCount = switch list {
        case .artists: artists.count
        case .releases: releases.count
        case .tracks: tracks.count
        case .playlists: 0
        }
        let state = LibraryMenuState(sort: sort, show: show, layout: view.listLayout,
                                     rowCount: UInt32(clamping: rowCount),
                                     selectableCount: UInt32(clamping: selectable.count),
                                     selecting: selection.isActive)
        return libraryListMenu(list: list.libraryList, state: state, language: appLanguage)
    }

    private func selectListOption(_ choice: ListMenuChoice) {
        switch choice {
        case .sort(let value): sort = value
        case .view(let layout): view = layout.listView
        case .show(let value):
            guard value != show else { return }
            selection.end()
            show = value
        case .select: selection.start()
        default: break
        }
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

    private var selectionHasPrivateItem: Bool {
        selectedDownloadTracks.contains(where: \.isPrivate)
            || (list == .releases && releases.contains { selection.selected.contains($0.id) && $0.isPrivate })
    }

    private func actOnSelection(_ action: MoreAction) {
        let selectedReleases = releases.filter { selection.selected.contains($0.id) }
        let selected = selectedDownloadTracks
        let selectedArtists = artists.filter { selection.selected.contains($0.id) }
        let artistFeeds = Set(selectedArtists.flatMap(\.feedGuids))
        let titles = list == .artists ? selectedArtists.map(\.title)
            : list == .releases ? selectedReleases.map(\.title) : selected.map(\.title)
        selection.end()
        Task { @MainActor in
            performLibraryAction(action, release: nil, tracks: selected, titles: titles,
                                           unit: actionUnit,
                                           library: library, downloads: downloads, undoCenter: undoCenter,
                                           artistFeedGuids: artistFeeds)
        }
    }

    private func act(_ action: MoreAction, item: LibraryMoreItem) {
        if action == .addToPlaylist {
            playlistItem = item
            return
        }
        selection.end()
        Task { @MainActor in
            performMoreAction(action, item: item, player: player, library: library, downloads: downloads, undoCenter: undoCenter)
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
    let releasesByID: [String: LibraryRelease]
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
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
        .accessibilityLabel(([row.title, row.isExplicit ? appText("Explicit") : ""]
            + row.lines.map { RowLineText($0).spoken }).filter { !$0.isEmpty }.joined(separator: RowLineText.spokenSeparator))
        .accessibilityHint(row.linkState.map { linkStateView(state: $0, language: appLanguage).helpText } ?? "")
    }

    private var label: some View {
        LibraryItemLabel(title: row.title, isExplicit: row.isExplicit, lines: row.lines, cover: nil,
                         color: ColorTokens.artist, view: view, entityArtwork: EntityArtworkInput.libraryArtist(row, releasesByID: releasesByID).resolve())
    }
}

@MainActor
struct LibraryReleaseRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @Environment(\.isLibraryList) private var isLibraryList
    let release: LibraryRelease
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void
    let perform: (MoreAction) -> Void
    var rowList: RowList = .libraryReleases
    var matchedTrack: String?
    @State private var showingMore = false

    var body: some View {
        HStack(spacing: 0) {
            if selecting {
                Button(action: toggle) {
                    HStack {
                        SelectionCircle(selected: selected)
                        label
                    }
                }
                .disabled(release.tracks.isEmpty)
                .accessibilityAddTraits(selected ? .isSelected : [])
            } else if isLibraryList && view == .rows {
                NavigationLink(value: release.route) { label }
                    .navigationLinkIndicatorVisibility(.hidden)
                MoreButton { showingMore = true }
            } else if isLibraryList {
                LibraryRouteLink(route: release.route, view: view, longPress: { showingMore = true }) { label }
                    .accessibilityAction(named: Text("More")) { showingMore = true }
            } else {
                LibraryRouteLink(route: release.route, view: view) { label }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(selecting && release.tracks.isEmpty ? Color.textMuted : Color.primary)
        .moreSheet(for: LibraryMoreItem(release: release, anchorID: release.id), isPresented: $showingMore, perform: perform)
    }

    private var label: some View {
        LibraryItemLabel(title: release.title, isExplicit: release.isExplicit, lines: release.rowLines(in: rowList, matchedTrack: matchedTrack),
                         cover: release.cover, color: ColorTokens.feed, view: view,
                         state: downloads.state(release: release, library: library),
                         stateTap: selecting ? nil : { tap in
                             switch tap {
                             case .stopDownload: downloads.stop(Set(release.tracks.map(\.trackGuid)))
                             case .retryDownload: downloads.enqueue(release.tracks)
                             case .more: showingMore = true
                             case .addToLibrary: break
                             }
                         }, isPrivate: release.isPrivate)
    }
}

@MainActor
struct LibraryTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    let track: LibraryTrack
    let tracks: [LibraryTrack]
    let player: RadioPlayer
    let view: ListView
    let selecting: Bool
    let selected: Bool
    let toggle: () -> Void
    let perform: (MoreAction) -> Void
    var rowList: RowList = .libraryTracks
    var contextTitle = QueueContextTitle.tracks.rawValue
    var contextPage = QueueContextPage.library.queuePage
    @State private var showingMore = false
    @Environment(\.playingTrack) private var playingTrack

    var body: some View {
        let trackTile = view == .tiles
        let layout = track.rowLayout(in: rowList)
        let state = downloads.state(trackGuid: track.trackGuid, library: library)
        let subject = track.informationSubject
        let block = playBlock(isExplicit: track.isExplicit)
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            playBlock: block, place: .list, state: state, selecting: selecting, playable: true, privateFeed: track.isPrivate, hasGuids: subject != nil
        ), language: appLanguage)
        HStack {
            Button {
                if selecting { toggle() }
                else if let index = tracks.firstIndex(where: { $0.id == track.id }) {
                    playTrackRow(tracks.map(\.queueItem), at: index, title: contextTitle, page: contextPage,
                                 player: player, undoCenter: undoCenter)
                }
            } label: {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    LibraryItemLabel(title: track.title, isExplicit: track.isExplicit, lines: track.rowLines(in: rowList),
                                     cover: track.cover, color: ColorTokens.track, view: view,
                                     state: state,
                                     waitReason: downloads.waitReason(trackGuid: track.trackGuid),
                                     stateTap: selecting ? nil : { tap in
                                         switch tap {
                                         case .more: showingMore = true
                                         case .stopDownload: downloads.stop([track.trackGuid])
                                         case .retryDownload: downloads.enqueue([track])
                                         case .addToLibrary: break
                                         }
                                     },
                                     layout: layout, listening: layout == .episode ? track.listeningLook : nil,
                                     isPlaying: layout == .episode
                                         && playingTrack?.isRow(feedGuid: track.feedGuid, trackGuid: track.trackGuid) == true,
                                     isPrivate: track.isPrivate, trackTile: trackTile)
                }
            }
            .buttonStyle(TileButtonStyle(longPress: trackTile && !actions.menu.isEmpty ? { showingMore = true } : nil))
            .blockedValue(block)
            .accessibilityAddTraits(selected ? .isSelected : [])
            if !trackTile && !actions.menu.isEmpty { MoreButton { showingMore = true } }
        }
        .grayRow(block != nil)
        .libraryRowFailure(anchorID: track.id)
        .trackRowActions(actions, title: track.title, isPresented: $showingMore,
                         reportSubject: track.reportSubject, informationSubject: subject, isPrivate: track.isPrivate,
                         isTile: trackTile) { action in
            performLibraryTrackRowAction(action, track: track, anchorID: track.id, actions: libraryActions,
                                         client: follows.client, library: library, downloads: downloads,
                                         undoCenter: undoCenter, perform: perform)
        }
    }
}
#endif
