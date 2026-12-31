import Foundation
import MusicIndexFFI

/// Tells if the scene of the app is active. `RootView` keeps the value current.
/// A task of a view keeps the `scenePhase` value of its start, so after a wait it must read this object.
@MainActor
public final class SceneActivity {
    public static let shared = SceneActivity(isActive: false)
    private let activity: ValueUpdates<Bool>
    public var isActive: Bool {
        get { activity.value }
        set { activity.send(newValue) }
    }

    public init(isActive: Bool) {
        activity = ValueUpdates(isActive)
    }

    /// Gives the current state and the stream of its changes.
    public func subscription() -> (Bool, AsyncStream<Bool>) { activity.subscription() }

    /// Waits until the scene is not active. A canceled task stops the wait.
    public func waitUntilInactive() async { await activity.wait { !$0 } }
}

/// A crate list that gets the event "app resumed".
public protocol ResumableList: CrateList {
    static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event
}

/// A crate list that sends no request while the app is in the background (musicindex ADR 0125 R-VIEW-3 item 3).
public protocol PausableList: ResumableList {
    static var appPaused: Event { get }
}

extension ListRunner where List: PausableList {
    /// Sends the current state of the scene. Call it after the screen stores the runner and before the first open
    /// event. A change during the call also gets to the list. The screen sends each subsequent change.
    public func sendState(of scene: SceneActivity) async {
        var sent: Bool?
        while true {
            let isActive = await scene.isActive
            guard isActive != sent else { return }
            send(isActive ? List.appResumed(nowMs: clock(), unixSecs: unixClock()) : List.appPaused)
            sent = isActive
        }
    }
}

extension ListRunner where List: ResumableList {
    /// Gives each "app resumed" of the scene to a list that no view sends scene events to. It gives no "app paused".
    public func followResume(of scene: SceneActivity) async {
        await follow(scene, paused: nil) { List.appResumed(nowMs: $0, unixSecs: $1) }
    }
}

extension ListRunner where List: PausableList {
    /// Gives each change of the scene to a list that no view sends scene events to. Call it before the first open
    /// event, so a list in the background sends no request.
    public func follow(_ scene: SceneActivity) async {
        await follow(scene, paused: List.appPaused) { List.appResumed(nowMs: $0, unixSecs: $1) }
    }
}

extension NodeOptionsRead: PausableList {
    public static var appPaused: Event { .appPaused }
    public static func appResumed(nowMs: UInt64, unixSecs: Int64) -> Event { .appResumed(nowMs: nowMs) }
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
