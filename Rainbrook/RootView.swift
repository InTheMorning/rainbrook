#if os(iOS)
import SwiftUI
import UIKit
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct RootView: View {
    @ObservedObject private var player: RadioPlayer
    @StateObject private var trackInfo: TrackInfoModel
    @StateObject private var library = LibraryModel()
    @StateObject private var playlists = PersonalPlaylistsModel()
    @StateObject private var follows: FollowsModel
    @State private var tabs = BrowserTabs()
    @State private var showingSettings = false
    @State private var showingPlayer = false
    @State private var hasSelectedStation = StationStore().selected != nil
    @State private var liveRootReset = 0
    @State private var libraryRootReset = 0
    @State private var playlistsRootReset = 0
    @State private var searchRootReset = 0

    init(player: RadioPlayer) {
        self.player = player
        let follows = FollowsModel()
        _follows = StateObject(wrappedValue: follows)
        _trackInfo = StateObject(wrappedValue: TrackInfoModel(player: player, musicIndex: follows.client))
    }

    var body: some View {
        TabView(selection: Binding(
            get: { tabs.selected },
            set: { select($0) }
        )) {
            BrowserTabRoot(title: "Live", settingsID: "settingsButtonLive", settingsPresented: $showingSettings, resetID: liveRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Live", systemImage: "dot.radiowaves.left.and.right") }
                .tag(BrowserTabs.Tab.live)

            BrowserTabRoot(title: "Library", settingsID: "settingsButtonLibrary", settingsPresented: $showingSettings, resetID: libraryRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Library", systemImage: "square.stack") }
                .tag(BrowserTabs.Tab.library)

            BrowserTabRoot(title: "Playlists", settingsID: "settingsButtonPlaylists", settingsPresented: $showingSettings, resetID: playlistsRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Playlists", systemImage: "music.note.list") }
                .tag(BrowserTabs.Tab.playlists)

            BrowserTabRoot(title: "Search", settingsID: "settingsButtonSearch", settingsPresented: $showingSettings, resetID: searchRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
                .tag(BrowserTabs.Tab.search)
        }
        .task {
            trackInfo.boost.musicIndex = follows.client
            trackInfo.boost.library = library
            if let play = player.plays.current, let item = player.queue.current {
                trackInfo.boost.startOnDemandPlay(play, item: item)
            }
            await follows.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            hasSelectedStation = StationStore().selected != nil
        }
        .modifier(RainbrookSettingsSheet(
            player: player,
            trackInfo: trackInfo,
            showingSettings: $showingSettings,
            hasSelectedStation: $hasSelectedStation
        ))
        .sheet(isPresented: $showingPlayer, onDismiss: {
            // The Settings sheet of the player can change the selected station.
            hasSelectedStation = StationStore().selected != nil
        }) {
            PlayerView(player: player, trackInfo: trackInfo)
        }
        // ADR 0044 item 50: the sheets also get the models, because the queue sheet shows the Library state.
        .environmentObject(follows)
        .environmentObject(library)
        .environmentObject(playlists)
        .environmentObject(DownloadModel.shared)
    }

    private func select(_ tab: BrowserTabs.Tab) {
        guard tabs.select(tab) else { return }
        switch tab {
        case .live: liveRootReset += 1
        case .library: libraryRootReset += 1
        case .playlists: playlistsRootReset += 1
        case .search: searchRootReset += 1
        }
    }

    private var miniPlayer: some View {
        Group {
            if hasSelectedStation || player.queue.current != nil || player.liveItem != nil {
                MiniPlayer(
                    player: player,
                    trackInfo: trackInfo,
                    hasSelectedStation: hasSelectedStation,
                    openPlayer: { showingPlayer = true }
                )
            }
        }
    }
}

@MainActor
private struct BrowserTabRoot<MiniPlayerView: View>: View {
    let title: String
    let settingsID: String
    @Binding var settingsPresented: Bool
    let resetID: Int
    let player: RadioPlayer
    let trackInfo: TrackInfoModel
    /// ADR 0040 item 2. Each page of the stack puts the mini player in its own bottom inset. An inset outside the
    /// NavigationStack does not reach the pages, so a bottom bar of a page showed behind the mini player
    /// (operator report, 2026-12-06).
    let miniPlayer: MiniPlayerView
    @State private var path: [BrowserRoute] = []
    @State private var previousResetID = 0

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if title == "Search" { SearchView(player: player) }
                else if title == "Live" { LiveView(player: player, trackInfo: trackInfo) }
                else if title == "Playlists" { PlaylistsView(path: $path, player: player) }
                else { LibraryView(player: player) }
            }
                .safeAreaInset(edge: .bottom, spacing: 0) { miniPlayer }
                .modifier(BrowserDestinations(player: player, miniPlayer: miniPlayer))
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { settingsPresented = true } label: {
                            Label("Settings", systemImage: "gearshape")
                        }
                        .accessibilityIdentifier(settingsID)
                    }
                }
        }
        .environment(\.openBrowserRoute, OpenBrowserRoute { path.append($0) })
        .onChange(of: resetID) { _, value in
            guard previousResetID != value else { return }
            previousResetID = value
            path = []
        }
    }
}

@MainActor
private struct MiniPlayer: View {
    @ObservedObject var player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    let hasSelectedStation: Bool
    let openPlayer: () -> Void
    @State private var showingBoost = false

    private var model: PlayerScreenModel {
        PlayerScreenModel(
            state: player.state,
            hasSavedStream: hasSelectedStation || player.liveItem != nil,
            waitingForNetwork: player.waitingForNetwork,
            transport: player.transport,
            window: player.window,
            position: player.position
        )
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: openPlayer) {
                HStack(spacing: 8) {
                    miniArtwork
                        .frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(trackInfo.lines.title)
                            .lineLimit(1)
                            .font(.subheadline)
                        Text(trackInfo.lines.artist ?? "")
                            .lineLimit(1)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .accessibilityLabel("Open the player")

            Button { showingBoost = true } label: {
                Image(systemName: "bolt.heart")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .disabled(!trackInfo.boost.actions.isBoostActive)
            .accessibilityLabel("Boost")
            .sheet(isPresented: $showingBoost) {
                BoostSheet(boost: trackInfo.boost)
            }

            Button {
                switch model.control {
                case .play: player.playFromControls()
                case .pause: player.pause()
                case .stop: player.stop()
                }
            } label: {
                Image(systemName: Self.controlSymbol(model.control))
                    .font(.system(size: 36))
                    .frame(width: 52, height: 52)
                    .contentShape(Rectangle())
                    .symbolEffect(.pulse, options: .repeating, isActive: model.isConnecting)
            }
            .disabled(!model.isControlEnabled)
            .accessibilityLabel(Self.controlLabel(model.control))
            .accessibilityValue(model.isConnecting ? "Connecting" : "")
            .accessibilityIdentifier("miniPlaybackButton")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var miniArtwork: some View {
        Group {
            if let image = trackInfo.image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "radio")
                    .resizable()
                    .scaledToFit()
                    .padding(10)
                    .foregroundStyle(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }

    private static func controlSymbol(_ control: PlayerScreenModel.Control) -> String {
        switch control {
        case .play: "play.circle.fill"
        case .pause: "pause.circle.fill"
        case .stop: "stop.circle.fill"
        }
    }

    private static func controlLabel(_ control: PlayerScreenModel.Control) -> String {
        switch control {
        case .play: "Play"
        case .pause: "Pause"
        case .stop: "Stop"
        }
    }
}

@MainActor
struct RainbrookSettingsSheet: ViewModifier {
    @ObservedObject var player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @Binding var showingSettings: Bool
    @Binding var hasSelectedStation: Bool

    func body(content: Content) -> some View {
        content.sheet(isPresented: $showingSettings, onDismiss: {
            hasSelectedStation = StationStore().selected != nil
            trackInfo.reloadSettings()
        }) {
            SettingsView(
                boostStatus: trackInfo.boost.status
            )
            .environmentObject(trackInfo.boost)
        }
    }
}
#endif
