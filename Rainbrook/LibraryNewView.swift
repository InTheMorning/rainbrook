#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

struct LibraryNewView: View {
    @EnvironmentObject private var library: LibraryModel
    let view: NewView

    var body: some View {
        List {
            if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            if view.count == 0 {
                Text("No new music yet. Follow an artist, a release or a playlist, and new items show here.")
                    .foregroundStyle(.textMuted)
            }
            ForEach(view.sections, id: \.heading) { section in
                Section(mutedTitle: section.headingText) {
                    ForEach(section.rows, id: \.id) { row in
                        LibraryNewRow(row: row)
                            .earlyCoverRow(row.id, section: String(describing: section.heading))
                    }
                }
            }
        }
        .earlyCoverList(view.sections.flatMap { section in
            EarlyCoverRow.rows(section.rows, id: \.id, section: String(describing: section.heading)) {
                Cover($0.imageUrl, source: .index)
            }
        })
    }
}

private struct LibraryNewRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @State private var showingMore = false
    let row: NewRow

    private var track: LibraryTrack? {
        guard row.kind == .track, case .open(_, _, let guid?, _) = row.pageOpen else { return nil }
        return library.contents.allTracks.first { $0.trackGuid == guid }
    }

    /// The label of the crate replaces the words of the row, also the word of the state icon. The value gives that word.
    private var stateWord: String {
        let state: LibraryItemState
        var reason: String?
        switch row.libraryAdd {
        case .track(_, let trackGuid, _)?:
            state = downloads.state(trackGuid: trackGuid, library: library)
            reason = downloads.waitReason(trackGuid: trackGuid)
        case .releaseFeed(let feedGuid, _)?:
            state = library.contents.releases.first { $0.feedGuid == feedGuid }
                .map { downloads.state(release: $0, library: library) } ?? .notInLibrary
        default: return ""
        }
        return state.rowIconState(isLibraryList: true)
            .map { libraryItemWordWithReason(state: $0, reason: reason, language: appLanguage) } ?? ""
    }

    private var color: ColorTokens.Pair {
        switch row.kind {
        case .release: ColorTokens.feed
        case .track: ColorTokens.track
        case .playlist, .curator: ColorTokens.playlist
        }
    }

    var body: some View {
        let track = track
        let subject = track == nil ? row.informationSubject : track?.informationSubject
        let actions = actions(for: track, subject: subject)
        let reportSubject = track == nil ? row.reportSubject : track?.reportSubject
        HStack {
            if let route = BrowserRoute(pageOpen: row.pageOpen, title: row.title) {
                LibraryRouteLink(route: route, view: .rows) {
                    label(route: route)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.isExplicit ? "\(row.accessibilityLabel), \(appText("Explicit"))" : row.accessibilityLabel)
                .accessibilityValue(stateWord)
                .accessibilityIdentifier("new-row-\(row.id)")
            }
            if !actions.menu.isEmpty { MoreButton { showingMore = true } }
            LibraryNewDot()
        }
        .grayRow(row.kind == .track && playBlock(isExplicit: row.isExplicit) != nil)
        .libraryRowFailure(anchorID: row.id)
        .trackRowActions(actions, title: row.title, isPresented: $showingMore, reportSubject: reportSubject,
                         informationSubject: subject, isPrivate: track?.isPrivate == true) { action in
            if action == .markHeard {
                guard library.contents.lists.new.sections.contains(where: { $0.rows.contains { $0.id == row.id } }),
                      library.send(.markHeard(rowId: row.id)) else { return }
                undoCenter.removed(Removal(item: .heard, title: row.title, count: row.newCount),
                                   undo: .heard(rowId: row.id))
            } else if let track {
                performLibraryTrackRowAction(action, track: track, anchorID: row.id, actions: libraryActions,
                                             client: follows.client, library: library, downloads: downloads,
                                             undoCenter: undoCenter) { action in
                    libraryActions?.perform(action, item: LibraryMoreItem(track: track, anchorID: row.id),
                                            library: library, downloads: downloads, undoCenter: undoCenter)
                }
            }
        }
    }

    /// musicindex ADR 0179 R-LIBRARY-1: a release row and a track row show the state icon.
    @ViewBuilder
    private func label(route: BrowserRoute) -> some View {
        let lines = RowLineText.plain(row.subtitle)
        let cover = Cover(row.imageUrl, source: .index)
        switch row.libraryAdd {
        case .track(let feedGuid, let trackGuid, _)?:
            TrackRowLabel(feedGuid: feedGuid, trackGuid: trackGuid, title: row.title, isExplicit: row.isExplicit,
                          lines: lines, cover: cover, color: color, addTarget: row.libraryAdd, anchorID: row.id,
                          more: { showingMore = true })
        case .releaseFeed?:
            ReleaseRowLabel(route: route, title: row.title, isExplicit: row.isExplicit, lines: lines, cover: cover,
                            color: color, addTarget: row.libraryAdd, anchorID: row.id)
        default:
            LibraryItemLabel(title: row.title, isExplicit: row.isExplicit, lines: lines, cover: cover, color: color,
                             view: .rows)
        }
    }

    private func actions(for track: LibraryTrack?, subject: TrackInformationSubject?) -> TrackRowActions {
        guard row.kind == .track else { return .newRow(menu: row.menu) }
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            playBlock: playBlock(isExplicit: row.isExplicit), place: .new, state: track.map { downloads.state(trackGuid: $0.trackGuid, library: library) } ?? .notInLibrary,
            selecting: false, playable: track != nil, privateFeed: track?.isPrivate == true, hasGuids: subject != nil
        ), language: appLanguage)
        if track != nil { return actions }
        return .newRow(menu: actions.menu.filter { [.markHeard, .information, .report].contains($0.action) })
    }
}

struct LibraryNewDot: View {
    var body: some View {
        Circle()
            .fill(Color(token: SlideGlyph.blue))
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
    }
}

extension View {
    @ViewBuilder
    func newTrackAccessibilityLabel(isNew: Bool, isExplicit: Bool, title: String, lines: [RowLine]) -> some View {
        if !isNew {
            self
        } else if #available(iOS 18, *) {
            accessibilityLabel { label in
                label
                Text(appText("New", context: "item"))
            }
        } else {
            let parts = [title, isExplicit ? appText("Explicit") : ""]
                + lines.map { RowLineText($0).spoken } + [appText("New", context: "item")]
            accessibilityLabel(parts.filter { !$0.isEmpty }.joined(separator: RowLineText.spokenSeparator))
        }
    }
}
#endif
