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
                    LibraryItemLabel(title: row.title, isExplicit: row.isExplicit, subtitle: row.subtitle,
                                     cover: Cover(row.imageUrl, source: .index),
                                     typeWord: "", color: color, date: nil, view: .rows)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.isExplicit ? "\(row.accessibilityLabel), \(appText("Explicit"))" : row.accessibilityLabel)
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
    func newTrackAccessibilityLabel(isNew: Bool, isExplicit: Bool, title: String, subtitle: String, duration: Int64?) -> some View {
        if !isNew {
            self
        } else if #available(iOS 18, *) {
            accessibilityLabel { label in
                label
                Text(appText("New", context: "item"))
            }
        } else {
            let time = duration.map { playTimeSpoken(seconds: Double($0), language: appLanguage) } ?? ""
            accessibilityLabel([title, isExplicit ? appText("Explicit") : nil, subtitle, time, appText("New", context: "item")]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
        }
    }
}
#endif
