#if os(iOS)
import AppIntents
import SwiftUI
import RainbrookCore

@main
@MainActor
struct RainbrookApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var undoCenter = UndoCenter()

    private let follows: FollowsModel

    init() {
        let follows = FollowsModel()
        self.follows = follows
        StationsModel.shared.configure(client: follows.client)
        // SwiftPM links the app code as a static archive. This reference keeps
        // RadioIntents.o, and so the App Intents, in the xtool binary. See ADR 0003.
        RadioShortcuts.updateAppShortcutParameters()
        // musicindex ADR 0145 R-ABOUT-5 item 5: no stored app name stays from an earlier version.
        BoostSettings().removeStoredAppName()
        // ADR 0022 §The playback log: the store reads the file off the main actor.
        Task { await PlaybackLogStore.shared.load() }
    }

    var body: some Scene {
        WindowGroup {
            RootView(player: RadioPlayer.shared, follows: follows)
                .environmentObject(undoCenter)
                // Operator choice, 2026-12-05: the accent of musicindex-assets tokens.json is the tint of the app.
                .tint(Color(token: ColorTokens.accent))
                .onOpenURL { url in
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
        .onChange(of: scenePhase) { _, phase in
            // ADR 0022 §The playback log: write the log when the app goes to the background.
            guard phase == .background else { return }
            undoCenter.background()
            Task { await PlaybackLogStore.shared.flush() }
        }
    }
}
#endif
