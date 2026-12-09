#if os(iOS)
import SwiftUI
import RainbrookCore

@MainActor
struct SettingsView: View {
    enum Route: Hashable {
        case root(SettingsRootRow.Kind)
        case autoBoost
    }

    let isTabRoot: Bool
    let boostStatus: String?
    @State private var path: [Route]

    init(boostStatus: String?, opensAutoBoost: Bool = false, isTabRoot: Bool = false) {
        self.isTabRoot = isTabRoot
        self.boostStatus = boostStatus
        _path = State(initialValue: opensAutoBoost ? [.root(.boosts), .autoBoost] : [])
    }

    @State private var streamQuality = StreamQualitySetting().quality
    @State private var autoBoostOn = BoostSettings().isEnabled
    @StateObject private var wallet = WalletSettingsModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    ForEach(SettingsRoot.rows(
                        streamQuality: streamQuality, walletConnected: walletConnected, autoBoostOn: autoBoostOn
                    ), id: \.kind) { row in
                        NavigationLink(value: Route.root(row.kind)) {
                            HStack {
                                Text(row.title)
                                Spacer()
                                if let value = row.value {
                                    Text(value).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("Each change applies at once.")
                }
                versionSection
            }
            .navigationDestination(for: Route.self) { route in
                Group {
                    switch route {
                    case .root(.playback): PlaybackSettingsView()
                    case .root(.wallet): WalletSettingsView(model: wallet)
                    case .root(.boosts): BoostsSettingsView(wallet: wallet, boostStatus: boostStatus)
                    case .root(.diagnostics): DiagnosticsSettingsView()
                    case .autoBoost: AutoBoostSettingsView()
                    }
                }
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
            .task {
                await wallet.load()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if !isTabRoot { Button("Done") { dismiss() } }
                }
            }
        }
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
                Button("Copy") {
                    UIPasteboard.general.string = line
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
        streamQuality = StreamQualitySetting().quality
        autoBoostOn = BoostSettings().isEnabled
    }
}

private struct DiagnosticsSettingsView: View {
    var body: some View {
        List {
            NavigationLink("Playback log") { PlaybackLogView() }
                .accessibilityIdentifier("playbackLogLink")
        }
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
