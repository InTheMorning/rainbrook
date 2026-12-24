#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
private struct TrackRowActionsModifier: ViewModifier {
    @EnvironmentObject private var undoCenter: UndoCenter
    @State private var pendingAction: TrackRowAction?
    var report = ContentReport()
    let actions: TrackRowActions
    let title: String
    @Binding var isPresented: Bool
    let reportSubject: ReportSubject?
    let accessibleMenu: Bool
    let isEnabled: (TrackRowAction) -> Bool
    let perform: (TrackRowAction) -> Void

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading, allowsFullSwipe: actions.leadingFull != nil) {
                buttons(actions.leading, slide: true, select: performAction)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: actions.trailingFull != nil) {
                buttons(actions.trailing, slide: true, select: performAction)
            }
            .sheet(isPresented: $isPresented, onDismiss: performPendingAction) {
                List {
                    Section {
                        buttons(actions.menu) { action in
                            pendingAction = action
                            isPresented = false
                        }
                    } header: {
                        Text(title).textCase(nil)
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
            .contextMenu { buttons(actions.menu, select: performAction) }
            .contentReportSheet(report)
            .accessibilityActions {
                if accessibleMenu { buttons(actions.menu, select: performAction) }
            }
    }

    private func performPendingAction() {
        guard let action = pendingAction else { return }
        pendingAction = nil
        performAction(action)
    }

    private func performAction(_ action: TrackRowAction) {
        switch action {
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
        ForEach(items.filter { $0.action != .report || (!slide && reportSubject != nil) }, id: \.action) { item in
            let glyph = SlideGlyph.forAction(item.action)
            let button = Button(role: slide && item.destructive ? .destructive : nil) {
                select(item.action)
            } label: {
                Label(item.label, systemImage: glyph.symbol)
            }
            .disabled(!isEnabled(item.action))

            if slide {
                button
                    .labelStyle(.iconOnly)
                    .tint(glyph.tint.map { Color(token: $0) })
            } else {
                button
            }
        }
    }
}

extension View {
    @MainActor func trackRowActions(_ actions: TrackRowActions, title: String, isPresented: Binding<Bool>,
                         reportSubject: ReportSubject?, accessibleMenu: Bool = false,
                         isEnabled: @escaping (TrackRowAction) -> Bool = { _ in true },
                         perform: @escaping (TrackRowAction) -> Void) -> some View {
        modifier(TrackRowActionsModifier(actions: actions, title: title, isPresented: isPresented,
                                         reportSubject: reportSubject, accessibleMenu: accessibleMenu,
                                         isEnabled: isEnabled, perform: perform))
    }
}
#endif
