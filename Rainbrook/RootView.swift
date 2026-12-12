#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore

@MainActor
struct RootView: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var player: RadioPlayer
    @StateObject private var trackInfo: TrackInfoModel
    @StateObject private var library: LibraryModel
    @StateObject private var playlists = PersonalPlaylistsModel()
    @StateObject private var follows: FollowsModel
    @State private var tabs = BrowserTabs()
    @State private var showingPlayer = false
    private var hasSelectedStation: Bool { StationsModel.shared.selected != nil }
    @State private var liveRootReset = 0
    @State private var libraryRootReset = 0
    @State private var settingsRootReset = 0
    @State private var searchRootReset = 0

    init(player: RadioPlayer, follows: FollowsModel) {
        self.player = player
        _follows = StateObject(wrappedValue: follows)
        _library = StateObject(wrappedValue: follows.library)
        _trackInfo = StateObject(wrappedValue: TrackInfoModel(player: player, musicIndex: follows.client))
    }

    var body: some View {
        TabView(selection: Binding(
            get: { tabs.selected },
            set: { select($0) }
        )) {
            BrowserTabRoot(title: "Live", resetID: liveRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Live", systemImage: "dot.radiowaves.left.and.right") }
                .tag(BrowserTabs.Tab.live)

            BrowserTabRoot(title: "Library", resetID: libraryRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Library", systemImage: "square.stack") }
                .tag(BrowserTabs.Tab.library)

            SettingsView(boostStatus: trackInfo.boost.status, isTabRoot: true)
                .id(settingsRootReset)
                .environmentObject(trackInfo.boost)
                .miniPlayerInset(miniPlayer)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(BrowserTabs.Tab.settings)

            BrowserTabRoot(title: "Search", resetID: searchRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
                .tag(BrowserTabs.Tab.search)
        }
        .task {
            undoCenter.configure(library: library, playlists: playlists, player: player,
                                 stationRestored: { trackInfo.reloadSettings() })
            trackInfo.boost.musicIndex = follows.client
            trackInfo.boost.library = library
            if let play = player.plays.current, let item = player.queueView.current {
                trackInfo.boost.startOnDemandPlay(play, item: item)
            }
            await follows.load()
        }
        .onChange(of: scenePhase) { _, phase in
            library.send(phase == .active ? .appResumed : .appPaused)
        }
        .sheet(isPresented: $showingPlayer) {
            PlayerView(player: player, trackInfo: trackInfo)
        }
        // ADR 0044 item 50: the sheets also get the models, because the queue sheet shows the Library state.
        .environmentObject(follows)
        .environmentObject(library)
        .environmentObject(playlists)
        .environmentObject(DownloadModel.shared)
    }

    private func select(_ tab: BrowserTabs.Tab) {
        undoCenter.action()
        if tabs.selected == .settings && tab != .settings {
            trackInfo.reloadSettings()
        }
        // The Settings tab starts fresh each time it opens, as the Settings sheet did. Another screen can change a
        // setting that a page of Settings keeps in its own state.
        if tab == .settings && tabs.selected != .settings { settingsRootReset += 1 }
        guard tabs.select(tab) else { return }
        switch tab {
        case .live: liveRootReset += 1
        case .library: libraryRootReset += 1
        case .settings: settingsRootReset += 1
        case .search: searchRootReset += 1
        }
    }

    private var miniPlayer: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 0).undoPill()
            if hasSelectedStation || player.queueView.current != nil || player.liveItem != nil {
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
    let resetID: Int
    let player: RadioPlayer
    let trackInfo: TrackInfoModel
    /// ADR 0048 item 2. Each page of the stack puts the mini player in its own bottom inset. An inset outside the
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
                else { LibraryView(player: player) }
            }
                .miniPlayerInset(miniPlayer)
                .modifier(BrowserDestinations(player: player, miniPlayer: miniPlayer))
                .navigationTitle(title)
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

    private var model: PlayerScreenView {
        playerScreen(input: PlayerScreenInput(
            state: player.state,
            hasSavedStream: hasSelectedStation || player.liveItem != nil,
            waitingForNetwork: player.waitingForNetwork,
            source: player.transport,
            window: player.window,
            position: player.position,
            durationSeconds: player.trackDuration
        ))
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

    private static func controlSymbol(_ control: MainControl) -> String {
        switch control {
        case .play: "play.circle.fill"
        case .pause: "pause.circle.fill"
        case .stop: "stop.circle.fill"
        }
    }

    private static func controlLabel(_ control: MainControl) -> String {
        switch control {
        case .play: "Play"
        case .pause: "Pause"
        case .stop: "Stop"
        }
    }
}


extension View {
    /// ADR 0048 §The tabs item 2: the mini player stays above the tabs, and the keyboard covers it, as in the system
    /// music apps. Without the keyboard, the content keeps a clear inset of the mini player height. With the keyboard,
    /// the keyboard inset alone applies, so that the last row ends directly above the keyboard.
    func miniPlayerInset<Bar: View>(_ bar: Bar) -> some View {
        modifier(MiniPlayerInset(bar: bar))
    }
}

private struct MiniPlayerInset<Bar: View>: ViewModifier {
    let bar: Bar
    @State private var barHeight: CGFloat = 0
    /// The height of the area above the keyboard, and the height of the full area that the keyboard can cover.
    @State private var visibleHeight: CGFloat = 0
    @State private var fullHeight: CGFloat = 0

    /// The keyboard inset already lifts the content. The clear inset adds only the part of the mini player that the
    /// keyboard does not cover.
    private var contentInset: CGFloat {
        max(0, barHeight - max(0, fullHeight - visibleHeight))
    }

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: contentInset) }
            .overlay {
                ZStack {
                    Color.clear
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { visibleHeight = $0 }
                    Color.clear
                        .ignoresSafeArea(.keyboard, edges: .bottom)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
                        .overlay(alignment: .bottom) {
                            bar
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                                .ignoresSafeArea(.keyboard, edges: .bottom)
                        }
                }
            }
    }
}
#endif
