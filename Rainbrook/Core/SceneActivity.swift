import Foundation
import MusicIndexFFI

/// Tells if the scene of the app is active. `RootView` keeps the value current.
/// A task of a view keeps the `scenePhase` value of its start, so after a wait it must read this object.
@MainActor
public final class SceneActivity {
    public static let shared = SceneActivity(isActive: false)
    public var isActive: Bool

    public init(isActive: Bool) {
        self.isActive = isActive
    }
}

/// A crate list that sends no request while the app is in the background (musicindex ADR 0125 R-VIEW-3 item 3).
public protocol PausableList: CrateList {
    static var appPaused: Event { get }
    static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event
}

extension ListRunner where List: PausableList {
    /// Sends the current state of the scene. Call it after the screen stores the runner and before the first open
    /// event. A change during the call also gets to the list. The screen sends each subsequent change.
    public func sendState(of scene: SceneActivity) async {
        var sent: Bool?
        while true {
            let isActive = await scene.isActive
            guard isActive != sent else { return }
            setPaused(!isActive)
            send(isActive ? List.appResumed(nowMs: clock(), unixSecs: unixClock()) : List.appPaused)
            sent = isActive
        }
    }
}

extension SearchList: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
}

extension RecentFeedsList: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
}

extension RecentTracksList: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
}

extension ArtistBrowseList: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
}

extension ArtistNamesList: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
}

extension LiveTabList: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event {
        .appResumed(nowMs: nowMs, unixSecs: unixSecs)
    }
}

extension FeedPage: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event {
        .appResumed(nowMs: nowMs, unixSecs: unixSecs)
    }
}

extension TrackInformation: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
}
