#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct SearchView: View {
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @State private var text = ""
    @State private var kind = BrowserSearch.Kind.all
    @State private var search = BrowserSearch()
    @State private var isLoading = false
    @State private var completedText: String?

    private struct Request: Equatable {
        let text: String
        let kind: BrowserSearch.Kind
    }

    private var request: Request { Request(text: text, kind: kind) }
    private var query: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var hasNoResults: Bool {
        if kind == .live { return search.liveRows.isEmpty }
        return search.shown(kind).isEmpty && (kind != .all || search.liveRows.isEmpty)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(BrowserSearch.Kind.allCases, id: \.self) { option in
                        Button { kind = option } label: {
                            Text(option.title)
                                .padding(.horizontal, 12)
                                .frame(minWidth: 44, minHeight: 44)
                                .background(kind == option ? Color(token: ColorTokens.accentTint) : Color.clear,
                                            in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(kind == option ? .isSelected : [])
                    }
                }
                .padding(.horizontal)
            }
            List {
                if search.isUnavailable && !query.isEmpty {
                    Text("musicindex is not available").foregroundStyle(.secondary)
                }
                if query.isEmpty {
                    Text("Type the name of an artist, a release or a playlist.")
                        .foregroundStyle(.secondary)
                } else {
                    if isLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Search") }
                    if kind == .all {
                        ForEach(BrowserSearch.Kind.allCases.dropFirst(), id: \.self) { section in
                            let rows = Array(search.shown(section).prefix(BrowserSearch.allRowLimit))
                            if section == .live {
                                LiveItemsSection(title: "Live", rows: Array(search.liveRows.prefix(BrowserSearch.allRowLimit)), player: player)
                            } else if !rows.isEmpty {
                                Section(section.title) {
                                    ForEach(rows) { row in BrowserResultRow(row: row) }
                                }
                            }
                        }
                    } else if kind == .live {
                        ForEach(search.liveRows) { row in LiveItemPlaybackRow(row: row, player: player) }
                    } else {
                        ForEach(search.shown(kind)) { row in BrowserResultRow(row: row) }
                    }
                    if !isLoading && completedText == query && hasNoResults && !search.isUnavailable {
                        Text("No results for \(query)").foregroundStyle(.secondary)
                    }
                }
            }
        }
        .searchable(text: $text)
        .task(id: request) {
            let current = request
            let trimmed = current.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { isLoading = false; return }
            isLoading = true
            do { try await Task.sleep(for: .milliseconds(500)) }
            catch { return }
            var result = search
            await result.search(trimmed, kind: current.kind, client: follows.client, now: ProcessInfo.processInfo.systemUptime)
            guard !Task.isCancelled, current == request else { return }
            search = result
            completedText = trimmed
            isLoading = false
        }
    }
}

extension BrowserSearch.Kind {
    var title: String {
        switch self {
        case .all: "All"
        case .artists: "Artists"
        case .releases: "Releases"
        case .tracks: "Tracks"
        case .playlists: "Playlists"
        case .curators: "Curators"
        case .live: "Live"
        }
    }
}

@MainActor
private struct BrowserResultRow: View {
    let row: BrowserSearch.Row

    var body: some View {
        HStack {
            NavigationLink(value: row.route) {
                HStack {
                    BrowserArtwork(url: row.imageURL)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title)
                        if let subtitle = row.subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
                        Text(row.typeWord).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if let follow = row.route.follow { BrowserFollowButton(follow: follow) }
        }
    }
}
#endif
