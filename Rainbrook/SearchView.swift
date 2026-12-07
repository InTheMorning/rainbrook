#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct SearchView: View {
    let player: RadioPlayer
    @EnvironmentObject private var follows: FollowsModel
    @State private var text = ""
    @FocusState private var fieldFocused: Bool
    @State private var scope = BrowserSearch.Scope.all
    @State private var search = BrowserSearch()
    @State private var options: SearchPlanOptions?
    @State private var isLoading = false
    @State private var completedText: String?
    @State private var submission = 0
    @State private var immediateRequest: Request?
    @State private var cursorRevision = 0
    @State private var recent: [FeedSummaryRow] = []
    @State private var recentUnavailable = false
    @State private var recentLoading = true
    @State private var didLoad = false

    private struct Request: Equatable {
        let text: String
        let options: SearchPlanOptions?
        let submission: Int
    }

    private var query: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var request: Request { Request(text: query, options: options, submission: submission) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Search", text: $text)
                    .submitLabel(.search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($fieldFocused)
                    .onSubmit { submit(text) }
                    .background(SearchCursorEnd(revision: cursorRevision))
                if !text.isEmpty {
                    Button {
                        text = ""
                        fieldFocused = true
                        cursorRevision += 1
                    } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                    }
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Clear")
                }
            }
            .frame(minHeight: 44)
            .padding(.leading, 12)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal)
            .padding(.vertical, 8)
            if !query.isEmpty {
                SegmentedControl(
                    selection: $scope,
                    segments: BrowserSearch.Scope.allCases.map { value in
                        (value: value, title: search.countText(scope: value).map { "\(value.title) \($0)" } ?? value.title)
                    },
                    accessibilityName: { search.countLabel(scope: $0) }
                )
                .padding(.horizontal)
            }
            List {
                if query.isEmpty {
                    if recentUnavailable { Text("musicindex is not available").foregroundStyle(.secondary) }
                    if recentLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Search") }
                    Section("Releases") {
                        ForEach(recent, id: \.feedGuid) { row in RecentSearchReleaseRow(row: row) }
                    }
                } else {
                    SearchResults(
                        search: search, scope: scope, query: query,
                        isLoading: isLoading, isCompleted: completedText == query,
                        examples: options.map { SearchFields.examples(options: $0) } ?? [], submit: submit
                    )
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if fieldFocused, let options {
                SearchFieldPanel(text: text, options: options, client: follows.client, apply: { edited in
                    text = edited
                    fieldFocused = true
                    cursorRevision += 1
                }, submit: submit)
            }
        }
        .keyboardDismissal(.screen)
        .toolbar {
            if !query.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { SearchSortMenu(sort: $search.sort) }
            }
        }
        .task {
            guard !didLoad else { return }
            didLoad = true
            options = await NodeCapabilities.read(client: follows.client, now: ProcessInfo.processInfo.systemUptime)
            do {
                let page: MusicIndexPage<FeedSummaryRow> = try await follows.client.page(
                    .recentFeeds(artistKey: nil), cursor: nil, now: ProcessInfo.processInfo.systemUptime
                )
                recent = page.rows
            } catch { recentUnavailable = true }
            recentLoading = false
        }
        .task(id: request) {
            let current = request
            guard !current.text.isEmpty, let options = current.options else { isLoading = false; return }
            isLoading = true
            if current != immediateRequest {
                do { try await Task.sleep(for: .milliseconds(500)) }
                catch { return }
            }
            var result = search
            await result.search(current.text, options: options, client: follows.client, now: ProcessInfo.processInfo.systemUptime)
            guard !Task.isCancelled, current == request else { return }
            result.sort = search.sort
            search = result
            completedText = current.text
            isLoading = false
        }
    }

    private func submit(_ value: String) {
        text = value
        submission += 1
        immediateRequest = request
        fieldFocused = false
    }
}

private struct SearchSortMenu: View {
    @Binding var sort: BrowserSearch.Sort

    var body: some View {
        Menu {
            ForEach(BrowserSearch.Sort.allCases, id: \.self) { value in
                Button { sort = value } label: {
                    if sort == value { Label(value.title, systemImage: "checkmark") }
                    else { Text(value.title) }
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Sort")
        .accessibilityValue(sort.title)
    }
}

private struct SearchResults: View {
    let search: BrowserSearch
    let scope: BrowserSearch.Scope
    let query: String
    let isLoading: Bool
    let isCompleted: Bool
    let examples: [String]
    let submit: (String) -> Void

    var body: some View {
        if let note = search.notes[scope] {
            VStack(alignment: .leading, spacing: 8) {
                Text(note.title).font(.headline)
                Text(note.text).foregroundStyle(.secondary)
            }
        }
        if search.isUnavailable { Text("musicindex is not available").foregroundStyle(.secondary) }
        if isLoading { ProgressView().frame(maxWidth: .infinity).accessibilityLabel("Search") }
        if scope == .all {
            let rows = search.shown(.all)
            SearchResultSection(title: "Releases", rows: rows.filter { $0.scope == .releases })
            SearchResultSection(title: "Tracks", rows: rows.filter { $0.scope == .tracks })
            SearchResultSection(title: "Artists and labels", rows: rows.filter { $0.scope == .all })
        } else {
            ForEach(search.shown(scope)) { row in BrowserResultRow(row: row) }
        }
        if !isLoading && isCompleted && search.shown(scope).isEmpty && search.notes[scope] == nil && !search.isUnavailable {
            Text("No results for \(query).").foregroundStyle(.secondary)
            SearchExamples(examples: examples, submit: submit)
        }
    }
}

private struct SearchResultSection: View {
    let title: String
    let rows: [BrowserSearch.Row]

    var body: some View {
        if !rows.isEmpty {
            Section(title) { ForEach(rows) { row in BrowserResultRow(row: row) } }
        }
    }
}

private struct RecentSearchReleaseRow: View {
    let row: FeedSummaryRow

    var body: some View {
        NavigationLink(value: BrowserRoute.release(feedGuid: row.feedGuid, title: row.title)) {
            HStack {
                BrowserArtwork(url: row.imageURL.flatMap(URL.init(string:)), color: ColorTokens.feed)
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.title)
                    if let artist = row.releaseArtist { Text(artist).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

// ADR 0042 item 12: a panel edit puts the cursor at the end on iOS 17.
private struct SearchCursorEnd: UIViewRepresentable {
    let revision: Int

    final class Coordinator {
        var revision = 0
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ view: UIView, context: Context) {
        guard context.coordinator.revision != revision else { return }
        context.coordinator.revision = revision
        DispatchQueue.main.async {
            guard let field = Self.focusedField(in: view.window) else { return }
            let end = field.endOfDocument
            field.selectedTextRange = field.textRange(from: end, to: end)
        }
    }

    private static func focusedField(in view: UIView?) -> UITextField? {
        guard let view else { return nil }
        if let field = view as? UITextField, field.isFirstResponder { return field }
        return view.subviews.lazy.compactMap { focusedField(in: $0) }.first
    }
}

@MainActor
private struct BrowserResultRow: View {
    let row: BrowserSearch.Row

    var body: some View {
        HStack {
            NavigationLink(value: row.route) {
                HStack {
                    BrowserArtwork(url: row.imageURL, color: ColorTokens.entity(row.dot))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title)
                        if let subtitle = row.subtitle {
                            // musicindex ADR 0122 R-CLIENT-3 item 3: a fallback credit has the muted color.
                            Text(subtitle).font(.subheadline)
                                .foregroundStyle(row.subtitleIsFallback ? AnyShapeStyle(Color(token: ColorTokens.textMuted)) : AnyShapeStyle(.secondary))
                        }
                        HStack(spacing: 6) {
                            typeDot
                            if let word = row.typeWord { Text(word).font(.caption).foregroundStyle(.secondary) }
                        }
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

    /// musicindex ADR 0122 R-CLIENT-4 item 4: the dot has the entity color, and a ring for a role that nothing confirms.
    private var typeDot: some View {
        let color = Color(token: ColorTokens.entity(row.dot))
        return Circle()
            .fill(row.hollowDot ? Color.clear : color)
            .overlay { if row.hollowDot { Circle().strokeBorder(color, lineWidth: 1.5) } }
            .frame(width: ColorTokens.typeDotSize, height: ColorTokens.typeDotSize)
            .accessibilityHidden(true)
    }
}
#endif
