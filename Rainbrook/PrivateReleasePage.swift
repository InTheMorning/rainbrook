#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

@MainActor
struct LibraryReleasePage: View {
    var report = ContentReport()
    @EnvironmentObject private var undoCenter: UndoCenter
    let feedGuid: String
    let title: String
    let player: RadioPlayer
    var show: LibraryShowRow? = nil
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    /// The feed page of a show, for the live row and the bell (musicindex ADR 0140 R-LIVEROW-1).
    @State private var feedPage: FeedPageView?
    @State private var feedRunner: ListRunner<FeedPage>?
    @State private var headerTitleVisible = true
    @State private var playlistTracks: [LibraryTrack]?
    @State private var selection = ListSelection()
    @State private var reversed = false

    private var release: LibraryRelease? { library.contents.releases.first { $0.feedGuid == feedGuid } }
    private var tracks: [LibraryTrack] {
        if show != nil { return library.showEpisodes(feedGuid: feedGuid) }
        return release?.tracks ?? []
    }
    private var queuePage: QueuePage? {
        (show == nil ? QueueContextPage.privateRelease(feedGuid: feedGuid) : .libraryShow(feedGuid: feedGuid)).queuePage
    }
    private var pageTitle: String { release?.title ?? title }
    /// The page shows each track in the sequence from the crate.
    private var trackSection: TrackSection { TrackSection(kind: .release, count: release?.tracks.count ?? 0) }
    private var shownTracks: [LibraryTrack] {
        let tracks = release?.tracks ?? []
        return trackSection.indexes(showsAll: true, reversed: reversed).map { tracks[$0] }
    }
    private var selected: [LibraryTrack] { tracks.filter { selection.selected.contains($0.id) } }
    private var selectable: Set<String> { selectableIDs(tracks) }
    /// Nil for an item that the index does not hold (musicindex ADR 0164 R-EXPLICIT-6 item 3).
    private var reportSubject: ReportSubject? { show.flatMap { .page(route: .libraryShow($0), title: pageTitle) } }
    /// The index holds no feed page of a private feed.
    private var hasFeedPage: Bool { show != nil && !isPrivateKey(key: feedGuid) }
    private var copyURL: String? {
        guard case .privateFeed(let source) = release?.librarySource else { return nil }
        return source.url
    }

    var body: some View {
        let tracks = tracks
        let episodes = show.map { _ in
            libraryEpisodesList(tracks: tracks, selections: PhoneListPreferences.shared.selections, language: appLanguage)
        }
        let shownEpisodes = episodes?.orderedRows(in: tracks) ?? []
        let states = pageDownloads(tracks: tracks.map { ($0.trackGuid, playBlock(isExplicit: $0.isExplicit)) }, trackCount: tracks.count) {
            downloads.state(trackGuid: $0, library: library)
        }
        let actions = pageActions(kind: .release, group: show == nil ? release?.group ?? .music : .podcast,
                                  canPlay: !tracks.isEmpty, hasFunding: false, hasInformation: false,
                                  trackCount: UInt32(clamping: tracks.count), completeTracks: true, downloads: states,
                                  library: PageLibrary(inLibrary: release != nil, canAdd: false),
                                  privateFeed: release?.isPrivate == true,
                                  language: appLanguage)
        List {
            if release != nil || show != nil { header(tracks: tracks, actions: actions) }
            if tracks.isEmpty && (show != nil || release?.typeWord == "Show") {
                Text("No episodes.").font(.footnote).foregroundStyle(.textMuted).listRowSeparator(.hidden)
            } else if show != nil {
                ForEach(shownEpisodes) { track in trackRow(track, in: tracks).earlyCoverRow(track.id) }
                Text(appText("%lld episodes", count: tracks.count))
                    .font(.footnote).foregroundStyle(.textMuted).listRowSeparator(.hidden)
            } else {
                let rows = shownTracks
                LibraryListSections(rows: rows, sort: .aToZ, view: .rows, keepsOrder: true) { track in
                    trackRow(track, in: rows)
                }
                if let total = pageTotalText(durations: tracks.map { $0.durationSeconds }, language: appLanguage) {
                    Text(total).font(.footnote).foregroundStyle(.textMuted).listRowSeparator(.hidden)
                }
            }
        }
        .environment(\.isLibraryList, true)
        .earlyCoverList(show == nil ? [] : EarlyCoverRow.rows(shownEpisodes, id: \.id, width: TrackRowLayout.coverSize(.episode), cover: \.cover))
        .listStyle(.plain)
        .libraryRowActions(player: player)
        .navigationTitle(PageHeaderText.barTitle(pageTitle: pageTitle, headerTitleVisible: headerTitleVisible) ?? "")
        .toolbarRole(.editor)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if selection.isActive {
                    Button(selection.toggleAllTitle(selectable: selectable)) {
                        selection.toggleAll(selectable: selectable)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                } else {
                    // musicindex ADR 0172 R-PUSH-11 item 11.
                    if feedPage?.hasLiveItem == true {
                        LiveBellButton(feedGuid: feedGuid, title: pageTitle, group: .podcast)
                    }
                    if let menu = episodes?.menu { CrateListMenu(menu: menu, list: .episodes) }
                    pageMenu(tracks: tracks, actions: actions)
                }
            }
        }
        .keepsSelection($selection, in: selectable)
        // ADR 0045 item 18: the page of a removed private release or private show has no content, so it closes.
        .onChange(of: release == nil) { _, removed in
            if removed, show == nil || isPrivateKey(key: feedGuid) { dismiss() }
        }
        .task(id: SavedCatalogFilter.shared.filter) { await readFeedPage() }
        // musicindex ADR 0125 R-VIEW-3 item 3: the page sends no request while the app is in the background.
        .onChange(of: scenePhase) {
            if let feedRunner { Task { await feedRunner.sendState(of: .shared) } }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selected.count, unit: .track, isLibrary: true,
                             removal: .fromLibrary(isPrivate: true), canAdd: false,
                             canRemove: !selected.isEmpty,
                             canDownload: selected.contains { downloads.canDownload($0) },
                             canRemoveDownload: selected.contains { downloads.hasDownload($0.trackGuid) },
                             download: { act(.download, tracks: selected, wholeRelease: false) },
                             removeDownload: { act(.removeDownload, tracks: selected, wholeRelease: false) },
                             done: { selection.end() }, add: {},
                             remove: { act(.removeFromLibrary, tracks: selected, wholeRelease: false) })
            }
        }
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks, selected: playlistTracks.count) {}
            }
        }
        .contentReportSheet(report)
    }

    private func readFeedPage() async {
        guard hasFeedPage else { return }
        let runner = ListRunner(list: FeedPage(baseUrl: follows.client.base.absoluteString), http: follows.client.http)
        feedRunner = runner
        await runner.follow(kind: .release, feedGuid: feedGuid, group: .podcast,
                            showExplicit: SavedCatalogFilter.shared.showExplicit, savedItems: library.savedItemsUpdates,
                            client: follows.client, scene: .shared, preferences: .shared) { feedPage = $0 }
    }

    /// The system menu of the page (ADR 0044 item 45).
    private func pageMenu(tracks: [LibraryTrack], actions: PageActions) -> some View {
        PageHeaderMenu(actions: actions,
                       reverse: show == nil ? trackSection.reverseItem(reversed: reversed) : nil,
                       canReport: reportSubject != nil,
                       copyURL: copyURL.map { url in { undoCenter.action(); UIPasteboard.general.string = url } },
                       isPrivate: release?.isPrivate == true,
                       perform: { menuAction($0, tracks: tracks) })
    }

    private func menuAction(_ item: PageMenuItem, tracks: [LibraryTrack]) {
        switch item {
        case .playNext: act(.playNext, tracks: tracks, wholeRelease: true)
        case .addToQueue: act(.addToQueue, tracks: tracks, wholeRelease: true)
        case .download: act(.download, tracks: tracks, wholeRelease: true)
        case .stopDownloads: undoCenter.action(); downloads.stop(Set(tracks.map(\.trackGuid)))
        case .removeDownloads: act(.removeDownload, tracks: tracks, wholeRelease: true)
        case .addToPlaylist: undoCenter.action(); act(.addToPlaylist, tracks: tracks, wholeRelease: true)
        case .select: undoCenter.action(); selection.start()
        case .reverseOrder: undoCenter.action(); reversed.toggle()
        case .report: if let reportSubject { report.open(reportSubject) }
        case .removeFromLibrary: act(.removeFromLibrary, tracks: tracks, wholeRelease: true)
        case .addToLibrary: addShow()
        case .follow, .autoBoost, .supportLinks, .share, .deletePlaylist: break
        }
    }

    private func addShow() {
        Task {
            do {
                try await addToLibrary(target: .releaseFeed(feedGuid: feedGuid, group: .podcast), client: follows.client,
                                       library: library, downloads: downloads, undoCenter: undoCenter,
                                       download: false, selected: 1)
            } catch {
                if library.error == nil { undoCenter.notice(appText("musicindex is not available")) }
            }
        }
    }

    private func header(tracks: [LibraryTrack], actions: PageActions) -> some View {
        let cover = show?.cover ?? release?.cover
        let subtitle = show.map { PageSubtitle(text: $0.artist, isFallback: false, link: nil) }
        return PageHeaderView(kind: .release, title: pageTitle, isExplicit: show?.isExplicit ?? release?.isExplicit ?? false, subtitle: subtitle, cover: cover,
                              covers: [cover].compactMap { $0 }, metadata: show == nil
                                  ? release.map { storedTypeWordText(typeWord: $0.typeWord, language: appLanguage) }
                                  : appText("Show", context: "podcast"),
                              titleVisible: $headerTitleVisible) {
            PageActionRow(playState: tracks.isEmpty ? .notAvailable : .available,
                          play: { action in
                performPagePlay(action, items: tracks.map(\.queueItem), title: pageTitle, page: queuePage,
                                player: player, undoCenter: undoCenter)
            }, shuffle: {
                playPageItems(shuffledQueueItems(tracks.map(\.queueItem)), title: pageTitle, page: queuePage,
                              player: player, undoCenter: undoCenter)
            }) {
                if let release {
                    ReleaseStateIcon(state: downloads.state(release: release, library: library),
                                     library: PageLibrary(inLibrary: true, canAdd: false),
                                     waitReason: downloads.releaseWaitReason(trackGuids: release.tracks.map(\.trackGuid)),
                                     trackCount: tracks.count) { menuAction($0, tracks: tracks) }
                } else {
                    // A show with saved episodes that is not in the Library.
                    let states = tracks.map { downloads.state(trackGuid: $0.trackGuid, library: library) }
                    ReleaseStateIcon(state: releaseItemState(inLibrary: false, tracks: states),
                                     library: PageLibrary(inLibrary: false, canAdd: feedPage?.canAddRelease == true),
                                     addReason: feedPage?.addReleaseReason,
                                     waitReason: downloads.releaseWaitReason(trackGuids: tracks.map(\.trackGuid)),
                                     trackCount: tracks.count) { menuAction($0, tracks: tracks) }
                }
            }
            if let live = feedPage?.liveRow, feedPage?.isWithheld != true {
                FeedLiveRowView(live: live, feedGuid: feedGuid, player: player)
            }
        }
    }

    private func trackRow(_ track: LibraryTrack, in rows: [LibraryTrack]) -> some View {
        LibraryTrackRow(track: track, tracks: rows, player: player, view: .rows,
                        selecting: selection.isActive, selected: selection.selected.contains(track.id),
                        toggle: { selection.toggle(track.id, selectable: selectable) },
                        perform: { act($0, tracks: [track], wholeRelease: false) },
                        rowList: show != nil || release?.isShow == true ? .showPage : .releasePage,
                        contextTitle: pageTitle, contextPage: queuePage)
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
