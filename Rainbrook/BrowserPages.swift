#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct BrowserDestinations: ViewModifier {
    let player: RadioPlayer

    func body(content: Content) -> some View {
        content.navigationDestination(for: BrowserRoute.self) { route in
            BrowserPage(route: route, player: player).id(route)
        }
    }
}

@MainActor
struct BrowserFollowButton: View {
    @EnvironmentObject private var follows: FollowsModel
    let follow: Follow

    var body: some View {
        let selected = follows.contains(follow)
        Button { follows.toggle(follow) } label: {
            ZStack {
                Text("Following").hidden().accessibilityHidden(true)
                Text(selected ? "Following" : "Follow")
            }
            .padding(.horizontal, 8)
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(!follows.isLoaded)
        .accessibilityLabel(selected ? "Following" : "Follow")
        .accessibilityValue(follow.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct BrowserArtwork: View {
    let url: URL?
    var size: CGFloat? = 44

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Image(systemName: "music.note").frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.secondary).background(.quaternary)
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }
}

@MainActor
private struct BrowserPage: View {
    let route: BrowserRoute
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @State private var showingOverride = false
    @State private var context: BrowserContext?
    @State private var links: [PageLink] = []
    @State private var isUnavailable = false
    @State private var isLoading = false

    private struct PageLink: Identifiable {
        let id: String
        let title: String
        let route: BrowserRoute
        let imageURL: URL?
    }

    private var title: String {
        switch route {
        case .artistName(_, let title), .artistPublisher(_, let title), .release(_, let title),
             .playlist(_, let title), .curator(_, let title): title
        }
    }

    private var overrideTarget: BoostOverrideSheet.Target? {
        switch route {
        case .release(let guid, let name): .init(target: .release(feedGuid: guid), name: name)
        default: nil
        }
    }

    var body: some View {
        List {
            if isUnavailable { Text("musicindex is not available").foregroundStyle(.secondary) }
            if let follow = route.follow { BrowserFollowButton(follow: follow) }
            if case .release(let guid, _) = route {
                ReleaseLibraryAction(feedGuid: guid, context: context)
            }
            if overrideTarget != nil {
                Button { showingOverride = true } label: {
                    Text("Auto-boost")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
            if isLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Loading") }
            if let follow = route.follow, follow.kind == .artistName || follow.kind == .artistPublisher {
                LiveItemsSection(title: "Live", rows: follows.liveRows(for: follow), player: player)
            }
            if let context {
                if context.canPlay {
                    Button { player.playContext(context.items, at: 0, title: title) } label: {
                        Label("Play", systemImage: "play.fill").frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }
                ForEach(context.rows) { row in
                    BrowserTrackRow(row: row, player: player) {
                        guard let index = row.contextIndex else { return }
                        player.playContext(context.items, at: index, title: title)
                    }
                }
            } else {
                ForEach(links) { link in
                    HStack {
                        NavigationLink(value: link.route) {
                            HStack {
                                BrowserArtwork(url: link.imageURL)
                                Text(link.title)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if let follow = link.route.follow { BrowserFollowButton(follow: follow) }
                    }
                }
            }
        }
        .navigationTitle(title)
        .sheet(isPresented: $showingOverride) {
            if let overrideTarget { BoostOverrideSheet(targets: [overrideTarget]) }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        let now = ProcessInfo.processInfo.systemUptime
        do {
            switch route {
            case .release(let guid, _), .playlist(let guid, _):
                let kind: BrowserContext.Kind
                if case .playlist = route { kind = .playlist } else { kind = .album }
                let loaded = try await BrowserContext.load(kind: kind, feedGuid: guid, client: follows.client, now: now)
                try Task.checkCancellation()
                context = loaded
            case .artistName(let key, _):
                let feeds: [FeedSummaryRow] = try await follows.client.all(.feedsByName(artistKey: key), now: now)
                try Task.checkCancellation()
                links = feeds.map {
                    PageLink(id: $0.feedGuid, title: $0.title, route: .release(feedGuid: $0.feedGuid, title: $0.title),
                             imageURL: $0.imageURL.flatMap(URL.init(string:)))
                }
            case .artistPublisher(let guid, _), .curator(let guid, _):
                let feed: FeedResponse = try await follows.client.object(.feed(guid: guid), now: now)
                try Task.checkCancellation()
                let playlist: Bool
                if case .curator = route { playlist = true } else { playlist = false }
                let direction = playlist ? "publisher_to_playlist" : "publisher_to_music"
                var seen = Set<String>()
                links = (feed.publisher ?? []).compactMap { row in
                    guard row.direction == direction, let guid = row.musicFeedGuid, seen.insert(guid).inserted else { return nil }
                    let title = row.remoteFeedTitle ?? guid
                    let destination: BrowserRoute = playlist ? .playlist(feedGuid: guid, title: title) : .release(feedGuid: guid, title: title)
                    return PageLink(id: guid, title: title, route: destination, imageURL: nil)
                }
            }
            isUnavailable = false
        } catch {
            if !Task.isCancelled { isUnavailable = true }
        }
    }
}

@MainActor
private struct ReleaseLibraryAction: View {
    let feedGuid: String
    let context: BrowserContext?
    @EnvironmentObject private var library: LibraryModel

    var body: some View {
        let release = context.flatMap { LibraryRelease(feedGuid: feedGuid, context: $0) }
        if library.contents.contains(feedGuid: feedGuid) {
            Label("In Library", systemImage: "checkmark.circle.fill").frame(minHeight: 44)
        } else {
            Button {
                if let release { library.add(release) }
            } label: {
                Label("Add to Library", systemImage: "plus.circle").frame(minHeight: 44)
            }
            .disabled(release == nil)
        }
        if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
    }
}

@MainActor
private struct BrowserTrackRow: View {
    let row: BrowserContext.Row
    let player: RadioPlayer
    let play: () -> Void

    var body: some View {
        Button(action: play) {
            HStack {
                Text(row.title).multilineTextAlignment(.leading)
                Spacer()
                if let duration = row.durationSeconds {
                    Text(PlayTimeText.text(seconds: duration)).monospacedDigit()
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(row.item == nil ? .secondary : .primary)
        .disabled(row.item == nil)
        .contextMenu { queueActions }
        .swipeActions(edge: .leading) { queueActions }
    }

    @ViewBuilder
    private var queueActions: some View {
        if let item = row.item {
            Button { player.playNext(item.withNewID()) } label: {
                Label("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward")
                    .frame(minWidth: 44, minHeight: 44)
            }
            Button { player.addToQueue(item.withNewID()) } label: {
                Label("Add to Queue", systemImage: "text.line.last.and.arrowtriangle.forward")
                    .frame(minWidth: 44, minHeight: 44)
            }
        }
    }
}
#endif
