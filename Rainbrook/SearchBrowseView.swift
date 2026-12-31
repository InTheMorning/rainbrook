#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

struct SearchBrowseView: View {
    /// Nil while a search text shows the results. The lists stay, so each one keeps its scroll position.
    let tab: BrowseTab?
    let recent: RecentFeedsView?
    let releaseFilter: ReleaseFilter
    let artists: ArtistBrowseView?
    let tracks: RecentTracksView?
    /// ADR 0050 item 31: the newest shows of the group podcast.
    let podcasts: RecentFeedsView?
    /// musicindex ADR 0158 R-AGREED-3 item 1: the publisher feeds with an agreed role that is not artist.
    let backstage: ArtistBrowseView?
    let reachedEnd: (RecentFeedsView) -> Void
    let retryReleases: () -> Void
    let openSingles: (String) -> Void
    let retryTracks: () -> Void
    let retryPodcasts: () -> Void
    let sendArtist: (ArtistBrowseEvent) -> Void
    let reachedArtistsEnd: (ArtistBrowseView) -> Void
    let reachedArtistsStart: (ArtistBrowseView) -> Void
    let reachedTracksEnd: (RecentTracksView) -> Void
    let reachedPodcastsEnd: (RecentFeedsView) -> Void
    let sendBackstage: (ArtistBrowseEvent) -> Void
    let reachedBackstageEnd: (ArtistBrowseView) -> Void
    let reachedBackstageStart: (ArtistBrowseView) -> Void

    var body: some View {
        let releasesView = recent?.layout.listView ?? .rows
        let podcastsView = podcasts?.layout.listView ?? .rows
        ZStack {
            NewestBrowseList(filter: recent?.filter, rows: recent.map(ReleaseListItem.items(in:)) ?? [],
                             state: recent?.state, isShown: tab == .releases, view: releasesView,
                             reachedEnd: { if let recent { reachedEnd(recent) } }, retry: retryReleases,
                             artwork: \.artwork, sourceCount: recent?.rows.count) { item in
                switch item {
                case .release(let row): RecentSearchReleaseRow(row: row, view: releasesView)
                case .singles(let group): SinglesGroupRow(group: group, view: releasesView, open: openSingles)
                }
            }
                .id(releaseFilter)
                .opacity(tab == .releases ? 1 : 0)
                .allowsHitTesting(tab == .releases)
            ArtistBrowseListView(view: artists, isShown: tab == .artists, send: sendArtist,
                                 reachedEnd: reachedArtistsEnd, reachedStart: reachedArtistsStart)
                .opacity(tab == .artists ? 1 : 0)
                .allowsHitTesting(tab == .artists)
            NewestBrowseList(filter: tracks?.filter, rows: tracks?.rows ?? [], state: tracks?.state,
                             isShown: tab == .tracks, view: .rows,
                             reachedEnd: { if let tracks { reachedTracksEnd(tracks) } }, retry: retryTracks,
                             artwork: { EntityCoverArtwork(cover: Cover($0.imageUrl, source: .index)) }, label: RecentTrackRowView.init)
                .durationColumn(for: (tracks?.rows ?? []).map { $0.durationSecs.map { Int(clamping: $0) } })
                .opacity(tab == .tracks ? 1 : 0)
                .allowsHitTesting(tab == .tracks)
            NewestBrowseList(filter: podcasts?.filter, rows: podcasts?.rows ?? [], state: podcasts?.state,
                             note: podcasts?.note, isShown: tab == .podcasts, view: podcastsView,
                             reachedEnd: { if let podcasts { reachedPodcastsEnd(podcasts) } }, retry: retryPodcasts,
                             artwork: { EntityCoverArtwork(cover: Cover($0.imageUrl, source: .index)) },
                             label: { RecentSearchReleaseRow(row: $0, view: podcastsView, group: .podcast) })
                .opacity(tab == .podcasts ? 1 : 0)
                .allowsHitTesting(tab == .podcasts)
            ArtistBrowseListView(view: backstage, isShown: tab == .backstage, send: sendBackstage,
                                 reachedEnd: reachedBackstageEnd, reachedStart: reachedBackstageStart)
                .opacity(tab == .backstage ? 1 : 0)
                .allowsHitTesting(tab == .backstage)
        }
    }
}

/// The list of **Releases**, **Tracks** and **Podcasts**.
private struct NewestBrowseList<Row: Identifiable, Label: View>: View where Row.ID == String {
    let filter: FilterState?
    let rows: [Row]
    let state: ListState?
    /// The crate text that replaces the rows, for example after a 404 of the group podcast.
    var note: String?
    let isShown: Bool
    let view: ListView
    let reachedEnd: () -> Void
    let retry: () -> Void
    let artwork: (Row) -> EntityCoverArtwork
    var sourceCount: Int? = nil
    @State private var demand = ArtistRowDemand()
    @ViewBuilder let label: (Row) -> Label

    var body: some View {
        List {
            if let filter, let state {
                Group {
                    if let line = FilterStateText.line(filter) { Text(line).foregroundStyle(.textMuted) }
                    if let note {
                        Text(note).foregroundStyle(.textMuted)
                    } else if view == .tiles {
                        // TilePair: a grid in one List row loads page after page with no scroll.
                        TileRows(rows: rows, tile: item)
                    } else {
                        items
                    }
                    BrowseLoadState(state: state, isShown: isShown, retry: retry)
                }
                // The modifier on the List does not hide its rows from VoiceOver.
                .accessibilityHidden(!isShown)
            }
        }
        .contentMargins(.top, 12, for: .scrollContent)
        .earlyCoverList(earlyRows, isShown: isShown)
        .onChange(of: sourceCount) {
            guard sourceCount != nil else { return }
            demand.setRows(rows.map(\.id), laterEdgeCount: 3)
            checkDemand()
        }
        .onChange(of: state) { if sourceCount != nil, state == .idle { checkDemand() } }
        .onChange(of: isShown) { if sourceCount != nil { checkDemand() } }
    }

    private var earlyRows: [EarlyCoverRow] {
        guard note == nil, filter != nil, state != nil else { return [] }
        if view == .tiles {
            return TilePair.pairs(rows).map { pair in
                pair.earlyCoverRow(section: "") { row, width, scale in
                    EarlyCoverRow.artwork(artwork(row), width: width, scale: scale)
                }
            }
        }
        return rows.map { row in
            EarlyCoverRow(id: EarlyCoverID(row.id)) { _, scale in
                EarlyCoverRow.artwork(artwork(row), width: 44, scale: scale)
            }
        }
    }

    private var items: some View {
        ForEach(rows) { row in item(row).earlyCoverRow(row.id) }
    }

    /// A list that does not show loads no page: the ZStack of SearchBrowseView keeps each list.
    private func item(_ row: Row) -> some View {
        HStack(spacing: 0) { label(row) }
            .onAppear {
                if sourceCount != nil {
                    demand.setRows(rows.map(\.id), laterEdgeCount: 3)
                    if demand.appeared(row.id, isShown: isShown).later { reachedEnd() }
                } else if isShown, rows.suffix(20).contains(where: { $0.id == row.id }) { reachedEnd() }
            }
            .onDisappear {
                if sourceCount != nil { demand.disappeared(row.id) }
            }
    }

    private func checkDemand() {
        if isShown, demand.shownAgain().later { reachedEnd() }
    }
}

/// A group has no type dot, because it shows a count and no type word (musicindex ADR 0032 R-DOT-1 item 5).
private struct SinglesGroupRow: View {
    let group: SinglesGroup
    let view: ListView
    let open: (String) -> Void

    var body: some View {
        let dates = PageHeaderText.singlesSpan(oldest: group.oldestDate, newest: group.newestDate)
        Button { open(group.id) } label: {
            HStack {
                LibraryItemLabel(title: group.artist, isExplicit: false, subtitle: dates, cover: nil,
                                 typeWord: group.countText, color: ColorTokens.feed, date: nil, view: view,
                                 marker: .none, showsTypeWordInRows: true,
                                 entityArtwork: ReleaseListItem.singles(group).artwork,
                                 tileShowsTypeWordFirst: true)
                if view != .tiles {
                    Image(systemName: "chevron.forward").font(.body.weight(.semibold)).imageScale(.small)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(singlesGroupLabel(group: group, dates: dates, language: appLanguage))
    }
}

/// The crate gives the complete second line, so the label adds no type word.
private struct RecentTrackRowView: View {
    let row: RecentTrackRow

    var body: some View {
        let target = LibraryAddTarget.track(feedGuid: row.feedGuid, trackGuid: row.trackGuid, group: .music)
        Group {
            if let subject = TrackInformationSubject(target: target) {
                SearchTrackActions(subject: subject, title: row.title, anchorID: row.id) { more in
                    rowLink(target: target, more: more)
                }
            } else {
                rowLink(target: target)
            }
        }
        .libraryRowFailure(anchorID: row.id)
    }

    private func rowLink(target: LibraryAddTarget, more: (() -> Void)? = nil) -> some View {
        NavigationLink(value: row.target.route) {
            TrackRowLabel(trackGuid: row.trackGuid, title: row.title, isExplicit: row.isExplicit, subtitle: row.subtitle,
                          cover: Cover(row.imageUrl, source: .index), duration: row.durationSecs.map { Int(clamping: $0) },
                          showsTypeDotInRows: true,
                          addTarget: target, anchorID: row.id, more: more)
        }
        .buttonStyle(.plain)
    }
}

/// The end row of a browse list. After a failure, **Try Again** sends the failed request again, as the same control
/// of Rainbrook for Android does.
private struct BrowseLoadState: View {
    let state: ListState
    /// False while the results or a different list cover the list.
    let isShown: Bool
    var retry: (() -> Void)?
    @State private var failureHeight: CGFloat = 0

    var body: some View {
        if state == .loading {
            ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Search")
        } else if let text = state.failureText {
            // The accessibility audit found the text of this row below the results, also with accessibilityHidden or
            // hidden(). The row stays in the list and keeps its height, so the list does not move. Without the VStack,
            // the list makes a second row and keeps the cell of the first one.
            VStack(alignment: .leading, spacing: 0) {
                if isShown {
                    LoadFailureRow(text: text, retry: retry)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { failureHeight = $0 }
                } else {
                    Color.clear.frame(height: failureHeight)
                }
            }
        }
    }
}

/// The error row of a page or a browse list: the reason and **Try Again** (ADR 0058 item 129).
struct LoadFailureRow: View {
    let text: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(text).foregroundStyle(.textMuted)
            if let retry {
                Button("Try Again", action: retry)
                    .buttonStyle(.borderless)
                    .frame(minHeight: 44)
            }
        }
    }
}

@MainActor
private final class BrowseRowPositions {
    /// The row frames and the list frame are global. In a List cell, a named space of the List gives global values.
    var frames: [String: CGRect] = [:]
    var list: CGRect = .zero
    var headings: [String: String] = [:]
    var demand = ArtistRowDemand()
    var headerHeight: CGFloat = 36
    weak var scrollView: UIScrollView? {
        didSet { if scrollView !== oldValue { observeHeight() } }
    }
    private(set) var settling: (id: String, minY: CGFloat?)?
    private var number = 0
    private var heightObservation: NSKeyValueObservation?
    /// New rows come in above the visible rows, and the content offset must move with them.
    private var keepsVisibleRows = false
    private var correctsFrame = false

    var first: (id: String, frame: CGRect)? {
        frames.filter { $0.value.maxY > list.minY && $0.value.minY < list.maxY }
            .min { $0.value.minY < $1.value.minY }
            .map { (id: $0.key, frame: $0.value) }
    }

    /// The row that must keep its position when rows come in above it.
    var kept: (id: String, minY: CGFloat?)? { settling ?? first.map { (id: $0.id, minY: $0.frame.minY) } }

    /// Keeps the row and its position before the list has the new rows, and gives the number for `place`. With no
    /// position, the row goes below the heading of its letter at the top of the list.
    func start(_ id: String, at minY: CGFloat?) -> Int {
        number += 1
        settling = (id: id, minY: minY)
        keepsVisibleRows = minY != nil
        return number
    }

    /// A subsequent change of the list adds no rows above, so its height must not move the content offset.
    func stopKeepingVisibleRows() {
        keepsVisibleRows = false
    }

    /// The rows of a `start` before this call are no longer in the list, so its work stops.
    func cancel() {
        number += 1
        settling = nil
        keepsVisibleRows = false
        _ = demand.earlierRows.settled()
    }

    /// A List keeps its content offset when rows come in above, so it would draw the first new rows. The height changes
    /// in the layout pass that adds the rows. Thus a change of the offset here comes before the first frame with them.
    private func observeHeight() {
        heightObservation = scrollView?.observe(\.contentSize, options: [.old, .new]) { [weak self] _, change in
            guard let old = change.oldValue?.height, let new = change.newValue?.height, old != new else { return }
            MainActor.assumeIsolated { self?.heightChanged(by: new - old) }
        }
    }

    private func heightChanged(by difference: CGFloat) {
        guard keepsVisibleRows, let scrollView else { return }
        scrollView.contentOffset.y += difference
        correctsFrame = true
    }

    /// The height difference uses estimated heights, so the first layout can put the kept row a few points from its
    /// position. This call comes before the first frame with that layout. One correction for each change of the height
    /// is the limit, because a row can give the same frame two times.
    func frameChanged(_ id: String, to frame: CGRect) {
        frames[id] = frame
        guard keepsVisibleRows, correctsFrame, let scrollView, let settling, settling.id == id, let minY = settling.minY
        else { return }
        correctsFrame = false
        scrollView.contentOffset.y += frame.minY - minY
        // `place` can read the frame before the next layout, and it must not correct the same difference again.
        frames[id] = frame.offsetBy(dx: 0, dy: minY - frame.minY)
    }

    /// Puts the row of `start` at its global position. `scrollTo` of a List is exact only for the top, the center and
    /// the bottom, and it uses estimated heights for rows with no layout. Thus the row of a jump goes to the top first,
    /// and then the content offset corrects the difference that the layout shows. A row that keeps its position has the
    /// correct offset already, except for that difference. A scroll of the person stops the work, but not before the
    /// first correction of a jump. The result is false when a later call replaces this one.
    func place(_ current: Int, scrollToTop: (String) -> Void) async -> Bool {
        await Task.yield()
        guard current == number, let (id, minY) = settling else { return false }
        let isJump = minY == nil
        if isJump { scrollToTop(id) }
        var steady = 0
        var corrected = !isJump
        for _ in 0..<30 where steady < 3 {
            do { try await Task.sleep(for: .milliseconds(16)) } catch { break }
            guard current == number else { return false }
            guard let scrollView, let frame = frames[id] else {
                steady = 0
                scrollToTop(id)
                continue
            }
            if corrected, scrollView.isTracking || scrollView.isDecelerating { break }
            corrected = true
            keepsVisibleRows = false
            let inset = scrollView.adjustedContentInset
            let end = max(-inset.top, scrollView.contentSize.height + inset.bottom - scrollView.bounds.height)
            // The layout of the new rows can change the height of the heading, so each step reads it again.
            let target = minY ?? list.minY + headerHeight + 15
            let offset = min(end, max(-inset.top, scrollView.contentOffset.y + frame.minY - target))
            if abs(offset - scrollView.contentOffset.y) < 1 {
                steady += 1
            } else {
                steady = 0
                scrollView.contentOffset.y = offset
            }
        }
        guard current == number else { return false }
        settling = nil
        keepsVisibleRows = false
        return true
    }
}

/// Finds the scroll view of the List from a view in one of its rows.
private struct ScrollViewFinder: UIViewRepresentable {
    let found: (UIScrollView) -> Void

    func makeUIView(context: Context) -> Finder { Finder() }
    func updateUIView(_ view: Finder, context: Context) { view.found = found }

    final class Finder: UIView {
        var found: ((UIScrollView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            var parent = superview
            while let view = parent, !(view is UIScrollView) { parent = view.superview }
            if let scrollView = parent as? UIScrollView { found?(scrollView) }
        }
    }
}

private struct ArtistBrowseListView: View {
    let view: ArtistBrowseView?
    let isShown: Bool
    let send: (ArtistBrowseEvent) -> Void
    let reachedEnd: (ArtistBrowseView) -> Void
    let reachedStart: (ArtistBrowseView) -> Void
    @State private var positions = BrowseRowPositions()
    @State private var rail = LetterRail()
    @State private var usedJump: UInt64?
    @State private var jumpOpen = false
    /// The view that the list shows. It changes only after `positions` has the row that must keep its position.
    @State private var listed: ArtistBrowseView?

    var body: some View {
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                List {
                    if let listed {
                        if let line = FilterStateText.line(listed.filter) {
                            Text(line).foregroundStyle(.textMuted).accessibilityHidden(!isShown)
                        }
                        // The row stays while the list has earlier rows, so a load does not move the rows below it.
                        if listed.hasEarlier, !listed.rows.isEmpty {
                            Group {
                                if case .failed = listed.earlierState {
                                    BrowseLoadState(state: listed.earlierState, isShown: isShown, retry: { send(.open) })
                                }
                                else { BrowseLoadState(state: .loading, isShown: isShown) }
                            }
                            .accessibilityHidden(!isShown)
                        }
                        if listed.groups.isEmpty {
                            Section { rows(listed.rows[...], of: listed) }
                        } else {
                            ForEach(listed.groups, id: \.id) { group in
                                Section {
                                    rows(listed.rows(of: group), of: listed)
                                } header: {
                                    heading(group.letter)
                                }
                            }
                        }
                        // The crate sends each failed request of the list again at `open`.
                        BrowseLoadState(state: listed.state, isShown: isShown, retry: { send(.open) }).accessibilityHidden(!isShown)
                    }
                }
                .earlyCoverList(earlyRows, isShown: isShown)
                // Without headings, the first row has the same space above it as in Releases.
                .contentMargins(.top, listed?.sort == .newest || listed?.sort == .oldest ? 12 : nil, for: .scrollContent)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    positions.list = frame
                    updateVisibleLetter()
                }
                if view?.showsLetterRail == true {
                    LetterRailView(rail: $rail, reverse: view?.sort == .zToA) { letter in
                        jumpOpen = true
                        send(.jump(letter: letter))
                    }
                    .id(view?.sort)
                    .accessibilityHidden(!isShown)
                }
            }
            .background(Color(.systemGroupedBackground))
            .onChange(of: view, initial: true) { old, new in
                listed = new
                positions.demand.setRows((new?.rows ?? []).map(\.id))
                positions.headings = Dictionary((new?.rows ?? []).map { ($0.id, $0.heading ?? "#") }) { first, _ in first }
                if old?.sort != new?.sort || old?.filter != new?.filter || old?.layout != new?.layout {
                    // The list cancels the move to the row of the earlier jump, so the rail must not wait for it.
                    rail = LetterRail()
                    jumpOpen = false
                }
                if old?.sort != new?.sort || old?.filter != new?.filter || new?.rows.isEmpty != false {
                    positions.cancel()
                }
                if old?.layout != new?.layout {
                    positions.cancel()
                    positions.frames.removeAll()
                }
                if let jump = new?.jump, jump.number != usedJump {
                    usedJump = jump.number
                    place(jump.rowId, at: nil, with: proxy)
                } else if let oldFirst = old?.rows.first?.id,
                          oldFirst != new?.rows.first?.id,
                          new?.rows.contains(where: { $0.id == oldFirst }) == true,
                          let kept = positions.kept,
                          new?.rows.contains(where: { $0.id == kept.id }) == true {
                    place(kept.id, at: kept.minY, with: proxy)
                } else {
                    positions.stopKeepingVisibleRows()
                }
                if old?.sort != new?.sort {
                    positions.frames.removeAll()
                }
            }
            .onChange(of: isShown) { _, shown in
                guard shown, let listed else { return }
                start(positions.demand.shownAgain(), of: listed)
            }
        }
    }

    private var earlyRows: [EarlyCoverRow] {
        guard let listed else { return [] }
        let groups = listed.groups.isEmpty ? [listed.rows[...]] : listed.groups.map { listed.rows(of: $0) }
        return groups.flatMap { rows in
            phoneListEarlyCovers(rows.map(ArtistBrowseItem.init), view: listed.layout.listView) {
                Cover($0.row.imageUrl, source: .index)
            }
        }
    }

    @ViewBuilder
    private func rows(_ rows: ArraySlice<ArtistBrowseRow>, of listed: ArtistBrowseView) -> some View {
        if listed.layout == .tiles {
            TileRows(rows: rows.map(ArtistBrowseItem.init)) { item in
                browseRow(item.row, of: listed)
            }
        } else {
            ForEach(rows, id: \.id) { row in
                browseRow(row, of: listed).earlyCoverRow(row.id)
            }
        }
    }

    private func browseRow(_ row: ArtistBrowseRow, of listed: ArtistBrowseView) -> some View {
        ArtistBrowseRowView(row: row, view: listed.layout.listView)
            .background {
                GeometryReader { geometry in
                    let frame = geometry.frame(in: .global)
                    Color.clear
                        .onChange(of: frame, initial: true) { _, frame in
                            positions.frameChanged(row.id, to: frame)
                            updateVisibleLetter()
                        }
                }
            }
            .background { ScrollViewFinder { positions.scrollView = $0 } }
            .accessibilityHidden(!isShown)
            .onAppear { appeared(row, of: listed) }
            .onDisappear {
                positions.frames[row.id] = nil
                positions.demand.disappeared(row.id)
            }
    }

    private func scrollID(for id: String) -> String {
        guard let listed, listed.layout == .tiles else { return id }
        let groups = listed.groups.isEmpty ? [listed.rows[...]] : listed.groups.map { listed.rows(of: $0) }
        for rows in groups {
            if let index = rows.firstIndex(where: { $0.id == id }) {
                return rows[index - (index - rows.startIndex) % 2].id
            }
        }
        return id
    }

    private func heading(_ letter: String) -> some View {
        Text(letter)
            .foregroundStyle(.textMuted)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHidden(!isShown)
            .background {
                GeometryReader { geometry in
                    let height = geometry.size.height
                    Color.clear.onChange(of: height, initial: true) { _, height in
                        positions.headerHeight = height + 16
                    }
                }
            }
    }

    private func place(_ id: String, at minY: CGFloat?, with proxy: ScrollViewProxy) {
        let number = positions.start(id, at: minY)
        positions.demand.earlierRows.startSettling()
        Task { @MainActor in
            let settled = await positions.place(number) { id in
                withoutAnimation { proxy.scrollTo(scrollID(for: id), anchor: .top) }
            }
            guard settled else { return }
            if positions.demand.earlierRows.settled(), isShown, let listed { reachedStart(listed) }
            guard jumpOpen else { return updateVisibleLetter() }
            jumpOpen = false
            // Near the end of the list, the row cannot go to the top. Thus the rail takes the letter that the list
            // shows after its layout, not the letter of the row.
            rail.arrived(positions.first.flatMap { positions.headings[$0.id] })
        }
    }

    private func appeared(_ row: ArtistBrowseRow, of listed: ArtistBrowseView) {
        start(positions.demand.appeared(row.id, isShown: isShown), of: listed)
    }

    private func start(_ loads: ArtistRowDemand.Loads, of listed: ArtistBrowseView) {
        if loads.later { reachedEnd(listed) }
        if loads.earlier { reachedStart(listed) }
    }

    private func updateVisibleLetter() {
        // While the list settles, it can show other rows for a moment.
        guard positions.settling == nil, let first = positions.first else { return }
        let letter = positions.headings[first.id]
        if rail.visible != letter { rail.show(letter) }
    }

    private func withoutAnimation(_ action: () -> Void) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction, action)
    }
}

private struct ArtistBrowseItem: Identifiable {
    let row: ArtistBrowseRow
    var id: String { row.id }
}

private struct ArtistBrowseRowView: View {
    let row: ArtistBrowseRow
    let view: ListView

    var body: some View {
        LibraryRouteLink(route: row.target.route, view: view) {
            ReleaseRowLabel(route: row.target.route, title: row.name, isExplicit: row.isExplicit, subtitle: row.subtitle,
                            cover: Cover(row.imageUrl, source: .index), color: ColorTokens.entity(row.dot),
                            showsTypeDotInRows: true, marker: rowLinkMarker(state: row.linkState, hollow: row.hollow),
                            view: view)
        }
        .buttonStyle(.plain)
        .accessibilityHint(row.linkState.map { linkStateView(state: $0, language: appLanguage).helpText } ?? "")
    }
}
#endif
