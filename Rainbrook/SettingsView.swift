#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The route type of `SettingsView`. It is outside the generic view, so that each page can name a route.
enum SettingsRoute: Hashable {
    case root(SettingsRootRow.Kind)
    case autoBoost
    case boostHistory
    case playbackLog
    case licenses
    case license(String)
}

private struct SettingsRootRowLabel: View {
    let row: SettingsRootRow
    @ScaledMetric private var tileSide = 30.0
    @ScaledMetric private var glyphSize = 14.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Label {
            // At a large text size, the value and the title do not fit side by side.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                Text(row.title).layoutPriority(1)
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                if let value = row.value {
                    Text(value)
                        .foregroundStyle(.textMuted)
                        .lineLimit(row.kind == .library ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } icon: {
            Image(systemName: row.symbol)
                .font(.system(size: glyphSize, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: tileSide, height: tileSide)
                .background(Color(token: row.tile), in: .rect(cornerRadius: tileSide * 0.23))
                .accessibilityHidden(true)
        }
    }
}

@MainActor
struct SettingsView<MiniPlayerView: View>: View {
    typealias Route = SettingsRoute

    let isTabRoot: Bool
    let boostStatus: String?
    /// ADR 0058 §The tabs item 2: the inset of each page holds the mini player. An inset outside the
    /// NavigationStack does not move the bottom edge of a pushed page (commit 8d2c686). Thus each page goes through
    /// `navigationDestination` below, and no page pushes a view with a closure link.
    private let miniPlayer: MiniPlayerView
    @State private var path: [Route]

    init(
        boostStatus: String?, opensAutoBoost: Bool = false, opensWallet: Bool = false,
        isTabRoot: Bool = false, miniPlayer: MiniPlayerView
    ) {
        let startPath: [Route] = if opensWallet {
            [.root(.wallet)]
        } else if opensAutoBoost {
            [.root(.boosts), .autoBoost]
        } else {
            []
        }
        self.isTabRoot = isTabRoot
        self.boostStatus = boostStatus
        self.miniPlayer = miniPlayer
        _path = State(initialValue: startPath)
    }

    @State private var downloadSettings = DownloadSettingsStore().settings
    @EnvironmentObject private var downloads: DownloadModel
    @State private var streamQuality = StreamQualitySetting().quality
    @State private var autoBoostOn = BoostSettings().isEnabled
    @StateObject private var wallet = WalletSettingsModel()
    private let savedFilter = SavedCatalogFilter.shared
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var boost: BoostModel
    @EnvironmentObject private var follows: FollowsModel

    var body: some View {
        NavigationStack(path: $path) {
            List {
                let groups = SettingsRoot.groups(
                    downloadSettings: downloadSettings, streamQuality: streamQuality,
                    walletConnected: walletConnected, autoBoostOn: autoBoostOn,
                    savedFilterText: savedFilter.text, nodeHost: follows.nodeSettings.host
                )
                ForEach(groups, id: \.first?.kind) { rows in
                    Section {
                        ForEach(rows, id: \.kind) { row in
                            Group {
                                if row.kind == .explicitContent {
                                    @Bindable var savedFilter = savedFilter
                                    Toggle(isOn: $savedFilter.showExplicit) { SettingsRootRowLabel(row: row) }
                                } else {
                                    NavigationLink(value: SettingsRoute.root(row.kind)) {
                                        SettingsRootRowLabel(row: row)
                                    }
                                }
                            }
                            .accessibilityIdentifier(row.accessibilityID)
                        }
                    } footer: {
                        // musicindex ADR 0164 R-EXPLICIT-7: the toggle is the last row of its group.
                        if rows.last?.kind == .explicitContent { Text(liveStatement(language: appLanguage)).foregroundStyle(.textMuted) }
                        if rows.first?.kind == groups.last?.first?.kind { Text("Each change applies at once.").foregroundStyle(.textMuted) }
                    }
                }
                versionSection
            }
            .miniPlayerInset(miniPlayer)
            .navigationDestination(for: Route.self) { route in
                Group {
                    switch route {
                    case .root(.library):
                        LibrarySettingsView(settings: Binding(get: { downloadSettings }, set: { settings in
                            DownloadSettingsStore().settings = settings
                            downloadSettings = settings
                            downloads.setSettings(settings)
                            follows.library.setAutoDownloadPodcasts(settings.podcasts.autoDownload)
                        }))
                    case .root(.playback): PlaybackSettingsView()
                    case .root(.notifications): NotificationsSettingsView()
                    case .root(.wallet): WalletSettingsView(model: wallet)
                    case .root(.boosts): BoostsSettingsView(wallet: wallet, boostStatus: boostStatus)
                    case .root(.savedFilter): SavedFilterSettingsView(store: savedFilter)
                    case .root(.explicitContent): EmptyView()
                    case .root(.node): NodeSettingsView(model: follows.nodeSettings)
                    case .root(.diagnostics): DiagnosticsSettingsView()
                    case .root(.about): AboutView()
                    case .licenses: LicensesView()
                    case .license(let id): LicenseView(id: id)
                    case .autoBoost: AutoBoostSettingsView()
                    case .boostHistory: BoostHistorySettingsView()
                    case .playbackLog: PlaybackLogView()
                    }
                }
                .miniPlayerInset(miniPlayer)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        if !isTabRoot { Button("Done") { dismiss() }.frame(minWidth: 44, minHeight: 44) }
                    }
                }
            }
            .onAppear(perform: reloadValues)
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
                reloadValues()
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: walletConnected) {
                if isTabRoot { Task { await boost.refreshWalletConnection() } }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if !isTabRoot { Button("Done") { dismiss() } }
                }
            }
        }
        // On the stack, not on the root list. The Boost button opens the sheet with the Wallet page on the stack, and
        // then the root list does not appear.
        .task { await wallet.load() }
        .onReceive(WalletLinkPresenter.shared.connected) { Task { await wallet.load() } }
    }

    // MARK: - Version

    /// musicindex ADR 0083 R-VERSION-4: one line with the build values at the end of Settings. The text can be
    /// selected, and Copy copies the line for a bug report.
    private var versionSection: some View {
        let line = AppBuildValues.current.versionLine
        return Section {
            HStack {
                Text(line)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                    .accessibilityIdentifier("versionLine")
                Spacer()
                Button {
                    UIPasteboard.general.string = line
                } label: {
                    // The accessibility audit of 2026-12-16 found a target of 40 x 20 points.
                    Text("Copy")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("copyVersionLine")
            }
        }
    }

    private var walletConnected: Bool {
        if case .connected = wallet.state { return true }
        return false
    }

    private func reloadValues() {
        downloadSettings = DownloadSettingsStore().settings
        streamQuality = StreamQualitySetting().quality
        autoBoostOn = BoostSettings().isEnabled
    }
}

/// ADR 0058 items 67 to 73: the page of the saved filter. The page stores the text when the keyboard closes and when
/// the page closes. It has no Save button.
private struct SavedFilterSettingsView: View {
    @State private var editor: SavedFilterEditor
    @Bindable private var store: SavedCatalogFilter
    @FocusState private var isFocused: Bool

    init(store: SavedCatalogFilter) {
        self.store = store
        _editor = State(initialValue: SavedFilterEditor(store: store))
    }

    var body: some View {
        Form {
            Section {
                TextField("Saved filter", text: Binding(get: { editor.text }, set: { editor.edit($0) }),
                          prompt: Text(verbatim: "-host:wavlake.com"))
                    .focused($isFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .submitLabel(.done)
                    .onSubmit { editor.save() }
                    .accessibilityIdentifier("savedFilterField")
                ForEach(editor.errors, id: \.self) { error in
                    Label(error, systemImage: "exclamationmark.circle")
                        .foregroundStyle(Color.danger)
                        .accessibilityIdentifier("savedFilterError")
                }
                ForEach(editor.warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Color.warning)
                        .accessibilityIdentifier("savedFilterWarning")
                }
            } footer: {
                Text("Search and Live hide each result that this filter removes. Library shows each saved item. Use a minus sign before each term. Example: -host:wavlake.com hides the releases from wavlake.com. Clear the field to show all results.")
                    .foregroundStyle(.textMuted)
            }
            if store.showsPublicPlaylistsToggle {
                Section {
                    Toggle("Apply to public playlists", isOn: $store.appliesToPublicPlaylists)
                        .accessibilityIdentifier("savedFilterPublicPlaylists")
                }
            }
        }
        .keyboardDismissal()
        .onChange(of: isFocused) { _, focused in
            if !focused { editor.save() }
        }
        .onDisappear { editor.save() }
        .navigationTitle("Saved filter")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension SettingsView where MiniPlayerView == EmptyView {
    /// A Settings sheet has no mini player.
    init(boostStatus: String?, opensAutoBoost: Bool = false, opensWallet: Bool = false) {
        self.init(
            boostStatus: boostStatus, opensAutoBoost: opensAutoBoost, opensWallet: opensWallet, miniPlayer: EmptyView()
        )
    }
}

private struct DiagnosticsSettingsView: View {
    var body: some View {
        List {
            NavigationLink("Playback log", value: SettingsRoute.playbackLog)
                .accessibilityIdentifier("playbackLogLink")
        }
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
