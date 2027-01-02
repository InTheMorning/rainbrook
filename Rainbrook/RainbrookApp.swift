#if os(iOS)
import AppIntents
import SwiftUI
import RainbrookCore

@main
@MainActor
struct RainbrookApp: App {
    @UIApplicationDelegateAdaptor(PushAppDelegate.self) private var pushDelegate
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var undoCenter = UndoCenter()

    private let follows: FollowsModel

    init() {
        // UI check task 003: only a debug build reads the test data argument of the UI tests. It must run before
        // each model reads its stored data.
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if UITestLaunchData.isRequested(arguments) {
            let manager = FileManager.default
            let support = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            let caches = manager.urls(for: .cachesDirectory, in: .userDomainMask)
            // The paths of LibraryModel (JSONFileStore.standard) and of ArtworkLoader.
            UITestLaunchData.reset(
                defaults: .standard, domain: Bundle.main.bundleIdentifier ?? "org.musicindex.rainbrook",
                folders: support + caches,
                libraryFile: support.first?.appendingPathComponent("Rainbrook/library.json"),
                coverFolder: caches.first?.appendingPathComponent("Covers", isDirectory: true),
                manyReleases: arguments.contains(UITestLaunchData.manyReleasesArgument),
                playlistStore: arguments.contains(UITestLaunchData.playlistArgument) ? .standardPlaylists : nil,
                podcasts: arguments.contains(UITestLaunchData.podcastsArgument),
                artistDownloadStore: arguments.contains(UITestLaunchData.artistDownloadsArgument) ? .standard : nil,
                newItems: arguments.contains(UITestLaunchData.newItemsArgument),
                animatedCover: arguments.contains(UITestLaunchData.animatedCoverArgument),
                animatedCopy: arguments.contains(UITestLaunchData.animatedCopyArgument),
                singles: arguments.contains(UITestLaunchData.singlesArgument),
                explicitTrack: arguments.contains(UITestLaunchData.explicitTrackArgument),
                liveReminders: arguments.contains(UITestLaunchData.liveRemindersArgument),
                queueState: .requested,
                queueFile: PlaybackQueueFileStore.defaultFileURL()
            )
            Task { try? await WalletStore(secrets: KeychainSecretStore()).remove() }
            Self.drawEachTextSizeAtOnce()
        }
        #endif
        // ADR 0007 §Storage: this must run before each model reads or writes its stored data.
        KeychainSecretStore().deleteAtNewInstallation()
        let follows = FollowsModel()
        self.follows = follows
        // The app loads the Library before it opens the background URL session.
        // Each start is paused until the scene is active, because the system can start the app in the background.
        follows.library.setPaused(true)
        DownloadModel.shared.launch(podcastGuids: follows.library.podcastTrackGuids())
        follows.library.setAutoDownloadPodcasts(DownloadSettingsStore().settings.podcasts.autoDownload)
        StationsModel.shared.configure(client: follows.client)
        PushDriver.shared.configure(follows: follows)
        Task { await follows.nodeSettings.refreshAtStart() }
        // SwiftPM links the app code as a static archive. This reference keeps
        // RadioIntents.o, and so the App Intents, in the xtool binary. See ADR 0003.
        RadioShortcuts.updateAppShortcutParameters()
        // musicindex ADR 0145 R-ABOUT-5 item 5: no stored app name stays from an earlier version.
        BoostSettings().removeStoredAppName()
        // ADR 0022 §The playback log: the store reads the file off the main actor.
        Task { await PlaybackLogStore.shared.load() }
    }

    #if DEBUG
    /// The accessibility audit of the UI tests sets 12 text sizes, one after the other, and measures each text. It does
    /// not wait until the app shows the size. With many open pages, SwiftUI missed a size, and the audit then gave
    /// incorrect issues (docs/runbooks/ui-tests.md §The Accessibility Audit). Thus the app draws each size at once.
    private static func drawEachTextSizeAtOnce() {
        NotificationCenter.default.addObserver(
            forName: UIContentSizeCategory.didChangeNotification, object: nil, queue: nil
        ) { _ in
            MainActor.assumeIsolated {
                for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                    for window in scene.windows {
                        window.updateTraitsIfNeeded()
                        window.layoutIfNeeded()
                    }
                }
                CATransaction.flush()
            }
        }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(player: RadioPlayer.shared, follows: follows)
                .environmentObject(undoCenter)
                // Operator choice, 2026-12-05: the accent of musicindex-assets tokens.json is the tint of the app.
                .tint(Color(token: ColorTokens.accent))
                // Each date and each number that SwiftUI formats has the language of the labels (musicindex ADR 0162
                // R-LANG-5 item 5).
                .environment(\.locale, appLocale)
                .onAppear { Self.reportUITestState() }
                .onOpenURL { url in
                    if WalletLink.accepts(url) { return WalletLinkPresenter.shared.open(url) }
                    switch RadioURLAction(url) {
                    case .play?: RadioPlayer.shared.playStationFromControls()
                    case .stop?: RadioPlayer.shared.stop()
                    case nil: break
                    }
                }
        }
        .backgroundTask(.urlSession(DownloadModel.sessionIdentifier)) {
            await DownloadModel.shared.handleBackgroundEvents()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // ADR 0022 §The playback log: write the log when the app goes to the background.
            if phase == .active {
                DownloadModel.shared.setPaused(false)
                Self.reportUITestState()
            }
            guard phase == .background else { return }
            DownloadModel.shared.setPaused(true)
            undoCenter.background()
            Task { await PlaybackLogStore.shared.flush() }
        }
    }

    /// UI check task 003: with the test data, a debug build gives each window an identifier with the text size,
    /// the appearance and Reduce Transparency that the app reads. The UI test stops when the device state is not the
    /// state of the audit baseline. The identifier is on the window, because the baseline names the identifier of
    /// each audited element.
    private static func reportUITestState() {
        #if DEBUG
        guard UITestLaunchData.isRequested(ProcessInfo.processInfo.arguments) else { return }
        Task { @MainActor in
            await Task.yield()
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            for window in windows {
                window.accessibilityIdentifier = UITestLaunchData.stateIdentifier(
                    contentSize: window.traitCollection.preferredContentSizeCategory.rawValue,
                    dark: window.traitCollection.userInterfaceStyle == .dark,
                    reduceTransparency: UIAccessibility.isReduceTransparencyEnabled
                )
            }
        }
        #endif
    }
}
#endif
