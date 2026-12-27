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
        let bundleID = Bundle.main.bundleIdentifier ?? "org.musicindex.rainbrook"
        var http: any PushHTTP = URLSessionPushHTTP()
        var secrets: any SecretStore = KeychainSecretStore(service: KeychainSecretStore.pushService)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(UITestLaunchData.liveRemindersArgument) {
            http = UITestLiveRemindersPushHTTP(bundleID: bundleID)
            secrets = UITestLiveRemindersPushSecrets()
        }
        #endif
        model = PushModel(bundleID: bundleID, sandbox: sandbox, secrets: secrets,
                          http: http, permission: SystemPushPermission())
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

#if DEBUG
private struct UITestLiveRemindersPushSecrets: SecretStore {
    func read() async throws -> String? { nil }
    func write(_ value: String) async throws {}
    func delete() async throws {}
}

private struct UITestLiveRemindersPushHTTP: PushHTTP {
    let bundleID: String

    func send(_ request: URLRequest) async throws -> PushHTTPResponse {
        guard request.httpMethod == "GET",
              request.url?.absoluteString == UITestIndexHTTP.remindersPushBase + "/v1/push/key" else {
            throw URLError(.cannotFindHost)
        }
        let body = Data(#"{"vapid_key":"test-key","max_feeds":25,"apns_topic":"\#(bundleID)"}"#.utf8)
        return PushHTTPResponse(status: 200, body: body)
    }
}
#endif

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
