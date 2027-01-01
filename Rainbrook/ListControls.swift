#if os(iOS)
import SwiftUI
import RainbrookCore

struct ListControls: View {
    let list: ListID
    @Binding var sort: ListSort
    @Binding var view: ListView
    var show: Binding<ReleaseShow>? = nil

    var body: some View {
        Menu {
            ForEach(ListMenu(list: list).groups) { group in
                if group.group != .show || show != nil {
                    // A titled section shows the group heading, and a toggle shows the check mark (ADR 0046 item 11).
                    Section(group.title) {
                        ForEach(group.entries, id: \.self) { entry in
                            Toggle(isOn: isSelected(entry, in: group.group)) {
                                if let symbol = entry.symbol {
                                    Label(entry.title, systemImage: symbol)
                                } else {
                                    Text(entry.title)
                                }
                            }
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Sort and View")
    }

    private func isSelected(_ entry: ListMenu.Entry, in group: ListMenu.Group) -> Binding<Bool> {
        Binding {
            switch group {
            case .sort: entry == .sort(sort)
            case .show: entry == .show(show?.wrappedValue ?? .all)
            case .view: entry == .view(view)
            }
        } set: { isOn in
            guard isOn else { return }
            switch entry {
            case .sort(let value): sort = value
            case .show(let value): show?.wrappedValue = value
            case .view(let value): view = value
            }
        }
    }
}

/// The tiles of a list in two columns of the same width, one `TilePair` for each List row. The default alignment is
/// the vertical center of the row, so a tile with a one-line title went lower than a tile with a two-line title.
/// `.top` puts each tile at the top of its row (operator finding of 2026-12-19). The UI test
/// `checkTilesAlignAtTheTop` is the guard.
struct TileRows<Row: Identifiable, Tile: View>: View {
    let rows: [Row]
    var earlySection = ""
    @ViewBuilder let tile: (Row) -> Tile

    var body: some View {
        ForEach(TilePair.pairs(rows)) { pair in
            HStack(alignment: .top, spacing: 16) {
                ForEach(pair.rows) { row in
                    tile(row).frame(maxWidth: .infinity, alignment: .leading)
                        .earlyCoverTileWidth()
                }
                if pair.rows.count == 1 { Color.clear.frame(maxWidth: .infinity) }
            }
            .listRowSeparator(.hidden)
            .earlyCoverRow(pair.id, section: earlySection)
        }
    }
}

/// ADR 0044 items 13 and 52: a long press on a tile opens **More** of that tile. `TileRows` puts two tiles in one List row,
/// and a List gives a context menu and slide actions to the full row. Thus the right tile opened the menu of the left tile,
/// and **Remove from Library** removed the incorrect item. Do not use `contextMenu` or `swipeActions` in a tile.
/// A long press gesture on a `Button` stops the scroll of the list, so this style has the tap and the long press.
/// With no `longPress`, the button has the plain style.
struct TileButtonStyle: PrimitiveButtonStyle {
    let longPress: (() -> Void)?

    func makeBody(configuration: Configuration) -> some View {
        if let longPress {
            TileButton(configuration: configuration, longPress: longPress)
        } else {
            Button(configuration).buttonStyle(.plain)
        }
    }

    private struct TileButton: View {
        let configuration: Configuration
        let longPress: () -> Void
        @State private var isPressed = false

        var body: some View {
            configuration.label
                .contentShape(Rectangle())
                .opacity(isPressed ? 0.6 : 1)
                .onTapGesture { configuration.trigger() }
                .onLongPressGesture(perform: longPress) { isPressed = $0 }
        }
    }
}

struct PhoneListRow<Row, ID: Hashable>: Identifiable {
    let value: Row
    let id: ID
}

func phoneListEarlyCovers<Row: Identifiable>(
    _ rows: [Row], view: ListView, section: String = "", cover: @escaping (Row) -> Cover?
) -> [EarlyCoverRow] {
    if view == .tiles {
        return TilePair.pairs(rows).map { pair in
            pair.earlyCoverRow(section: section) { row, width, scale in
                coverRequest(cover(row), width: width, scale: scale).map { [$0] } ?? []
            }
        }
    }
    return EarlyCoverRow.rows(rows, id: \.id, section: section, cover: cover)
}

struct LibraryListSections<Row: ListSortable & Identifiable & Sendable, Content: View>: View where Row.ID == String {
    let rows: [Row]
    let sort: ListSort
    let view: ListView
    var heading: String?
    var headingActionTitle: String?
    var headingAction: (() -> Void)?
    var emptyText: String?
    var keepsOrder = false
    var rowsAreSorted = false
    var librarySections: [LibrarySection]?
    var trailingIDs: Set<String> = []
    /// ADR 0046 item 9: an accent row at the end of the last section, such as **Add Private Feed…**.
    var lastRowTitle: String?
    var lastRowAction: (() -> Void)?
    var earlySection = ""
    var artwork: ((Row) -> EntityCoverArtwork)? = nil
    @ViewBuilder let content: (Row) -> Content

    var earlyRows: [EarlyCoverRow] {
        guard let artwork else { return [] }
        func requests(_ row: Row, _ width: CGFloat, _ scale: CGFloat) -> [CoverRequest] {
            EarlyCoverRow.artwork(artwork(row), width: width, scale: scale)
        }
        return sections.flatMap { section in
            let sectionID = earlySection + section.key
            if view == .tiles {
                return TilePair.pairs(section.rows).map { $0.earlyCoverRow(section: sectionID, artwork: requests) }
            }
            return section.rows.map { row in
                EarlyCoverRow(id: EarlyCoverID(row.id, section: sectionID)) { _, scale in requests(row, 44, scale) }
            }
        }
    }

    var body: some View {
        if earlySection.isEmpty, artwork != nil {
            sectionViews.earlyCoverList(earlyRows)
        } else {
            sectionViews
        }
    }

    private var sectionViews: some View {
        let sections = sections
        return ForEach(sections, id: \.key) { section in
            Section {
                if section.rows.isEmpty, let emptyText { Text(emptyText) }
                if view == .tiles {
                    TileRows(rows: section.rows, earlySection: earlySection + section.key, tile: content)
                } else {
                    ForEach(section.rows) { row in
                        content(row).earlyCoverRow(row.id, section: earlySection + section.key)
                    }
                }
                if section.key == sections.last?.key, let lastRowTitle, let lastRowAction {
                    Button(lastRowTitle, action: lastRowAction)
                        .foregroundStyle(Color(token: ColorTokens.accent))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            } header: {
                VStack(alignment: .leading) {
                    if section.key == sections.first?.key, let heading {
                        HStack {
                            Text(heading).foregroundStyle(.textMuted)
                            if let headingActionTitle, let headingAction {
                                Spacer()
                                Button(headingActionTitle, action: headingAction)
                                    .buttonStyle(.borderless)
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                        }
                        .textCase(nil)
                    }
                    if !section.letter.isEmpty { Text(section.letter).foregroundStyle(.textMuted) }
                }
            }
        }
    }

    private var sections: [(key: String, letter: String, rows: [Row])] {
        if let librarySections {
            var sections = librarySections.compactMap { section -> (key: String, letter: String, rows: [Row])? in
                let ids = Set(section.ids).subtracting(trailingIDs)
                let sectionRows = rows.filter { ids.contains($0.id) }
                return sectionRows.isEmpty ? nil : (key: section.letter, letter: section.letter, rows: sectionRows)
            }
            let trailing = rows.filter { trailingIDs.contains($0.id) }
            if !trailing.isEmpty { sections.append((key: "trailing", letter: "", rows: trailing)) }
            return sections
        }
        let orderedRows = rows.filter { !trailingIDs.contains($0.id) }
        let trailing = rows.filter { trailingIDs.contains($0.id) }
        let letters = keepsOrder ? [(letter: "", rows: orderedRows)] : ListOrder.letterSections(orderedRows, by: sort, presorted: rowsAreSorted)
        var sections = letters.filter { !$0.rows.isEmpty }.enumerated().map {
            (key: rowsAreSorted ? String($0.offset) : $0.element.letter,
             letter: $0.element.letter, rows: $0.element.rows)
        }
        if !trailing.isEmpty { sections.append((key: "trailing", letter: "", rows: trailing)) }
        if sections.isEmpty, heading != nil { sections.append((key: "", letter: "", rows: [])) }
        return sections
    }

}

/// ADR 0044 items 50 to 53: the one label of a release row and a track row on each screen. A wrapper view adds the
/// tap action, the selection circle and **More**.
struct LibraryItemLabel: View {
    let title: String
    let isExplicit: Bool
    let lines: [RowLine]
    let cover: Cover?
    let color: ColorTokens.Pair
    let view: ListView
    var subtitleSymbol: String?
    var pending = false
    var state: LibraryItemState?
    var waitReason: String?
    var stateTap: ((DownloadTap) -> Void)?
    var number: Int?
    var layout: TrackRowLayout?
    var listening: RowListeningLook?
    var isPlaying = false
    var titleIsMuted = false
    var isPrivate = false
    var entityArtwork: EntityCoverArtwork?
    var trackTile = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.listNumberText) private var listNumberText
    @Environment(\.isLibraryList) private var isLibraryList
    /// Half of the height of a capital letter of the caption text. It puts the dot at the middle of the first line.
    @ScaledMetric(relativeTo: .caption) private var dotRise = 4.0

    /// ADR 0044 item 51: at an accessibility text size, the row shows its complete text on as many lines as it needs.
    private var wrapsText: Bool { dynamicTypeSize.isAccessibilitySize }

    @ViewBuilder private func artwork(size: CGFloat?) -> some View {
        if let entityArtwork {
            EntityArtworkView(artwork: entityArtwork, color: color, size: size)
        } else {
            BrowserArtwork(cover: cover, color: color, size: size)
        }
    }

    var body: some View {
        if view == .tiles {
            VStack(alignment: .leading, spacing: 6) {
                artwork(size: nil)
                titleText.font(.headline).lineLimit(wrapsText ? nil : 2)
                if !trackTile { privateMark }
                rowLines
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        } else {
            HStack {
                if let number = shownNumber { numberColumn(number) }
                rowArtwork
                VStack(alignment: .leading, spacing: 4) {
                    titleText
                        .lineLimit(TrackRowLayout.titleLines(layout, isAccessibilitySize: wrapsText))
                        .fixedSize(horizontal: false, vertical: layout == .episode)
                    privateMark
                    rowLines
                    if pending { ProgressView().controlSize(.mini).accessibilityLabel("Loading") }
                    // The state icon gives the count to VoiceOver.
                    if wrapsText, let count = state?.countText {
                        Text(count).font(.caption).foregroundStyle(.textMuted).accessibilityHidden(true)
                    }
                    if let waitReason {
                        Text(waitReason)
                            .font(.caption)
                            .foregroundStyle(.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityHidden(true)
                    }
                }
                Spacer(minLength: 0)
                stateIcons
            }
            .frame(minHeight: TrackRowLayout.minHeight(layout))
            .padding(.vertical, waitReason == nil ? 0 : 9)
            .contentShape(Rectangle())
        }
    }

    private var rowArtwork: some View {
        let size = TrackRowLayout.coverSize(layout)
        return artwork(size: size)
            .overlay {
                if isPlaying && (layout == .manyReleases || layout == .episode) { ArtworkBars() }
            }
            .overlay {
                if layout == .episode, let progress = listening?.progress {
                    Color.black.opacity(0.75)
                        .overlay(alignment: .leading) {
                            Color(token: ColorTokens.accent).frame(width: size * progress)
                        }
                        .frame(height: 4)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .clipShape(RoundedRectangle(cornerRadius: ColorTokens.artRadius(edge: size)))
                        .accessibilityHidden(true)
                }
            }
    }

    @ViewBuilder
    private var privateMark: some View {
        if isPrivate {
            Text(privateFeedRowMark(language: appLanguage)).font(.caption).foregroundStyle(.textMuted)
        }
    }

    private var lineSymbol: String? {
        trackTile && isPrivate ? "lock.fill" : subtitleSymbol
    }

    @ViewBuilder
    private var rowLines: some View {
        if view == .tiles && !trackTile && iconState != nil {
            // ADR 0044 item 13: the icon is at the end of the first line. Its target is higher than the line.
            HStack(alignment: .top) {
                firstLine
                Spacer(minLength: 0)
                stateIcons.padding(.vertical, -14)
            }
        } else {
            firstLine
        }
        ForEach(lines.indices.dropFirst(), id: \.self) { index in
            rowLine(RowLineText(lines[index]), symbol: nil)
        }
    }

    @ViewBuilder
    private var firstLine: some View {
        if let first = lines.first {
            rowLine(RowLineText(first), symbol: lineSymbol)
        } else if let lineSymbol {
            rowLine(nil, symbol: lineSymbol)
        }
    }

    private func rowLine(_ line: RowLineText?, symbol: String?) -> some View {
        let rise = dotRise
        let parts = line?.parts.compactMap { part -> Text? in
            guard let text = part.visible else { return nil }
            let label = Text(text)
            if part.style == .duration { return label.monospacedDigit() }
            if part.usesAccent {
                let marked = part.symbol.map { Text("\(Image(systemName: $0)) \(label)") } ?? label
                return marked.foregroundStyle(Color(token: ColorTokens.accent))
            }
            return label
        } ?? []
        let text = parts.dropFirst().reduce(parts.first) { joined, part in
            joined.map { $0 + Text(RowLineText.separator) + part }
        }
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let symbol {
                let icon = Image(systemName: symbol)
                if trackTile {
                    icon.font(.caption2).accessibilityLabel(privateFeedRowMark(language: appLanguage))
                } else {
                    icon.accessibilityHidden(true)
                }
            }
            if let dot = line?.dot {
                LinkStateDot(marker: dot.hollow ? .hollow : .filled, color: ColorTokens.entity(dot.color))
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + rise }
            }
            if let text, let line {
                text.accessibilityLabel(line.spoken)
                    .lineLimit(line.lineLimit(isAccessibilitySize: wrapsText, isTile: view == .tiles))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.caption)
        .foregroundStyle(.textMuted)
    }

    private var shownNumber: Int? { TrackRowLayout.showsNumber(layout) ? number : nil }

    /// musicindex ADR 0141 R-TRACKROW-1: the hidden text gives the column of the list its width in the same text
    /// style. The number or the bars icon is at the center of the column.
    private func numberColumn(_ number: Int) -> some View {
        ZStack {
            Text(listNumberText ?? NumberColumn.widestText([number]) ?? "").monospacedDigit().hidden()
            if isPlaying && layout == .oneRelease {
                NowPlayingBars().foregroundStyle(Color(token: ColorTokens.accent))
            } else {
                Text(number, format: .number.grouping(.never).locale(appLocale)).monospacedDigit().foregroundStyle(.textMuted)
            }
        }
    }

    private var titleText: some View {
        ExplicitTitle(title: titleLabel, isExplicit: isExplicit)
    }

    private var titleLabel: Text {
        if isPlaying && layout == .episode {
            Text(title).foregroundStyle(Color(token: ColorTokens.accent))
        } else if titleIsMuted || (layout == .episode && listening?.played == true) {
            Text(title).foregroundStyle(Color.textMuted)
        } else if isPlaying && layout == .oneRelease {
            Text(title).foregroundStyle(Color(token: ColorTokens.accent))
        } else {
            Text(title)
        }
    }

    @ViewBuilder
    private var stateIcons: some View {
        if state != nil {
            LibraryStateIcon(state: iconState, waitReason: waitReason, tap: stateTap, hasColumn: view == .rows)
        }
    }

    private var iconState: LibraryItemState? { state?.rowIconState(isLibraryList: isLibraryList) }

}

struct LinkStateDot: View {
    let marker: LinkMarker
    let color: ColorTokens.Pair

    var body: some View {
        if marker != .none {
            Circle()
                .fill(marker == .filled ? Color(token: color) : Color.clear)
                .overlay { if marker != .filled { Circle().strokeBorder(Color(token: color), lineWidth: 1.5) } }
                .frame(width: ColorTokens.typeDotSize, height: ColorTokens.typeDotSize)
                .accessibilityHidden(true)
        }
    }
}

/// The shared track label reads one `LibraryItemState` (musicindex ADR 0179).
@MainActor
struct TrackRowLabel: View {
    @EnvironmentObject private var library: LibraryModel
    let feedGuid: String?
    let trackGuid: String?
    let title: String
    let isExplicit: Bool
    let lines: [RowLine]
    let cover: Cover?
    var number: Int?
    var layout: TrackRowLayout?
    var listening: RowListeningLook?
    var pending = false
    var color = ColorTokens.track
    var titleIsMuted = false
    var isPrivate = false
    var addTarget: LibraryAddTarget?
    var anchorID: String?
    var more: (() -> Void)?
    var selecting = false
    /// musicindex ADR 0171 R-QUEUELOOK-1: a row of the queue screen has no state icon, and the artist is its second line.
    var showsState = true
    @Environment(\.playingTrack) private var playingTrack

    private var privateTrack: LibraryTrack? {
        library.contents.allTracks.first { $0.trackGuid == trackGuid && $0.isPrivate }
    }

    var body: some View {
        if showsState {
            TrackStateControl(trackGuid: trackGuid, title: title, addTarget: addTarget,
                              anchorID: anchorID, more: more, selecting: selecting) { state, reason, tap in
                label(state: state, waitReason: reason, tap: tap)
            }
        } else {
            label()
        }
    }

    private func label(state: LibraryItemState? = nil, waitReason: String? = nil,
                       tap: ((DownloadTap) -> Void)? = nil) -> some View {
        LibraryItemLabel(
            title: title, isExplicit: isExplicit, lines: lines, cover: cover, color: color, view: .rows,
            pending: pending, state: state, waitReason: waitReason, stateTap: tap, number: number, layout: layout,
            listening: listening,
            isPlaying: layout != nil && playingTrack?.isRow(feedGuid: feedGuid, trackGuid: trackGuid) == true,
            titleIsMuted: titleIsMuted, isPrivate: isPrivate || (showsState && privateTrack != nil)
        )
    }
}

/// Each track row uses the same state, tap handler and sheet. The player has `PlayerStateMenu`.
@MainActor
struct TrackStateControl<Content: View>: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.libraryRowActions) private var actions
    @State private var showingMore = false
    let trackGuid: String?
    let title: String
    var addTarget: LibraryAddTarget?
    var anchorID: String?
    var more: (() -> Void)?
    var selecting = false
    @ViewBuilder let content: (LibraryItemState?, String?, ((DownloadTap) -> Void)?) -> Content

    @ViewBuilder var body: some View {
        let state = trackGuid.map { downloads.state(trackGuid: $0, library: library) }
        let reason = trackGuid.flatMap { downloads.waitReason(trackGuid: $0) }
        if more != nil {
            content(state, reason, handler(state))
        } else {
            content(state, reason, handler(state))
                .rowMoreSheet(for: moreItem, isPresented: $showingMore)
        }
    }

    private var moreItem: LibraryMoreItem? {
        library.contents.allTracks.first { $0.trackGuid == trackGuid }
            .map { LibraryMoreItem(track: $0, anchorID: anchorID ?? $0.trackGuid) }
    }

    private func handler(_ state: LibraryItemState?) -> ((DownloadTap) -> Void)? {
        guard !selecting, let state else { return nil }
        if libraryItemTap(state: state) == .more && more == nil && (moreItem == nil || actions == nil) { return nil }
        if libraryItemTap(state: state) == .addToLibrary && (addTarget == nil || actions == nil) { return nil }
        return { tap in
            switch tap {
            case .addToLibrary:
                if let addTarget {
                    actions?.add(addTarget, anchorID: anchorID ?? trackGuid ?? title, client: follows.client,
                                 library: library, downloads: downloads, undoCenter: undoCenter)
                }
            case .more: if let more { more() } else { showingMore = true }
            case .stopDownload: if let trackGuid { downloads.stop([trackGuid]) }
            case .retryDownload:
                let tracks: [LibraryTrack]
                if case .tracks(let values)? = addTarget { tracks = values }
                else { tracks = library.contents.allTracks.filter { $0.trackGuid == trackGuid } }
                downloads.enqueue(tracks)
            }
        }
    }
}

/// ADR 0044 item 52: the release route gives the Library state.
@MainActor
struct ReleaseRowLabel: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.libraryRowActions) private var actions
    @State private var showingMore = false
    let route: BrowserRoute
    let title: String
    let isExplicit: Bool
    let lines: [RowLine]
    let cover: Cover?
    var color = ColorTokens.feed
    var addTarget: LibraryAddTarget?
    var anchorID: String?
    var more: (() -> Void)?
    var view: ListView = .rows

    private var feedGuid: String? { route.libraryFeedGuid }

    private var release: LibraryRelease? { feedGuid.flatMap { guid in library.contents.releases.first { $0.feedGuid == guid } } }

    var body: some View {
        let state = feedGuid.map { _ in release.map { downloads.state(release: $0, library: library) } ?? .notInLibrary }
        LibraryItemLabel(
            title: title, isExplicit: isExplicit, lines: lines, cover: cover, color: color,
            view: view, state: state, stateTap: handler(state)
        )
        .rowMoreSheet(for: moreItem, isPresented: $showingMore)
    }

    private var moreItem: LibraryMoreItem? {
        release.map { LibraryMoreItem(release: $0, anchorID: anchorID ?? $0.feedGuid) }
    }

    private func handler(_ state: LibraryItemState?) -> ((DownloadTap) -> Void)? {
        guard let state else { return nil }
        if libraryItemTap(state: state) == .more && more == nil && (moreItem == nil || actions == nil) { return nil }
        if libraryItemTap(state: state) == .addToLibrary && (addTarget == nil || actions == nil) { return nil }
        return { tap in
            switch tap {
            case .addToLibrary:
                if let addTarget {
                    actions?.add(addTarget, anchorID: anchorID ?? feedGuid ?? title, client: follows.client,
                                 library: library, downloads: downloads, undoCenter: undoCenter)
                }
            case .more: if let more { more() } else { showingMore = true }
            case .stopDownload: downloads.stop(Set(release?.tracks.map(\.trackGuid) ?? []))
            case .retryDownload: downloads.enqueue(release?.tracks ?? [])
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var isLibraryList = false
    @Entry var listNumberText: String? = nil
    /// musicindex ADR 0141: the track that plays now, or nil when no track plays.
    @Entry var playingTrack: PlayingTrack? = nil
    @Entry var listHasMore = false
}

extension View {
    /// Gives the track numbers of a list one column (musicindex ADR 0141 R-TRACKROW-1). Use it on each list that shows
    /// a number.
    func numberColumn(for numbers: some Sequence<Int>) -> some View {
        environment(\.listNumberText, NumberColumn.widestText(numbers))
    }

    /// Use it on a list that has rows with **More** and link rows. The arrow of a `RowLink` then gets the width of
    /// **More** (ADR 0044 item 15).
    func moreColumn() -> some View { environment(\.listHasMore, true) }
}

/// musicindex ADR 0141 R-TRACKROW-3: on the row that plays now, the bars icon is on the artwork.
struct ArtworkBars: View {
    var body: some View {
        ZStack {
            Rectangle().fill(Color.black.opacity(0.45)).artCorners()
            // The cover has a fixed size, so a larger icon goes past its edge.
            NowPlayingBars().font(.system(size: 17)).foregroundStyle(.white)
        }
    }
}

/// musicindex ADR 0141: the bars icon of the row that plays now.
struct NowPlayingBars: View {
    var body: some View {
        Image(systemName: "chart.bar.fill").imageScale(.small).accessibilityLabel("Now playing")
    }
}

/// The link of a list row. The arrow of the system is narrower than **More**, and it moved the state icon of the link
/// rows by 30 points. In a list with **More**, the row draws the arrow itself at the same position.
struct RowLink<Label: View>: View {
    let route: BrowserRoute
    var hasStateIcon = true
    @ViewBuilder let label: () -> Label
    @Environment(\.listHasMore) private var listHasMore

    var body: some View {
        let drawsArrow = listHasMore && hasStateIcon
        NavigationLink(value: route) {
            HStack {
                label()
                if drawsArrow {
                    Image(systemName: "chevron.forward").font(.body.weight(.semibold)).imageScale(.small)
                        .foregroundStyle(.tertiary)
                        .frame(width: MoreButton.width, alignment: .trailing)
                        .accessibilityHidden(true)
                }
            }
        }
        .navigationLinkIndicatorVisibility(drawsArrow ? .hidden : .automatic)
    }
}

/// ADR 0044 item 15: the icon of a row has the same frame with a tap and with no tap, and the count is at its left.
/// Thus the icons of a list are in one column.
struct LibraryStateIcon: View {
    @ScaledMetric private var symbolWidth = 20.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let state: LibraryItemState?
    var waitReason: String?
    var tap: ((DownloadTap) -> Void)?
    /// False in a tile. A tile has no column, so an icon with no tap keeps its own size there.
    let hasColumn: Bool

    var body: some View {
        if let state {
            icon(state)
        } else if hasColumn {
            Color.clear.frame(width: columnWidth, height: 44)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var columnWidth: CGFloat { max(44, symbolWidth) }

    private func icon(_ state: LibraryItemState) -> some View {
        let content = content(state)
        return Group {
            if let tap {
                Button { tap(libraryItemTap(state: state)) } label: { content.contentShape(Rectangle()) }
                    .buttonStyle(.borderless)
                    .accessibilityHint(libraryItemTap(state: state).hint)
            } else { content }
        }
        .foregroundStyle(state.color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(libraryItemWordWithReason(state: state, reason: waitReason, language: appLanguage))
    }

    /// The symbol is narrower than its frame, so the negative space puts the count near the ring.
    private func content(_ state: LibraryItemState) -> some View {
        let hasFrame = hasColumn || tap != nil
        return HStack(spacing: hasFrame ? -10 : 4) {
            // A row shows the count below its text at an accessibility text size.
            if let count = state.countText, !(hasColumn && dynamicTypeSize.isAccessibilitySize) {
                Text(count).font(.caption).monospacedDigit().lineLimit(1).fixedSize()
            }
            LibraryStatePicture(state: state)
                .frame(width: hasFrame ? columnWidth : nil)
                .frame(minHeight: hasFrame ? 44 : nil)
        }
    }
}

struct LibraryStatePicture: View {
    @ScaledMetric private var iconSize = 16.0
    let state: LibraryItemState
    /// The Library button of a page omits the stop square.
    var showsStop = true

    var body: some View {
        Group {
            if state == .queued {
                let stroke = iconSize / 10
                Circle()
                    .strokeBorder(style: StrokeStyle(lineWidth: stroke, lineCap: .round, dash: [stroke, 2 * stroke]))
                    .frame(width: iconSize, height: iconSize)
            } else if let symbol = state.symbol {
                Image(systemName: symbol).font(.system(size: iconSize))
            }
            else {
                ZStack {
                    Circle().stroke(lineWidth: 2).opacity(isDownloading ? 0.25 : 1)
                    if case .downloading(let fraction) = state {
                        Circle().trim(from: 0, to: min(1, max(0, fraction)))
                            .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        if showsStop { Rectangle().frame(width: iconSize * 0.3, height: iconSize * 0.3) }
                    }
                }
                .frame(width: iconSize, height: iconSize)
            }
        }
        .foregroundStyle(state.color)
    }

    private var isDownloading: Bool {
        if case .downloading = state { return true }
        return false
    }
}

#Preview("Episodes") {
    let states: [RowListening] = [.notStarted, .started(positionSecs: 1_800), .played]
    List {
        ForEach(states.indices, id: \.self) { index in
            let item = RowItem(kind: .episode, feedTitle: "A Show About Radio", // Log text
                               date: 1_798_675_200, durationSecs: 4_440, listening: states[index])
            HStack {
                LibraryItemLabel(title: "The First Broadcast", isExplicit: index == 0, // Log text
                                 lines: rowLines(list: .libraryEpisodes, item: item, language: appLanguage),
                                 cover: nil, color: ColorTokens.track, view: .rows,
                                 state: index == 0 ? .queued : .downloaded, layout: .episode,
                                 listening: rowListeningLook(item: item))
                MoreButton {}
            }
        }
    }
}

extension LibraryItemState {
    var countText: String? {
        guard case .partly(let count, let total) = self else { return nil }
        let format = IntegerFormatStyle<UInt32>.number.locale(appLocale)
        return appText("%1$@ of %2$@", format.format(count), format.format(total))
    }

    var color: Color {
        switch libraryItemColorRole(state: self) {
        case .secondary: .textMuted
        case .accent: Color(token: ColorTokens.accent)
        case .warning: Color(token: ColorTokens.warning)
        }
    }
}

extension DownloadTap {
    /// The VoiceOver hint of the tap of a state icon.
    var hint: String {
        switch self {
        case .addToLibrary: appText("Adds to the Library")
        case .more: appText("Opens More")
        case .stopDownload: appText("Stops the download")
        case .retryDownload: appText("Starts the download again")
        }
    }
}

/// A link of a Library row or tile. The tile grid is one List row, and a List row opens each NavigationLink in it.
/// Thus one tap on a tile opened the page of each tile (agent check, 2026-12-09). A tile opens only its own route.
struct LibraryRouteLink<Label: View>: View {
    let route: BrowserRoute
    let view: ListView
    /// The long press of a tile.
    var longPress: (() -> Void)?
    @ViewBuilder let label: () -> Label
    @Environment(\.openBrowserRoute) private var openRoute

    var body: some View {
        HStack(spacing: 0) {
            if view == .tiles {
                Button { openRoute(route) } label: { label() }
                    .buttonStyle(TileButtonStyle(longPress: longPress))
            } else {
                RowLink(route: route, label: label)
            }
        }
    }
}

struct FollowListRow: View {
    let row: LibraryFollowRow
    let view: ListView

    var body: some View {
        LibraryRouteLink(route: row.browserRoute, view: view) {
            LibraryItemLabel(
                title: row.title, isExplicit: row.isExplicit, lines: row.lines, cover: Cover(row.artworkUrl, source: .index),
                color: row.entityColor, view: view
            )
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityLabel(([row.title, row.isExplicit ? appText("Explicit") : ""]
            + row.lines.map { RowLineText($0).spoken }).filter { !$0.isEmpty }.joined(separator: RowLineText.spokenSeparator))
    }
}
#endif
