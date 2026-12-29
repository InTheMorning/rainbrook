#if os(iOS)
import SwiftUI
import RainbrookCore

struct SelectionBar: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let count: Int
    let unit: CountUnit
    var isLibrary = false
    let removal: RemovalAction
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
                SelectionIcon(title: appText("Add to Library"), glyph: .symbol("plus"), enabled: canAdd, action: add)
            }
            SelectionIcon(title: appText("Download"), glyph: .symbol("arrow.down.to.line"), enabled: canDownload, action: download)
            SelectionIcon(title: appText("Remove Download"), glyph: RemovalAction.download.glyph,
                          enabled: canRemoveDownload, action: removeDownload)
            SelectionIcon(title: removal == .fromPlaylist ? appText("Remove from Playlist") : appText("Remove from Library"),
                          glyph: removal.glyph, enabled: canRemove, action: remove)
                .tint(Color(token: ColorTokens.danger))
        }
    }
}

private struct SelectionIcon: View {
    let title: String
    let glyph: ActionGlyph
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if glyph == .text {
                Text(title).font(.subheadline).lineLimit(2).multilineTextAlignment(.trailing)
                    .frame(minHeight: 44).padding(.leading, 8)
            } else {
                ActionGlyphImage(glyph: glyph).frame(width: 44, height: 44)
            }
        }
            .buttonStyle(.borderless)
            .accessibilityLabel(title)
            .disabled(!enabled)
    }
}

struct SelectionCircle: View {
    let selected: Bool

    var body: some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.body)
            .frame(width: 44, height: 44)
            // A larger icon goes out of its target.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityHidden(true)
    }
}
#endif
