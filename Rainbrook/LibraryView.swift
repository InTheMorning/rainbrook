#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct LibraryView: View {
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var stations: [Station] = []

    var body: some View {
        List {
            LibraryFollowsSection(
                title: "Artists", emptyText: "Follow an artist in Search.",
                rows: follows.list.follows.filter { $0.kind == .artistName || $0.kind == .artistPublisher }
            )
            LibraryFollowsSection(
                title: "Playlists", emptyText: "Follow a playlist in Search.",
                rows: follows.list.follows.filter { $0.kind == .playlist }
            )
            LibraryFollowsSection(
                title: "Curators", emptyText: "Follow a curator in Search.",
                rows: follows.list.follows.filter { $0.kind == .curator }
            )
            Section("Stations") {
                if stations.isEmpty {
                    Text("Add a station in Settings.").foregroundStyle(.secondary)
                }
                ForEach(stations) { station in
                    Button {
                        StationStore().select(id: station.id)
                        player.playStationFromControls()
                    } label: {
                        Text(station.name)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .onAppear { stations = StationStore().stations }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            stations = StationStore().stations
        }
        .task(id: FollowReadID(follows: follows.list.follows, isActive: scenePhase == .active)) {
            guard scenePhase == .active else { return }
            await follows.refresh(includeLive: false)
        }
    }
}

private struct LibraryFollowsSection: View {
    let title: LocalizedStringKey
    let emptyText: LocalizedStringKey
    let rows: [Follow]

    var body: some View {
        Section(title) {
            if rows.isEmpty {
                Text(emptyText).foregroundStyle(.secondary)
            }
            ForEach(rows, id: \.self) { follow in
                NavigationLink(value: route(for: follow)) {
                    Text(follow.name).frame(minHeight: 44)
                }
            }
        }
    }

    private func route(for follow: Follow) -> BrowserRoute {
        switch follow.kind {
        case .artistName: .artistName(key: follow.key, name: follow.name)
        case .artistPublisher: .artistPublisher(feedGuid: follow.key, name: follow.name)
        case .playlist: .playlist(feedGuid: follow.key, title: follow.name)
        case .curator: .curator(feedGuid: follow.key, name: follow.name)
        }
    }
}
#endif
