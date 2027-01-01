import Foundation
import MusicIndexFFI

public enum LibraryPresentation {
    public static func newSegmentTitle(count: UInt32) -> String {
        count == 0 ? appText("New") : appText("New %@", count.formatted(.number.locale(appLocale)))
    }

    /// ADR 0046 item 13: filters releases without changing their sequence.
    public static func releases(
        _ releases: [LibraryRelease], show: ListShow, state: (LibraryRelease) -> LibraryItemState
    ) -> [LibraryRelease] {
        releases.filter { release in
            switch show {
            case .allReleases: return true
            case .privateFeedsOnly: return release.isPrivate
            case .downloadedOnly:
                switch state(release) {
                case .downloaded, .partly: return true
                default: return false
                }
            }
        }
    }

    /// ADR 0045 item 14: an added release must show with its message and Undo. When the filter hides the release,
    /// the filter changes to all releases.
    public static func show(_ show: ListShow, keeping anchorID: String?, shownIDs: [String]) -> ListShow {
        guard let anchorID, !shownIDs.contains(anchorID) else { return show }
        return .allReleases
    }

    /// The row fits when the widest label fits at full size in each segment.
    public static func segmentsFit(labelWidths: [Double], rowWidth: Double) -> Bool {
        guard let widest = labelWidths.max() else { return true }
        let segmentWidth = widest + 2 * ColorTokens.segmentedMinimumLabelSpace
        return segmentWidth * Double(labelWidths.count) <= rowWidth
    }
}
