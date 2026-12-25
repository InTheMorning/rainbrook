#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct LibraryReleasePage: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let feedGuid: String
    let title: String
    let player: RadioPlayer
    var show: LibraryShowRow? = nil
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @State private var showingMore = false
    @State private var headerTitleVisible = true
    @State private var playlistTracks: [LibraryTrack]?
    @State private var selection = ListSelection()
    @State private var reversed = false

    private var release: LibraryRelease? { library.contents.releases.first { $0.feedGuid == feedGuid } }
    private var tracks: [LibraryTrack] {
        if show != nil { return library.showEpisodes(feedGuid: feedGuid) }
        return release?.tracks ?? []
    }
    private var pageTitle: String { release?.title ?? title }
    /// ADR 0058 item 35: from 8 tracks, the page has Reverse, as a public release page has. The page shows each track.
    private var trackSection: TrackSection { TrackSection(kind: .release, count: release?.tracks.count ?? 0) }
    private var shownTracks: [LibraryTrack] {
        let tracks = release?.tracks ?? []
        return trackSection.indexes(showsAll: true, reversed: reversed).map { tracks[$0] }
    }
    private var selected: [LibraryTrack] { tracks.filter { selection.selected.contains($0.id) } }
    private var selectable: Set<String> { Set(tracks.map(\.id)) }
    private var copyURL: String? {
        guard case .privateFeed(let source) = release?.librarySource else { return nil }
        return source.url
    }

    var body: some View {
        let tracks = tracks
        let states = pageDownloads(trackGuids: tracks.map(\.trackGuid), trackCount: tracks.count) {
            downloads.state(trackGuid: $0, library: library)
        }
        let actions = pageActions(kind: .release, canPlay: !tracks.isEmpty, hasFunding: false, hasInformation: false,
                                  trackCount: UInt32(clamping: tracks.count), downloads: states, privateFeed: release?.isPrivate == true,
                                  language: appLanguage)
        List {
            if release != nil || show != nil { header(tracks: tracks) }
            if show != nil {
                let episodes = tracks
                ForEach(episodes) { track in trackRow(track, in: episodes).earlyCoverRow(track.id) }
                Text(appText("%lld episodes", count: episodes.count))
                    .font(.footnote).foregroundStyle(.secondary).listRowSeparator(.hidden)
            } else {
                let rows = shownTracks
                LibraryListSections(rows: rows, sort: .aToZ, view: .rows, keepsOrder: true) { track in
                    trackRow(track, in: rows)
                }
                if let total = pageTotalText(durations: tracks.map { $0.durationSeconds }, language: appLanguage) {
                    Text(total).font(.footnote).foregroundStyle(.secondary).listRowSeparator(.hidden)
                }
            }
        }
        .earlyCoverList(show == nil ? [] : EarlyCoverRow.rows(tracks, id: \.id, cover: \.cover))
        .listStyle(.plain)
        .libraryRowActions(player: player)
        .durationColumn(for: tracks.map { $0.durationSeconds.map(Int.init) })
        .navigationTitle(PageHeaderText.barTitle(pageTitle: pageTitle, headerTitleVisible: headerTitleVisible) ?? "")
        .toolbarRole(.editor)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if selection.isActive {
                    Button(selection.toggleAllTitle(selectable: selectable)) {
                        selection.toggleAll(selectable: selectable)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                } else {
                    MoreButton { showingMore = true }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selected.count, unit: .track, isLibrary: true, canAdd: false,
                             canRemove: !selected.isEmpty,
                             canDownload: selected.contains { downloads.canDownload($0.trackGuid) },
                             canRemoveDownload: selected.contains { downloads.hasDownload($0.trackGuid) },
                             download: { act(.download, tracks: selected, wholeRelease: false) },
                             removeDownload: { act(.removeDownload, tracks: selected, wholeRelease: false) },
                             done: { selection.end() }, add: {},
                             remove: { act(.removeFromLibrary, tracks: selected, wholeRelease: false) })
            }
        }
        .modifier(MoreSheet(title: pageTitle, isPresented: $showingMore,
                            canPlay: !tracks.isEmpty, canAdd: false, canRemove: release != nil,
                            canDownload: actions.menu.contains(.download),
                            canRemoveDownload: actions.menu.contains(.removeDownloads),
                            downloadWord: actions.downloadWord, removeDownloadsWord: actions.removeDownloadsWord,
                            canAddToPlaylist: !tracks.isEmpty, copyURL: copyURL,
                            select: tracks.isEmpty ? nil : { selection.start() },
                            reverse: show == nil ? trackSection.reverseItem(reversed: reversed) : nil,
                            toggleReverse: { reversed.toggle() },
                            reportSubject: show.flatMap { .page(route: .libraryShow($0), title: pageTitle) },
                            perform: { act($0, tracks: tracks, wholeRelease: true) }))
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks) {}
            }
        }
    }

    private func header(tracks: [LibraryTrack]) -> some View {
        let cover = show?.cover ?? release?.cover
        let subtitle = show.map { PageSubtitle(text: $0.artist, isFallback: false, link: nil) }
        return PageHeaderView(kind: .release, title: pageTitle, isExplicit: show?.isExplicit ?? release?.isExplicit ?? false, subtitle: subtitle, cover: cover,
                              covers: [cover].compactMap { $0 }, metadata: show == nil
                                  ? release.map { storedTypeWordText(typeWord: $0.typeWord, language: appLanguage) }
                                  : appText("Show", context: "podcast"),
                              titleVisible: $headerTitleVisible) {
            PageActionRow(playState: tracks.isEmpty ? .notAvailable : .available,
                          play: { player.playContext(tracks.map(\.queueItem), at: 0, title: pageTitle) },
                          shuffle: {
                let items = tracks.map(\.queueItem)
                let order = shuffleOrder(count: UInt32(items.count), seed: UInt64.random(in: .min ... .max))
                player.playContext(order.map { items[Int($0)] }, at: 0, title: pageTitle)
            }) {
                if let release {
                    ReleaseLibraryAction(state: downloads.state(release: release, library: library),
                                         release: release, canAdd: false, add: {},
                                         more: { showingMore = true })
                } else {
                    MoreButton { showingMore = true }
                }
            }
        }
    }

    private func trackRow(_ track: LibraryTrack, in rows: [LibraryTrack]) -> some View {
        LibraryTrackRow(track: track, tracks: rows, player: player, view: .rows,
                        selecting: selection.isActive, selected: selection.selected.contains(track.id),
                        toggle: { selection.toggle(track.id, selectable: selectable) },
                        perform: { act($0, tracks: [track], wholeRelease: false) },
                        contextTitle: pageTitle)
    }

    private func act(_ action: MoreAction, tracks affected: [LibraryTrack], wholeRelease: Bool) {
        selection.end()
        if action == .addToPlaylist { playlistTracks = affected; return }
        if action == .playNext || action == .addToQueue {
            addToUpNext(action, items: affected.map(\.queueItem), player: player, undoCenter: undoCenter)
        } else {
            performLibraryAction(action, release: wholeRelease ? release : nil, tracks: affected,
                                           titles: wholeRelease ? [release?.title ?? title] : affected.map(\.title),
                                           unit: wholeRelease ? .release : .track,
                                 library: library, downloads: downloads, undoCenter: undoCenter,
                                 removedItem: wholeRelease && affected.count > 1 ? .allDownloads : .download)
        }
    }
}
#endif
