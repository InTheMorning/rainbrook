#if os(iOS)
import Combine
import Foundation
import MusicIndexFFI
import RainbrookCore
import UIKit
import UserNotifications

/// Connects the push model to iOS and to the other models (musicindex ADR 0172 R-PUSH-9 item 3).
/// Write no token, payload or push value in a log (R-PUSH-9 item 7).
@MainActor
final class PushDriver {
    static let shared = PushDriver()

    let model: PushModel
    private var follows: FollowsModel?
    private var library: AnyCancellable?

    private init() {
        #if targetEnvironment(simulator)
        let sandbox = true
        #else
        let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
        let sandbox = isPushSandbox(profile: profile.flatMap { try? Data(contentsOf: $0) })
        #endif
        model = PushModel(bundleID: Bundle.main.bundleIdentifier ?? "org.musicindex.rainbrook", sandbox: sandbox,
                          secrets: KeychainSecretStore(service: KeychainSecretStore.pushService),
                          http: URLSessionPushHTTP(), permission: SystemPushPermission())
        model.requestToken = { UIApplication.shared.registerForRemoteNotifications() }
    }

    /// Call it after the station list has its stored rows.
    func configure(follows: FollowsModel) {
        guard self.follows == nil else { return }
        self.follows = follows
        model.setLibraryArtists = { [weak follows] on in follows?.library.setPushArtists(on) }
        // `$contents` sends the value before the property changes, so the task reads it later.
        library = follows.library.$contents.map(\.artistPush).removeDuplicates().dropFirst().sink { [weak self] _ in
            Task { self?.sendSources() }
        }
        observeSources()
    }

    private func observeSources() {
        let sources = withObservationTracking {
            self.sources
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeSources() }
        }
        if let sources { model.setSources(sources) }
    }

    private func sendSources() {
        if let sources { model.setSources(sources) }
    }

    private var sources: PushSources? {
        guard let follows else { return nil }
        let artists = follows.library.contents.artistPush
        return PushSources(
            base: follows.nodeSettings.services.push, isNodeRead: follows.nodeSettings.isNodeRead,
            showExplicit: SavedCatalogFilter.shared.showExplicit,
            stationFeeds: pushStationFeeds(rows: StationsModel.shared.view.rows),
            artistFeeds: artists.feeds, artistFeedsKnown: artists.known)
    }
}

private struct ArtistPush: Equatable {
    let feeds: [LibraryPushFeed]
    let known: Bool
}

private extension MusicIndexFFI.LibraryView {
    var artistPush: ArtistPush { ArtistPush(feeds: artistPushFeeds, known: artistPushFeedsKnown) }
}

private struct SystemPushPermission: PushPermission {
    func isAllowed() async -> Bool {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }

    func request() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            // An error is not a refusal. A false refusal would delete the registration.
            return await isAllowed()
        }
    }
}

/// iOS gives the device token and the notifications only to delegates. The notification delegate must exist before the
/// launch ends, or iOS drops the tap that started the app.
final class PushAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // With no token, the registration waits. The next opening of the app asks again.
    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushDriver.shared.model.receive(deviceToken: deviceToken)
    }

    // iOS calls these functions on the main thread. With a completion handler, the answer also stays on that thread.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let payload = Self.payload(notification)
        let shows = MainActor.assumeIsolated { payload.map { PushDriver.shared.model.receive($0) } ?? false }
        completionHandler(shows ? [.banner, .list, .sound] : [])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let payload = Self.payload(response.notification) {
            MainActor.assumeIsolated { PushDriver.shared.model.receiveTap(payload) }
        }
        completionHandler()
    }

    private nonisolated static func payload(_ notification: UNNotification) -> Data? {
        let values = notification.request.content.userInfo
        guard JSONSerialization.isValidJSONObject(values) else { return nil }
        return try? JSONSerialization.data(withJSONObject: values)
    }
}
#endif
