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
    @State private var routeRequest: PlayerRouteRequest?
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
            BrowserTabRoot(title: appText("Live"), tab: .live, request: routeRequest, resetID: liveRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem { Label("Live", systemImage: "dot.radiowaves.left.and.right") }
                .tag(BrowserTabs.Tab.live)

            BrowserTabRoot(title: appText("Library"), tab: .library, request: routeRequest, resetID: libraryRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .tabItem {
                    Label("Library", systemImage: "square.stack")
                        .accessibilityValue(library.contents.lists.new.badgeLabel ?? "")
                }
                .badge(Int(library.contents.lists.new.count))
                .tag(BrowserTabs.Tab.library)

            SettingsView(boostStatus: trackInfo.boost.status, isTabRoot: true, miniPlayer: miniPlayer)
                .id(settingsRootReset)
                .environmentObject(trackInfo.boost)
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(BrowserTabs.Tab.settings)

            BrowserTabRoot(title: appText("Search"), tab: .search, request: routeRequest, resetID: searchRootReset, player: player, trackInfo: trackInfo,
                           miniPlayer: miniPlayer)
                .id(follows.indexBase)
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
                .tag(BrowserTabs.Tab.search)
        }
        .task {
            undoCenter.configure(library: library, playlists: playlists, player: player,
                                 stationRestored: { trackInfo.reloadSettings() })
            trackInfo.boost.musicIndex = follows.client
            trackInfo.boost.library = library
            player.library = library
            if let play = player.plays.current, let item = player.queueView.current {
                trackInfo.boost.startOnDemandPlay(play, item: item)
            }
            await follows.readFollowedFeeds()
        }
        .onChange(of: follows.indexBase) { trackInfo.readFeedsAgain() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            SceneActivity.shared.isActive = phase == .active
            if phase == .active { PushDriver.shared.model.open() }
            if phase == .background {
                library.setPaused(true)
                PushDriver.shared.model.close()
            }
            if phase == .active {
                library.setPaused(false)
            }
        }
        .sheet(isPresented: $showingPlayer) {
            PlayerView(player: player, trackInfo: trackInfo, openPage: openPage)
                .environment(\.openBrowserRoute, OpenBrowserRoute(owner: "player") { openRoute($0) })
        }
        // musicindex ADR 0172 R-PUSH-1 item 5: a tap on a notification opens the show and starts no playback.
        .onChange(of: PushDriver.shared.model.tappedShow, initial: true) { _, show in
            guard let show else { return }
            PushDriver.shared.model.finishShow()
            openRoute(show.route)
        }
        // ADR 0044 item 49: **Undo** of **Delete Playlist** opens the page again in the tab on the screen. The player can open
        // the page in each tab, so the list of the playlists cannot do this.
        .onChange(of: undoCenter.reopenPlaylist) { _, id in
            guard let id, let playlist = playlists.contents.playlist(id: id) else { return }
            undoCenter.reopenPlaylist = nil
            openRoute(.personalPlaylist(id: id, name: playlist.name))
        }
        .onReceive(WalletLinkPresenter.shared.connected) {
            Task { await trackInfo.boost.refreshWalletConnection() }
        }
        // ADR 0044 item 50: the sheets also get the models, because the queue sheet shows the Library state.
        .environmentObject(follows)
        .environmentObject(library)
        .environmentObject(playlists)
        .environmentObject(DownloadModel.shared)
        // musicindex ADR 0141: the rows mark the track that plays now. The value changes only with the track.
        .environment(\.playingTrack, player.transport.isOnDemand ? player.queueView.current.map(PlayingTrack.init) : nil)
    }

    /// musicindex ADR 0173 R-PLAYERLINK-5: the page of the title of the top bar of the player.
    private func openPage(_ page: PlayerPage) {
        switch page {
        case .route(let route): openRoute(route)
        case .library:
            showingPlayer = false
            select(.library)
            libraryRootReset += 1
        case .libraryShow(let guid, let title):
            if let show = library.contents.lists.podcasts.shows.first(where: { $0.feedGuid == guid }) {
                openRoute(.libraryShow(show))
            } else if isPrivateKey(key: guid) {
                openRoute(.privateRelease(feedGuid: guid, title: title))
            } else {
                openRoute(.podcast(target: .show(feedGuid: guid, title: title)))
            }
        }
    }

    private func openRoute(_ route: BrowserRoute) {
        showingPlayer = false
        if tabs.selected == .settings { select(.library) }
        routeRequest = PlayerRouteRequest(tab: tabs.selected, route: route)
    }

    private func select(_ tab: BrowserTabs.Tab) {
        undoCenter.action()
        if tabs.selected == .settings && tab != .settings {
            trackInfo.reloadSettings()
        }
        // The Settings tab starts fresh each time it opens, as the Settings sheet did. Another screen can change a
        // setting that a page of Settings keeps in its own state.
        if tab == .settings && tabs.selected != .settings { settingsRootReset += 1 }
        if tab == .library && tabs.selected != .library {
            Task { await follows.readFollowedFeeds() }
        }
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
                    progress: player.progress,
                    trackInfo: trackInfo,
                    hasSelectedStation: hasSelectedStation,
                    openPlayer: { showingPlayer = true }
                )
            }
        }
    }
}

private struct PlayerRouteRequest: Equatable {
    let id = UUID()
    let tab: BrowserTabs.Tab
    let route: BrowserRoute
}

@MainActor
private struct BrowserTabRoot<MiniPlayerView: View>: View {
    let title: String
    let tab: BrowserTabs.Tab
    let request: PlayerRouteRequest?
    let resetID: Int
    let player: RadioPlayer
    let trackInfo: TrackInfoModel
    /// ADR 0058 item 2. Each page of the stack puts the mini player in its own bottom inset. An inset outside the
    /// NavigationStack does not reach the pages, so a bottom bar of a page showed behind the mini player
    /// (operator report, 2026-12-06).
    let miniPlayer: MiniPlayerView
    @State private var path: [BrowserRoute] = []
    @State private var previousResetID = 0
    @State private var previousRequestID: UUID?

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if tab == .search { SearchView(player: player) }
                else if tab == .live { LiveView(player: player, trackInfo: trackInfo) }
                else { LibraryView(player: player) }
            }
                .miniPlayerInset(miniPlayer)
                .modifier(BrowserDestinations(player: player, miniPlayer: miniPlayer))
                .navigationTitle(title)
        }
        .environment(\.openBrowserRoute, OpenBrowserRoute(owner: "\(tab)") { path.append($0) })
        .onChange(of: request, initial: true) { _, request in
            guard let request, request.tab == tab, request.id != previousRequestID else { return }
            previousRequestID = request.id
            path.append(request.route)
        }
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
    @ObservedObject var progress: PlaybackProgress
    @ObservedObject var trackInfo: TrackInfoModel
    let hasSelectedStation: Bool
    let openPlayer: () -> Void
    @State private var manualSheet: BoostModel.ManualSheet?
    @State private var showingWallet = false

    private var model: PlayerScreenView {
        playerScreen(input: PlayerScreenInput(
            state: player.state,
            hasSavedStream: hasSelectedStation || player.liveItem != nil,
            waitingForNetwork: player.waitingForNetwork,
            source: player.transport,
            window: player.window,
            position: player.position,
            durationSeconds: player.trackDuration
        ), language: appLanguage)
    }

    var body: some View {
        let boostState = trackInfo.boost.boostButtonState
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
                            .foregroundStyle(.textMuted)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .accessibilityLabel("Open the player")

            Button {
                switch boostState {
                case .openSheet: manualSheet = trackInfo.boost.manualSheet(position: player.episodeBoostPosition)
                case .openWallet: showingWallet = true
                case .inactive: break
                }
            } label: {
                Image(systemName: "bolt.heart")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            // ADR 0058 item 2: with no wallet, **Boost** is gray but active.
            .tint(boostState == .openWallet ? Color.textMuted : nil)
            .disabled(boostState == .inactive)
            .accessibilityLabel("Boost")
            .accessibilityHint(boostState == .openWallet ? Text("Set up a wallet to boost.") : Text(""))
            .accessibilityIdentifier("bolt.heart")
            .task { await trackInfo.boost.refreshWalletConnection() }
            .sheet(item: $manualSheet) { sheet in
                BoostSheet(boost: trackInfo.boost, sheet: sheet)
            }
            .sheet(isPresented: $showingWallet, onDismiss: {
                Task { await trackInfo.boost.refreshWalletConnection() }
            }) {
                SettingsView(boostStatus: trackInfo.boost.status, opensWallet: true)
                    .environmentObject(trackInfo.boost)
            }

            Button {
                switch model.control {
                case .play: player.playFromControls()
                case .pause: player.pause()
                case .stop: player.stop()
                }
            } label: {
                Image(systemName: model.control.symbol)
                    .font(.system(size: 36))
                    .frame(width: 52, height: 52)
                    .contentShape(Rectangle())
                    .symbolEffect(.pulse, options: .repeating, isActive: model.isConnecting)
            }
            .disabled(!model.isControlEnabled)
            .accessibilityLabel(model.control.spokenName)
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
                    .foregroundStyle(.textMuted)
            }
        }
        .artCorners()
        .accessibilityHidden(true)
    }
}


extension View {
    /// ADR 0058 §The tabs item 2: the mini player stays above the tabs, and the keyboard covers it, as in the system
    /// music apps. Without the keyboard, the content has a bottom inset of the mini player height. With the keyboard,
    /// the keyboard inset alone applies, so that the last row ends directly above the keyboard.
    /// The Settings sheet has no mini player (`EmptyView`) and gets no inset.
    @ViewBuilder
    func miniPlayerInset<Bar: View>(_ bar: Bar) -> some View {
        if Bar.self == EmptyView.self {
            self
        } else {
            modifier(MiniPlayerInset(bar: bar))
        }
    }
}

/// While the keyboard shows, the mini player has no height and is not visible. The keyboard covers the position of
/// the mini player, so the screen shows the same result as a keyboard that covers it. The mini player stays in the
/// view tree, because it owns the boost sheet. When the inset removed it, a tap on a text field closed that sheet.
/// An overlay that ignores the keyboard safe area did not work: after the Search results changed, the overlay got
/// the keyboard inset again, and the mini player moved up above the keyboard (shot series of 2026-12-11).
private struct MiniPlayerInset<Bar: View>: ViewModifier {
    let bar: Bar
    @State private var keyboardShows = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bar
                    .frame(height: keyboardShows ? 0 : nil, alignment: .top)
                    .opacity(keyboardShows ? 0 : 1)
                    .allowsHitTesting(!keyboardShows)
                    .accessibilityHidden(keyboardShows)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) {
                let end = ($0.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .null
                let shows = !end.isNull && end.minY < UIScreen.main.bounds.maxY
                if shows != keyboardShows { keyboardShows = shows }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                if keyboardShows { keyboardShows = false }
            }
    }
}
#endif
