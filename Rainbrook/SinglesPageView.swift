#if os(iOS)
import MusicIndexFFI
import RainbrookCore
import SwiftUI

struct SinglesPageView: View {
    let route: SinglesRoute
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.openBrowserRoute) private var openBrowserRoute
    @Environment(\.dismiss) private var dismiss
    @State private var titleVisible = true
    @State private var allLabel: String?
    @State private var readCount = false
    @State private var operation: Task<Void, Never>?
    @State private var failure = false

    private var page: SinglesPage { route.page }
    private var arrangement: ListArrangement {
        singlesPageList(page: page, selections: PhoneListPreferences.shared.selections, language: appLanguage)
    }
    private var explicitItems: PageExplicitItems {
        PageExplicitItems(show: SavedCatalogFilter.shared.showExplicit, saved: library.savedItems())
    }

    var body: some View {
        let arrangement = arrangement
        let rows = arrangement.orderedRows(in: page.rows)
        let view = arrangement.layout.listView
        let artwork = EntityArtworkInput.singles(coverURLs: page.rows.map(\.imageUrl))
        List {
            PageHeaderView(kind: .release, title: page.artist, isExplicit: false, subtitle: nil, cover: nil,
                           entityArtwork: artwork.resolve(), covers: artwork.covers.compactMap { Cover($0, source: .index) },
                           metadata: PageHeaderText.singlesSpan(oldest: page.oldestDate, newest: page.newestDate),
                           titleVisible: $titleVisible) {
                VStack(spacing: 8) {
                    HStack {
                        PageShuffleButton(disabled: operation != nil) { play(rows, shuffled: true) }
                        Spacer(minLength: 12)
                        PagePlayButton(title: page.playLabel, playState: .available, loading: operation != nil) {
                            play(rows, shuffled: false)
                        }
                        Spacer(minLength: 12)
                        Color.clear.frame(width: 64, height: 44).accessibilityHidden(true)
                    }
                    Button { openBrowserRoute(route.allRoute) } label: {
                        Text(allLabel ?? page.allLabel)
                            .frame(minWidth: 100, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                }
                .frame(maxWidth: .infinity)
            }
            if failure {
                Text("musicindex is not available")
                    .onAppear { AccessibilityNotification.Announcement(appText("musicindex is not available")).post() }
            }
            if view == .tiles {
                TileRows(rows: rows) { RecentSearchReleaseRow(row: $0, view: view) }
            } else {
                ForEach(rows) { row in
                    RecentSearchReleaseRow(row: row).earlyCoverRow(row.id)
                }
            }
        }
        .earlyCoverList(phoneListEarlyCovers(rows, view: view) { Cover($0.imageUrl, source: .index) })
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(PageHeaderText.barTitle(pageTitle: page.artist, headerTitleVisible: titleVisible) ?? "")
        .toolbarRole(.editor)
        .toolbar {
            if let menu = arrangement.menu {
                ToolbarItem(placement: .topBarTrailing) { CrateListMenu(menu: menu, list: .singlesGroup) }
            }
        }
        .libraryRowActions(player: player)
        .task {
            guard !readCount else { return }
            let count = await follows.client.singlesCount(for: page.allTarget, filter: SavedCatalogFilter.shared.filter,
                                                            explicitItems: explicitItems)
            guard !Task.isCancelled else { return }
            readCount = true
            if let count, let updated = await route.runner.singlesPage(groupId: route.groupID, allCount: count) {
                allLabel = updated.allLabel
            }
        }
        // The page keeps the rows of its opening, so a new filter closes it (musicindex ADR 0169 R-SINGLES-4 item 7).
        .onChange(of: SavedCatalogFilter.shared.showExplicit) { dismiss() }
        .onChange(of: SavedCatalogFilter.shared.text) { dismiss() }
        .onDisappear { operation?.cancel() }
    }

    private func play(_ rows: [RecentFeedRow], shuffled: Bool) {
        guard operation == nil else { return }
        failure = false
        operation = Task {
            defer { operation = nil }
            let releases = await follows.client.loadArtistReleases(rows.map(\.feedGuid), explicitItems: explicitItems)
            guard !Task.isCancelled else { return }
            let items = releases.flatMap(\.items).compactMap(QueueItem.init)
            if items.isEmpty { failure = true }
            else {
                playPageItems(shuffled ? shuffledQueueItems(items) : items, title: page.artist,
                              page: BrowserRoute.singles(route).queuePage(title: page.artist), player: player, undoCenter: undoCenter)
            }
        }
    }
}
#endif
