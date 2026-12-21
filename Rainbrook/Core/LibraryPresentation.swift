import Foundation
import MusicIndexFFI

public enum LibraryPresentation {
    public static func newSegmentTitle(count: UInt32) -> String {
        count == 0 ? "New" : "New \(count)"
    }

    /// ADR 0046 item 13: filters releases without changing their sequence.
    public static func releases(
        _ releases: [LibraryRelease], show: ReleaseShow, state: (LibraryRelease) -> LibraryItemState
    ) -> [LibraryRelease] {
        releases.filter { release in
            switch show {
            case .all: return true
            case .privateOnly: return release.isPrivate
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
    public static func show(_ show: ReleaseShow, keeping anchorID: String?, shownIDs: [String]) -> ReleaseShow {
        guard let anchorID, !shownIDs.contains(anchorID) else { return show }
        return .all
    }

    /// The row fits when each label fits at the smallest scale of the fixed row.
    public static func segmentsFit(labelWidths: [Double], rowWidth: Double) -> Bool {
        guard let widest = labelWidths.max() else { return true }
        let segmentWidth = widest * ColorTokens.segmentedMinimumLabelScale
            + 2 * ColorTokens.segmentedMinimumLabelSpace
        return segmentWidth * Double(labelWidths.count) <= rowWidth
    }
}
