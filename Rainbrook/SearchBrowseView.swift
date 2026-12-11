#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

struct SearchBrowseView: View {
    /// Nil while a search text shows the results. The lists stay, so each one keeps its scroll position.
    let tab: BrowseTab?
    let recent: RecentFeedsView?
    let artists: ArtistBrowseView?
    let tracks: RecentTracksView?
    let reachedEnd: (RecentFeedsView) -> Void
    let sendArtist: (ArtistBrowseEvent) -> Void
    let reachedTracksEnd: () -> Void

    var body: some View {
        ZStack {
            NewestBrowseList(filter: recent?.filter, rows: recent?.rows ?? [], state: recent?.state,
                             isShown: tab == .releases, reachedEnd: { if let recent { reachedEnd(recent) } },
                             label: RecentSearchReleaseRow.init)
                .opacity(tab == .releases ? 1 : 0)
                .allowsHitTesting(tab == .releases)
            ArtistBrowseListView(view: artists, isShown: tab == .artists, send: sendArtist)
                .opacity(tab == .artists ? 1 : 0)
                .allowsHitTesting(tab == .artists)
            NewestBrowseList(filter: tracks?.filter, rows: tracks?.rows ?? [], state: tracks?.state,
                             isShown: tab == .tracks, reachedEnd: reachedTracksEnd, label: RecentTrackRowView.init)
                .opacity(tab == .tracks ? 1 : 0)
                .allowsHitTesting(tab == .tracks)
        }
    }
}

/// The list of **Releases** and of **Tracks**: the newest rows first, with no heading.
private struct NewestBrowseList<Row: Identifiable, Label: View>: View {
    let filter: FilterState?
    let rows: [Row]
    let state: ListState?
    let isShown: Bool
    let reachedEnd: () -> Void
    let label: (Row) -> Label

    var body: some View {
        List {
            if let filter, let state {
                Group {
                    if let line = FilterStateText.line(filter) { Text(line).foregroundStyle(.secondary) }
                    ForEach(rows) { row in
                        label(row)
                            .onAppear {
                                if rows.suffix(20).contains(where: { $0.id == row.id }) { reachedEnd() }
                            }
                    }
                    BrowseLoadState(state: state)
                }
                // The modifier on the List does not hide its rows from VoiceOver.
                .accessibilityHidden(!isShown)
            }
        }
        .contentMargins(.top, 12, for: .scrollContent)
    }
}

/// The crate gives the complete second line, so the label adds no type word.
private struct RecentTrackRowView: View {
    let row: RecentTrackRow

    var body: some View {
        NavigationLink(value: row.target.route) {
            TrackRowLabel(trackGuid: row.trackGuid, title: row.title, subtitle: row.subtitle,
                          cover: Cover(row.imageURL, source: .index), duration: row.durationSecs.map { Int(clamping: $0) },
                          showsTypeDotInRows: true, subtitleIsMuted: row.subtitleIsFallback,
                          addTarget: .track(feedGuid: row.feedGuid, trackGuid: row.trackGuid), anchorID: row.id)
        }
        .buttonStyle(.plain)
        .libraryRowMessage(anchorID: row.id)
    }
}

private struct BrowseLoadState: View {
    let state: ListState

    var body: some View {
        if state == .loading {
            ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Search")
        } else if case .failed(let text) = state {
            Text(text).foregroundStyle(.secondary)
        }
    }
}

@MainActor
private final class BrowseRowPositions {
    /// The row frames and the list frame are global. In a List cell, a named space of the List gives global values.
    var frames: [String: CGRect] = [:]
    var list: CGRect = .zero
    var headings: [String: String] = [:]
    var headerHeight: CGFloat = 36
    weak var scrollView: UIScrollView?
    private(set) var settling: (id: String, minY: CGFloat?)?
    private var number = 0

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
        return number
    }

    /// Puts the row of `start` at its global position. `scrollTo` of a List is exact only for the top, the center and
    /// the bottom, and it uses estimated heights for rows with no layout. Thus the row goes to the top first, and then
    /// the content offset corrects the difference that the layout shows. After the first correction, a scroll of the
    /// person stops the work. The result is false when a later call replaces this one.
    func place(_ current: Int, scrollToTop: (String) -> Void) async -> Bool {
        await Task.yield()
        guard current == number, let (id, minY) = settling else { return false }
        scrollToTop(id)
        var steady = 0
        var corrected = false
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
    @State private var positions = BrowseRowPositions()
    @State private var rail = LetterRail()
    @State private var usedJump: UInt64?
    @State private var jumpOpen = false
    @State private var sections: [ArtistBrowseSection] = []
    @State private var earlierIDs: Set<String> = []
    @State private var laterIDs: Set<String> = []

    private var showsRail: Bool {
        SearchBrowse.showsRail(tab: .artists, sort: view?.sort ?? .aToZ)
            && (!(view?.rows.isEmpty ?? true) || jumpOpen)
    }

    var body: some View {
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                List {
                    if let view {
                        if let line = FilterStateText.line(view.filter) {
                            Text(line).foregroundStyle(.secondary).accessibilityHidden(!isShown)
                        }
                        // The row stays while the list has earlier rows, so a load does not move the rows below it.
                        if view.hasEarlier, !view.rows.isEmpty {
                            Group {
                                if case .failed = view.earlierState { BrowseLoadState(state: view.earlierState) }
                                else { BrowseLoadState(state: .loading) }
                            }
                            .accessibilityHidden(!isShown)
                        }
                        ForEach(sections) { section in
                            Section {
                                ForEach(section.rows, id: \.id) { row in
                                    ArtistBrowseRowView(row: row)
                                        .id(row.id)
                                        .background {
                                            GeometryReader { geometry in
                                                let frame = geometry.frame(in: .global)
                                                Color.clear
                                                    .onChange(of: frame, initial: true) { _, frame in
                                                        positions.frames[row.id] = frame
                                                        updateVisibleLetter()
                                                    }
                                            }
                                        }
                                        .background { ScrollViewFinder { positions.scrollView = $0 } }
                                        .accessibilityHidden(!isShown)
                                        .onAppear { appeared(row, view: view) }
                                        .onDisappear { positions.frames[row.id] = nil }
                                }
                            } header: {
                                if let heading = section.heading {
                                    Text(heading)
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
                            }
                        }
                        BrowseLoadState(state: view.state).accessibilityHidden(!isShown)
                    }
                }
                // Without headings, the first row has the same space above it as in Releases.
                .contentMargins(.top, view?.sort == .newest ? 12 : nil, for: .scrollContent)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    positions.list = frame
                    updateVisibleLetter()
                }
                if showsRail {
                    LetterRailView(rail: $rail) { letter in
                        jumpOpen = true
                        send(.jump(letter: letter))
                    }
                    .accessibilityHidden(!isShown)
                }
            }
            .background(Color(.systemGroupedBackground))
            .onChange(of: view, initial: true) { old, new in
                sections = new?.sections ?? []
                earlierIDs = Set((new?.rows.prefix(20) ?? []).map(\.id))
                laterIDs = Set((new?.rows.suffix(20) ?? []).map(\.id))
                positions.headings = Dictionary((new?.rows ?? []).map { ($0.id, $0.heading ?? "#") }) { first, _ in first }
                if let jump = new?.jump, jump.number != usedJump {
                    usedJump = jump.number
                    place(jump.rowId, at: nil, with: proxy)
                } else if let oldFirst = old?.rows.first?.id,
                          oldFirst != new?.rows.first?.id,
                          new?.rows.contains(where: { $0.id == oldFirst }) == true,
                          let kept = positions.kept,
                          new?.rows.contains(where: { $0.id == kept.id }) == true {
                    place(kept.id, at: kept.minY, with: proxy)
                }
                if old?.sort != new?.sort {
                    positions.frames.removeAll()
                }
            }
        }
    }

    private func place(_ id: String, at minY: CGFloat?, with proxy: ScrollViewProxy) {
        let number = positions.start(id, at: minY)
        Task { @MainActor in
            let settled = await positions.place(number) { id in
                withoutAnimation { proxy.scrollTo(id, anchor: .top) }
            }
            guard settled else { return }
            guard jumpOpen else { return updateVisibleLetter() }
            jumpOpen = false
            // Near the end of the list, the row cannot go to the top. Thus the rail takes the letter that the list
            // shows after its layout, not the letter of the row.
            rail.arrived(positions.first.flatMap { positions.headings[$0.id] })
        }
    }

    private func appeared(_ row: ArtistBrowseRow, view: ArtistBrowseView) {
        if laterIDs.contains(row.id), view.canLoadMore { send(.loadMore) }
        if earlierIDs.contains(row.id), view.canLoadEarlier {
            send(.loadEarlier)
        }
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

private struct ArtistBrowseRowView: View {
    let row: ArtistBrowseRow

    var body: some View {
        NavigationLink(value: row.target.route) {
            ReleaseRowLabel(route: row.target.route, title: row.name, subtitle: row.subtitle,
                            cover: Cover(row.imageURL, source: .index), color: ColorTokens.entity(row.dot),
                            showsTypeDotInRows: true, hollowDot: row.hollow)
        }
        .buttonStyle(.plain)
    }
}
#endif
