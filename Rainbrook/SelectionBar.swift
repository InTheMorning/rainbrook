#if os(iOS)
import SwiftUI
import RainbrookCore

struct SelectionBar: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let count: Int
    let unit: ActionUnit
    var isLibrary = false
    var removesFromPlaylist = false
    let canAdd: Bool
    let canRemove: Bool
    var canDownload = false
    var canRemoveDownload = false
    var download: () -> Void = {}
    var removeDownload: () -> Void = {}
    let done: () -> Void
    let add: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Done") { undoCenter.action(); done() }.frame(minHeight: 44)
                Spacer(minLength: 0)
                Text(ActionMessageText.count(count, unit: unit)).font(.subheadline).lineLimit(1)
            }
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                actions
            }
        }
        .padding(.horizontal)
        .background(.bar)
    }

    private var actions: some View {
        HStack(spacing: 0) {
            if !isLibrary {
                SelectionIcon(title: "Add to Library", symbol: "plus.circle", enabled: canAdd, action: { undoCenter.action(); add() })
            }
            SelectionIcon(title: "Download", symbol: "arrow.down.circle", enabled: canDownload, action: { undoCenter.action(); download() })
            SelectionIcon(title: "Remove Download", symbol: "arrow.down.circle.badge.xmark", enabled: canRemoveDownload, action: removeDownload)
            SelectionIcon(title: removesFromPlaylist ? "Remove from Playlist" : "Remove from Library",
                          symbol: removesFromPlaylist ? "minus.circle" : "trash", enabled: canRemove, action: remove)
                .tint(Color(token: ColorTokens.danger))
        }
    }
}

private struct SelectionIcon: View {
    let title: String
    let symbol: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 44, height: 44) }
            .buttonStyle(.borderless)
            .accessibilityLabel(title)
            .disabled(!enabled)
    }
}

struct SelectionCircle: View {
    let selected: Bool

    var body: some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
    }
}
#endif
