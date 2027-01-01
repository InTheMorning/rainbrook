#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
private struct TrackRowActionsModifier: ViewModifier {
    @EnvironmentObject private var undoCenter: UndoCenter
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.openBrowserRoute) private var openBrowserRoute
    @State private var information: InformationPresentation?
    @State private var informationRoute: BrowserRoute?
    @State private var pendingAction: TrackRowAction?
    var report = ContentReport()
    let actions: TrackRowActions
    let title: String
    @Binding var isPresented: Bool
    let reportSubject: ReportSubject?
    let informationSubject: TrackInformationSubject?
    let isPrivate: Bool
    let isTile: Bool
    let isEnabled: (TrackRowAction) -> Bool
    let perform: (TrackRowAction) -> Void

    private struct InformationPresentation: Identifiable {
        let subject: TrackInformationSubject
        let title: String

        var id: TrackInformationSubject { subject }
    }

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading, allowsFullSwipe: actions.leadingFull != nil) {
                buttons(isTile ? [] : actions.leading, slide: true, select: performAction)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: actions.trailingFull != nil) {
                buttons(isTile ? [] : actions.trailing, slide: true, select: performAction)
            }
            .sheet(isPresented: $isPresented, onDismiss: performPendingAction) {
                List {
                    Section {
                        buttons(actions.menu) { action in
                            pendingAction = action
                            isPresented = false
                        }
                    } header: {
                        Text(title).foregroundStyle(.textMuted).textCase(nil)
                    }
                    Section {
                        Button("Cancel", role: .cancel) {
                            undoCenter.action()
                            isPresented = false
                        }
                    }
                }
                .foregroundStyle(.primary)
                .presentationDetents([.medium, .large])
            }
            // musicindex ADR 0154 R-SLIDEICON-2 item 2: a glyph has the text color of the menu.
            .contextMenu { buttons(isTile ? [] : actions.menu, select: performAction).tint(.primary) }
            .contentReportSheet(report)
            .sheet(item: $information, onDismiss: openInformationRoute) { selection in
                TrackInformationSheet(subject: selection.subject, title: selection.title, client: follows.client,
                                      open: { informationRoute = $0 })
            }
            .accessibilityActions {
                if isTile { buttons(actions.menu, select: performAction) }
            }
    }

    private func openInformationRoute() {
        guard let informationRoute else { return }
        self.informationRoute = nil
        openBrowserRoute(informationRoute)
    }

    private func performPendingAction() {
        guard let action = pendingAction else { return }
        pendingAction = nil
        performAction(action)
    }

    private func performAction(_ action: TrackRowAction) {
        switch action {
        case .information:
            if let informationSubject {
                information = InformationPresentation(subject: informationSubject, title: title)
            }
            return
        case .report:
            if let reportSubject { report.open(reportSubject) }
            return
        case .markHeard, .playNext, .addToQueue, .removeFromLibrary, .removeDownload, .removeFromPlaylist, .removeFromUpNext:
            break
        case .addToPlaylist, .copyRssUrl, .addToLibrary, .download:
            undoCenter.action()
        }
        perform(action)
    }

    @ViewBuilder
    private func buttons(_ items: [TrackRowItem], slide: Bool = false,
                         select: @escaping (TrackRowAction) -> Void) -> some View {
        ForEach(items.filter { item in
            switch item.action {
            case .information: !slide && informationSubject != nil
            case .report: !slide && reportSubject != nil
            default: true
            }
        }, id: \.action) { item in
            let style = SlideGlyph.forAction(item.action, isPrivate: isPrivate)
            let button = Button(role: slide && item.destructive ? .destructive : nil) {
                select(item.action)
            } label: {
                ActionLabel(item.label, glyph: style.glyph)
            }
            .disabled(!isEnabled(item.action))

            if slide {
                Group {
                    if style.glyph == .text { button.labelStyle(.titleOnly) } else { button.labelStyle(.iconOnly) }
                }
                .tint(style.tint.map { Color(token: $0) })
            } else {
                button
            }
        }
    }
}

struct SearchTrackActions<Label: View>: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @State private var showingMore = false

    let subject: TrackInformationSubject
    let title: String
    let anchorID: String
    @ViewBuilder let label: (@escaping () -> Void) -> Label

    /// A search row has no audio. A track of the Library has it, so only that row can play.
    private var libraryTrack: LibraryTrack? {
        library.contents.allTracks.first { $0.feedGuid == subject.feedGuid && $0.trackGuid == subject.trackGuid }
    }

    var body: some View {
        let state = downloads.state(trackGuid: subject.trackGuid, library: library)
        let block = libraryTrack.flatMap { playBlock(isExplicit: $0.isExplicit) }
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            playBlock: block, place: .list, state: state, selecting: false, playable: libraryTrack != nil, privateFeed: false, hasGuids: true
        ), language: appLanguage)
        HStack {
            label { showingMore = true }
                .grayRow(block != nil)
                .navigationLinkIndicatorVisibility(.hidden)
            MoreButton { showingMore = true }
        }
        .trackRowActions(actions, title: title, isPresented: $showingMore,
                         reportSubject: subject.reportSubject(title: title), informationSubject: subject, isPrivate: false, perform: perform)
    }

    private func perform(_ action: TrackRowAction) {
        if let track = libraryTrack, let mapped = MoreAction(action) {
            libraryActions?.perform(mapped, item: LibraryMoreItem(track: track, anchorID: anchorID),
                                    library: library, downloads: downloads, undoCenter: undoCenter)
        } else if action == .addToLibrary || action == .download {
            libraryActions?.add(.track(feedGuid: subject.feedGuid, trackGuid: subject.trackGuid, group: subject.group),
                                anchorID: anchorID, client: follows.client, library: library,
                                downloads: downloads, undoCenter: undoCenter, download: action == .download)
        }
    }
}

extension View {
    @MainActor func trackRowActions(_ actions: TrackRowActions, title: String, isPresented: Binding<Bool>,
                         reportSubject: ReportSubject?, informationSubject: TrackInformationSubject?,
                         isPrivate: Bool, isTile: Bool = false,
                         isEnabled: @escaping (TrackRowAction) -> Bool = { _ in true },
                         perform: @escaping (TrackRowAction) -> Void) -> some View {
        modifier(TrackRowActionsModifier(actions: actions, title: title, isPresented: isPresented,
                                         reportSubject: reportSubject, informationSubject: informationSubject,
                                         isPrivate: isPrivate, isTile: isTile,
                                         isEnabled: isEnabled, perform: perform))
    }
}
#endif
