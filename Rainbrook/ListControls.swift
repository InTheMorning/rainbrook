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

/// ADR 0050 item 9: the view menu of a list with one sort, such as the **Releases** browse tab of Search.
struct ViewMenu: View {
    @Binding var view: ListView

    var body: some View {
        Menu {
            Section(ListMenu.Group.view.title) {
                ForEach(ListView.allCases, id: \.self) { value in
                    let entry = ListMenu.Entry.view(value)
                    Toggle(isOn: Binding { view == value } set: { if $0 { view = value } }) {
                        Label(entry.title, systemImage: entry.symbol ?? "")
                    }
                }
            }
        } label: {
            Image(systemName: ListMenu.Entry.view(view).symbol ?? "list.bullet").frame(width: 44, height: 44)
        }
        .accessibilityLabel(ListMenu.Group.view.title)
        .accessibilityValue(ListMenu.Entry.view(view).title)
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
                            Text(heading)
                            if let headingActionTitle, let headingAction {
                                Spacer()
                                Button(headingActionTitle, action: headingAction)
                                    .buttonStyle(.borderless)
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                        }
                        .textCase(nil)
                    }
                    if !section.letter.isEmpty { Text(section.letter) }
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
    let subtitle: String
    let cover: Cover?
    let typeWord: String
    let color: ColorTokens.Pair
    let date: Date?
    let view: ListView
    var subtitleSymbol: String?
    var showsTypeDotInRows = false
    var marker: LinkMarker = .filled
    var duration: Int?
    var pending = false
    var state: LibraryItemState?
    var stateTap: ((DownloadTap) -> Void)?
    /// The track number of a release.
    var number: Int?
    /// musicindex ADR 0141: the track row of a release or of a list of tracks from many releases. With nil, the row
    /// has the duration column of ADR 0044 item 51.
    var layout: TrackRowLayout?
    /// musicindex ADR 0175: the publish date of an episode. It is an item of the second line of a row.
    var episodeDate: String?
    /// musicindex ADR 0141: the row of the track that plays now.
    var isPlaying = false
    /// Search shows the type word before the subtitle (musicindex ADR 0122 R-CLIENT-4).
    var showsTypeWordInRows = false
    /// musicindex ADR 0122 R-CLIENT-3 item 3: a fallback text has the muted color.
    var titleIsMuted = false
    var subtitleIsMuted = false
    /// The start of `subtitle` that is a fallback text, when the line also has other text.
    var mutedPart: String?
    var isPrivate = false
    var entityArtwork: EntityCoverArtwork?
    var trackTile = false
    /// A tile of a group of singles shows its count before its dates (operator decision of 2026-12-25).
    var tileShowsTypeWordFirst = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.listDurationText) private var listDurationText
    @Environment(\.listNumberText) private var listNumberText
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
                if trackTile {
                    creditText(subtitle).font(.caption).lineLimit(1)
                    trackTileTypeLine
                } else {
                    if isPrivate { Text(privateFeedRowMark(language: appLanguage)).font(.caption).foregroundStyle(.secondary) }
                    if tileShowsTypeWordFirst {
                        tileTypeLine
                        tileSubtitleLine
                    } else {
                        tileSubtitleLine
                        tileTypeLine
                    }
                    if let date { Text(date, format: .dateTime.year().month().day().locale(appLocale)).font(.caption).foregroundStyle(.secondary) }
                    durationText
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        } else {
            HStack {
                if let number = shownNumber { numberColumn(number) }
                artwork(size: layout == .manyReleases ? 48 : 44)
                    .overlay { if isPlaying && layout == .manyReleases { ArtworkBars() } }
                VStack(alignment: .leading, spacing: 4) {
                    titleText.lineLimit(wrapsText ? nil : TrackRowLines.titleLines(layout))
                    if isPrivate { Text(privateFeedRowMark(language: appLanguage)).font(.caption).foregroundStyle(.secondary) }
                    if let lines {
                        trackLine(lines).font(.caption).lineLimit(wrapsText ? nil : TrackRowLines.secondLineLimit(layout))
                    } else if showsTypeDotInRows || !subtitle.isEmpty || episodeDate != nil || (showsTypeWordInRows && !typeWord.isEmpty) {
                        HStack(alignment: wrapsText ? .firstTextBaseline : .center, spacing: 6) {
                            if let subtitleSymbol { Image(systemName: subtitleSymbol).foregroundStyle(.secondary).accessibilityHidden(true) }
                            if showsTypeDotInRows && marker != .none {
                                typeDot.alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + dotRise }
                            }
                            subtitleLine.font(.caption).lineLimit(wrapsText ? nil : 1)
                        }
                    }
                    if wrapsText && layout == nil { durationText.lineLimit(1) }
                    // The state icon gives the count to VoiceOver.
                    if wrapsText, let count = state?.countText {
                        Text(count).font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
                    }
                }
                Spacer(minLength: 0)
                stateIcons
                if !wrapsText && layout == nil { durationColumn }
            }
            .frame(minHeight: TrackRowLines.minHeight(layout))
            .contentShape(Rectangle())
        }
    }

    private var tileSubtitleLine: some View {
        HStack {
            if let subtitleSymbol { Image(systemName: subtitleSymbol).accessibilityHidden(true) }
            Text(subtitle)
        }
        .font(.caption).foregroundStyle(.secondary).lineLimit(wrapsText ? nil : 2)
    }

    private var tileTypeLine: some View {
        HStack {
            if ItemRow.tileShowsTypeDot(typeWord: typeWord, listGivesType: showsTypeDotInRows) { typeDot }
            if !typeWord.isEmpty {
                Text(typeWord).foregroundStyle(marker == .hollowWithClaim ? AnyShapeStyle(Color(token: ColorTokens.textMuted)) : AnyShapeStyle(.primary))
            }
            stateIcons
        }
        .font(.caption)
    }

    private var trackTileTypeLine: some View {
        let seconds = duration.map(Double.init)
        let text = seconds.map { "\(typeWord) · \(playTimeText(seconds: $0))" } ?? typeWord
        let spoken = [isPrivate ? privateFeedRowMark(language: appLanguage) : nil, typeWord,
                      seconds.map { playTimeSpoken(seconds: $0, language: appLanguage) }].compactMap { $0 }.joined(separator: ", ")
        return HStack(spacing: 6) {
            typeDot
            if isPrivate {
                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            Text(text).monospacedDigit().accessibilityLabel(spoken)
        }
        .font(.caption)
        .lineLimit(1)
    }

    private var lines: TrackRowLines? {
        layout.map { TrackRowLines(layout: $0, number: number, artist: subtitle, date: episodeDate, durationSeconds: duration) }
    }

    private var shownNumber: Int? {
        if let lines { lines.number } else { number }
    }

    /// musicindex ADR 0141 R-TRACKROW-1: the hidden text gives the column of the list its width in the same text
    /// style. The number or the bars icon is at the center of the column.
    private func numberColumn(_ number: Int) -> some View {
        ZStack {
            Text(listNumberText ?? NumberColumn.widestText([number]) ?? "").monospacedDigit().hidden()
            if isPlaying && layout == .oneRelease {
                NowPlayingBars().foregroundStyle(Color(token: ColorTokens.accent))
            } else {
                Text(number, format: .number.grouping(.never).locale(appLocale)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
    }

    /// musicindex ADR 0141: "artist · duration" as one text, or the duration of a track of one release. An
    /// episode has its publish date before the duration. A long line wraps, so the duration stays in view. A fallback
    /// artist has the muted color (musicindex ADR 0122 R-CLIENT-3 item 3).
    private func trackLine(_ lines: TrackRowLines) -> some View {
        let duration = pending ? nil : lines.duration
        let parts = [lines.artist.map(creditText), lines.date.map { Text($0).foregroundStyle(.secondary) },
                     duration.map { Text($0).monospacedDigit().foregroundStyle(.secondary) }].compactMap { $0 }
        let text = joined(parts)
        let spoken = [lines.artist, lines.date, pending ? nil : self.duration.map { playTimeSpoken(seconds: Double($0), language: appLanguage) }]
            .compactMap { $0 }.joined(separator: ", ")
        return HStack(spacing: 6) {
            if let text { text.accessibilityLabel(spoken) }
            if pending { ProgressView().controlSize(.mini).accessibilityLabel("Loading") }
        }
    }

    private func joined(_ parts: [Text]) -> Text? {
        parts.dropFirst().reduce(parts.first) { line, part in
            line.map { $0 + Text(TrackRowLines.separator).foregroundStyle(.secondary) + part }
        }
    }

    private var titleText: some View {
        ExplicitTitle(title: titleLabel, isExplicit: isExplicit)
    }

    private var titleLabel: Text {
        if titleIsMuted {
            Text(title).foregroundStyle(Color(token: ColorTokens.textMuted))
        } else if isPlaying && layout == .oneRelease {
            Text(title).foregroundStyle(Color(token: ColorTokens.accent))
        } else {
            Text(title)
        }
    }

    /// musicindex ADR 0122 R-CLIENT-3 item 3: only the fallback text has the muted color.
    private func creditText(_ text: String) -> Text {
        let muted = Color(token: ColorTokens.textMuted)
        if subtitleIsMuted { return Text(text).foregroundStyle(muted) }
        guard let mutedPart, text.hasPrefix(mutedPart) else { return Text(text).foregroundStyle(.secondary) }
        return Text(mutedPart).foregroundStyle(muted)
            + Text(text.dropFirst(mutedPart.count)).foregroundStyle(.secondary)
    }

    private var subtitleLine: Text {
        let parts = EpisodeRowText.items(typeWord: showsTypeWordInRows ? typeWord : nil, date: episodeDate, credit: subtitle)
            .map { item in
                switch item {
                case .typeWord(let text): Text(text).foregroundStyle(typeWordStyle)
                case .date(let text): Text(text).foregroundStyle(.secondary)
                case .credit(let text): creditText(text)
                }
            }
        return joined(parts) ?? Text(verbatim: "")
    }

    @ViewBuilder
    private var stateIcons: some View {
        if let state { LibraryStateIcon(state: state, tap: stateTap, hasColumn: view == .rows) }
    }

    @ViewBuilder
    private var durationText: some View {
        if pending {
            ProgressView().accessibilityLabel("Loading")
        } else if let duration {
            Text(playTimeText(seconds: Double(duration)))
                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                .accessibilityLabel(playTimeSpoken(seconds: Double(duration), language: appLanguage))
        }
    }

    /// A row with no duration keeps the column of its list.
    @ViewBuilder
    private var durationColumn: some View {
        if let widest = listDurationText ?? (pending || duration != nil ? DurationColumn.widestText([duration ?? 0]) : nil) {
            ZStack(alignment: .trailing) {
                Text(widest).font(.caption).monospacedDigit().hidden()
                durationText
            }
        }
    }

    /// ADR 0143 R-LINKSTATE-3: the word of a claim has the muted text color. Each other type word keeps its color.
    private var typeWordStyle: AnyShapeStyle {
        marker == .hollowWithClaim ? AnyShapeStyle(Color(token: ColorTokens.textMuted)) : AnyShapeStyle(.secondary)
    }

    private var typeDot: some View {
        LinkStateDot(marker: marker, color: color)
    }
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

/// musicindex ADR 0126: the shared track label reads one state.
@MainActor
struct TrackRowLabel: View {
    @EnvironmentObject private var library: LibraryModel
    let trackGuid: String?
    let title: String
    let isExplicit: Bool
    let subtitle: String
    let cover: Cover?
    let duration: Int?
    var number: Int?
    var layout: TrackRowLayout?
    var episodeDate: String?
    var pending = false
    var color = ColorTokens.track
    var typeWord = appText("Track")
    var showsTypeDotInRows = false
    var marker: LinkMarker = .filled
    var showsTypeWordInRows = false
    var titleIsMuted = false
    var subtitleIsMuted = false
    var isPrivate = false
    var addTarget: LibraryAddTarget?
    var anchorID: String?
    var more: (() -> Void)?
    var selecting = false
    /// musicindex ADR 0171 R-QUEUELOOK-1: a row of the queue screen has no state icon, and the artist is its second line.
    var showsState = true
    @Environment(\.nowPlayingTrackGuid) private var nowPlayingTrackGuid

    private var privateTrack: LibraryTrack? {
        library.contents.allTracks.first { $0.trackGuid == trackGuid && $0.isPrivate }
    }

    var body: some View {
        if showsState {
            TrackStateControl(trackGuid: trackGuid, title: title, addTarget: addTarget,
                              anchorID: anchorID, more: more, selecting: selecting) { state, tap in
                label(subtitle: privateTrack.map { (try? privateTrackRow(track: $0, language: appLanguage).secondLine) ?? "" } ?? subtitle,
                      mutedPart: privateTrack?.fallbackCredit, state: state, tap: tap)
            }
        } else {
            label(subtitle: subtitle)
        }
    }

    private func label(subtitle: String, mutedPart: String? = nil, state: LibraryItemState? = nil,
                       tap: ((DownloadTap) -> Void)? = nil) -> some View {
        LibraryItemLabel(
            title: title, isExplicit: isExplicit, subtitle: subtitle,
            cover: cover, typeWord: typeWord, color: color, date: nil,
            view: .rows, showsTypeDotInRows: showsTypeDotInRows, marker: marker, duration: duration, pending: pending,
            state: state, stateTap: tap, number: number, layout: layout, episodeDate: episodeDate,
            isPlaying: layout != nil && trackGuid != nil && trackGuid == nowPlayingTrackGuid,
            showsTypeWordInRows: showsTypeWordInRows, titleIsMuted: titleIsMuted, subtitleIsMuted: subtitleIsMuted,
            mutedPart: mutedPart, isPrivate: isPrivate || privateTrack != nil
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
    @ViewBuilder let content: (LibraryItemState?, ((DownloadTap) -> Void)?) -> Content

    @ViewBuilder var body: some View {
        let state = trackGuid.map { downloads.state(trackGuid: $0, library: library) }
        if more != nil {
            content(state, handler(state))
        } else {
            content(state, handler(state))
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
    let subtitle: String
    let cover: Cover?
    var color = ColorTokens.feed
    var typeWord = ""
    var showsTypeDotInRows = false
    var marker: LinkMarker = .filled
    var showsTypeWordInRows = false
    var subtitleIsMuted = false
    var addTarget: LibraryAddTarget?
    var anchorID: String?
    var more: (() -> Void)?
    var view: ListView = .rows

    private var feedGuid: String? { route.libraryFeedGuid }

    private var release: LibraryRelease? { feedGuid.flatMap { guid in library.contents.releases.first { $0.feedGuid == guid } } }

    var body: some View {
        let state = feedGuid.map { _ in release.map { downloads.state(release: $0, library: library) } ?? .notInLibrary }
        LibraryItemLabel(
            title: title, isExplicit: isExplicit, subtitle: subtitle, cover: cover, typeWord: typeWord, color: color, date: nil,
            view: view, showsTypeDotInRows: showsTypeDotInRows, marker: marker,
            state: state, stateTap: handler(state),
            showsTypeWordInRows: showsTypeWordInRows, subtitleIsMuted: subtitleIsMuted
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
    @Entry var listDurationText: String? = nil
    @Entry var listNumberText: String? = nil
    /// musicindex ADR 0141: the track GUID of the track that plays now, or nil when no track plays.
    @Entry var nowPlayingTrackGuid: String? = nil
    @Entry var listHasMore = false
}

extension View {
    /// Gives the rows of a list one duration column (ADR 0044 item 51). Use it on each list that shows a duration.
    func durationColumn(for seconds: some Sequence<Int?>) -> some View {
        environment(\.listDurationText, DurationColumn.widestText(seconds))
    }

    /// Gives the track numbers of a list one column (musicindex ADR 0141 R-TRACKROW-1). Use it on each list that shows
    /// a number.
    func numberColumn(for numbers: some Sequence<Int>) -> some View {
        environment(\.listNumberText, NumberColumn.widestText(numbers))
    }

    /// Use it on a list that has rows with **More** and link rows. The arrow of a `RowLink` then gets the width of
    /// **More** (ADR 0044 item 15).
    func moreColumn(_ hasMore: Bool) -> some View { environment(\.listHasMore, hasMore) }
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
    let state: LibraryItemState
    var tap: ((DownloadTap) -> Void)?
    /// False in a tile. A tile has no column, so an icon with no tap keeps its own size there.
    let hasColumn: Bool

    var body: some View {
        Group {
            if let tap {
                Button { tap(libraryItemTap(state: state)) } label: { content.contentShape(Rectangle()) }
                    .buttonStyle(.borderless)
                    .accessibilityHint(libraryItemTap(state: state).hint)
            } else { content }
        }
        .foregroundStyle(state.color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(libraryItemWord(state: state, language: appLanguage))
    }

    /// The symbol is narrower than its frame, so the negative space puts the count near the ring.
    private var content: some View {
        let hasFrame = hasColumn || tap != nil
        return HStack(spacing: hasFrame ? -10 : 4) {
            // A row shows the count below its text at an accessibility text size.
            if let count = state.countText, !(hasColumn && dynamicTypeSize.isAccessibilitySize) {
                Text(count).font(.caption).monospacedDigit().lineLimit(1).fixedSize()
            }
            LibraryStatePicture(state: state)
                .frame(width: hasFrame ? max(44, symbolWidth) : nil)
                .frame(minHeight: hasFrame ? 44 : nil)
        }
    }
}

struct LibraryStatePicture: View {
    @ScaledMetric private var iconSize = 16.0
    let state: LibraryItemState

    var body: some View {
        Group {
            if let symbol = state.symbol { Image(systemName: symbol).font(.system(size: iconSize)) }
            else {
                ZStack {
                    Circle().stroke(lineWidth: 2).opacity(isDownloading ? 0.25 : 1)
                    if case .downloading(let fraction) = state {
                        Circle().trim(from: 0, to: min(1, max(0, fraction)))
                            .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Rectangle().frame(width: iconSize * 0.3, height: iconSize * 0.3)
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

extension LibraryItemState {
    var countText: String? {
        guard case .partly(let count, let total) = self else { return nil }
        let format = IntegerFormatStyle<UInt32>.number.locale(appLocale)
        return appText("%1$@ of %2$@", format.format(count), format.format(total))
    }

    var color: Color {
        switch libraryItemColorRole(state: self) {
        case .secondary: .secondary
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
    @ViewBuilder let label: () -> Label
    @Environment(\.openBrowserRoute) private var openRoute

    var body: some View {
        HStack(spacing: 0) {
            if view == .tiles {
                Button { openRoute(route) } label: { label() }
                    .buttonStyle(.plain)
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
                title: row.title, isExplicit: row.isExplicit, subtitle: row.detail(), cover: Cover(row.artworkUrl, source: .index),
                typeWord: row.curator?.label ?? (row.follow.kind == .curator ? appText("Curator") : row.follow.kind == .playlist ? appText("Playlist") : appText("Artist")),
                color: row.entityColor,
                date: nil, view: view, showsTypeDotInRows: row.curator != nil,
                marker: row.curator != nil && row.curator?.role == nil ? .hollow : .filled
            )
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityLabel([row.title, row.isExplicit ? appText("Explicit") : nil, row.detail()]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
    }
}
#endif
