#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

// A blocked track is an explicit track while **Show explicit content** is off. The crate gives the rule and the text
// (musicindex ADR 0164 R-EXPLICIT-3 items 7 to 9 and R-EXPLICIT-4 item 1).

extension UndoCenter {
    /// Shows the reason why a track does not play.
    func notice(_ reason: PlayBlock) { notice(playBlockText(reason: reason, language: appLanguage)) }
}

@MainActor
func playBlock(isExplicit: Bool) -> PlayBlock? { SavedCatalogFilter.shared.playBlock(isExplicit: isExplicit) }

/// ADR 0044 item 17: a gray track cannot be selected.
@MainActor
func selectableIDs(_ tracks: [LibraryTrack]) -> Set<String> {
    Set(tracks.filter { playBlock(isExplicit: $0.isExplicit) == nil }.map(\.id))
}

/// Plays the tapped row of a list. A blocked row plays nothing and shows its reason.
@MainActor
func playTrackRow(_ items: [QueueItem], at index: Int, title: String?, page: QueuePage?, player: RadioPlayer,
                  undoCenter: UndoCenter) {
    guard items.indices.contains(index) else { return }
    if let reason = playBlock(isExplicit: items[index].isExplicit) {
        undoCenter.notice(reason)
    } else {
        player.playContext(items, at: index, title: title, page: page)
    }
}

extension View {
    /// ADR 0044 item 17: a row that leaves the list or becomes gray leaves the selection.
    func keepsSelection(_ selection: Binding<ListSelection>, in selectable: Set<String>) -> some View {
        onChange(of: selectable) { _, ids in selection.wrappedValue.keep(ids) }
    }

    /// The gray text of a row that cannot play.
    func grayRow(_ isGray: Bool) -> some View { foregroundStyle(isGray ? Color.textMuted : Color.primary) }

    /// Tells VoiceOver that the play button of a gray row does not play.
    func blockedValue(_ reason: PlayBlock?) -> some View {
        accessibilityValue(reason == nil ? Text(verbatim: "") : Text("Not available"))
    }
}
#endif
