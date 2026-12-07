#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

struct ListControls: View {
    let list: ListID
    @Binding var sort: ListSort
    @Binding var view: ListView

    var body: some View {
        HStack(spacing: 0) {
            Menu {
                ForEach(list.sorts, id: \.self) { value in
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
            ForEach(ListView.allCases, id: \.self) { value in
                Button { view = value } label: {
                    Image(systemName: value == .rows ? "list.bullet" : "square.grid.2x2")
                        .frame(width: 44, height: 44)
                        .background(view == value ? Color(token: ColorTokens.accentTint) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                }
                .accessibilityLabel(value == .rows ? "Rows" : "Tiles")
                .accessibilityAddTraits(view == value ? .isSelected : [])
            }
        }
    }
}

struct LibraryListSections<Row: ListSortable & Identifiable & Sendable, Content: View>: View where Row.ID == String {
    let rows: [Row]
    let sort: ListSort
    let view: ListView
    var keepsOrder = false
    var heading: String?
    var intro: String?
    var trailingIDs: Set<String> = []
    var before: [Row] = []
    var message: ActionMessage?
    var undo: ((ActionMessage) -> Void)?
    @ViewBuilder let content: (Row) -> Content

    var body: some View {
        if let heading {
            Section {
                if let intro { Text(intro).font(.subheadline).foregroundStyle(.secondary) }
            } header: { Text(heading) }
        }
        ForEach(sections, id: \.key) { section in
            Section {
                if view == .tiles {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 16) {
                        ForEach(section.rows) { row in actionContent(row.action) }
                    }
                } else {
                    ForEach(section.rows) { row in actionContent(row.action) }
                }
            } header: {
                if !section.letter.isEmpty { Text(section.letter) }
            }
        }
    }

    private var sections: [(key: String, letter: String, rows: [SortableActionRow<Row>])] {
        let rows = actionRows.filter { !trailingIDs.contains($0.id) }
        let trailing = actionRows.filter { trailingIDs.contains($0.id) }
        let letters = keepsOrder ? [(letter: "", rows: rows)] : ListOrder.letterSections(rows, by: sort)
        var sections = letters.filter { !$0.rows.isEmpty }.map { (key: $0.letter, letter: $0.letter, rows: $0.rows) }
        if !trailing.isEmpty { sections.append((key: "trailing", letter: "", rows: trailing)) }
        return sections
    }

    private var actionRows: [SortableActionRow<Row>] {
        ActionRows.rows(before: before, after: rows, message: message).map { SortableActionRow(action: $0) }
    }

    @ViewBuilder
    private func actionContent(_ action: ActionRow<Row>) -> some View {
        switch action {
        case .row(let row): content(row)
        case .message(let message, _):
            ActionMessageRow(text: message.text) { undo?(message) }
        }
    }
}

private struct SortableActionRow<Row: ListSortable & Identifiable & Sendable>: ListSortable, Identifiable
where Row.ID == String {
    let action: ActionRow<Row>
    var id: String { action.id }
    private var row: Row {
        switch action {
        case .row(let row), .message(_, let row): row
        }
    }
    var sortName: String { row.sortName }
    var sortDate: Date? { row.sortDate }
}

struct LibraryItemLabel: View {
    let title: String
    let subtitle: String
    let artworkURL: URL?
    let typeWord: String
    let color: ColorTokens.Pair
    let date: Date?
    let view: ListView
    var showsTypeDotInRows = false
    var hollowDot = false
    var inLibrary = false
    var duration: Int?
    var downloadState: DownloadDisplay?

    var body: some View {
        if view == .tiles {
            VStack(alignment: .leading, spacing: 6) {
                BrowserArtwork(url: artworkURL, color: color, size: nil).aspectRatio(1, contentMode: .fit)
                Text(title).font(.headline).lineLimit(2)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                HStack {
                    typeDot
                    Text(typeWord)
                    if inLibrary { InLibraryIcon() }
                    if let downloadState { DownloadStateIcon(state: downloadState) }
                }
                .font(.caption)
                if let date { Text(date, format: .dateTime.year().month().day()).font(.caption).foregroundStyle(.secondary) }
                if let duration { Text(PlayTimeText.text(seconds: Double(duration))).font(.caption).monospacedDigit() }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        } else {
            HStack {
                BrowserArtwork(url: artworkURL, color: color)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                    HStack {
                        if showsTypeDotInRows { typeDot }
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if inLibrary { InLibraryIcon() }
                if let downloadState { DownloadStateIcon(state: downloadState) }
                if let duration { Text(PlayTimeText.text(seconds: Double(duration))).font(.caption).monospacedDigit() }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }

    private var typeDot: some View {
        Circle()
            .fill(hollowDot ? Color.clear : Color(token: color))
            .overlay { if hollowDot { Circle().strokeBorder(Color(token: color), lineWidth: 1.5) } }
            .frame(width: ColorTokens.typeDotSize, height: ColorTokens.typeDotSize)
            .accessibilityHidden(true)
    }
}

struct DownloadStateIcon: View {
    let state: DownloadDisplay

    var body: some View {
        Image(systemName: state.symbol).accessibilityLabel(state.word)
    }
}

extension DownloadDisplay {
    var symbol: String {
        switch self {
        case .downloading: "arrow.down.circle"
        case .downloaded: "arrow.down.circle.fill"
        case .partly: "circle.lefthalf.filled"
        case .failed: "exclamationmark.circle"
        }
    }
}

struct InLibraryIcon: View {
    var body: some View {
        Image(systemName: "checkmark.circle.fill").accessibilityLabel("In Library")
    }
}

struct FollowListRow: View {
    let row: LibraryLists.FollowRow
    let view: ListView

    var body: some View {
        NavigationLink(value: row.route) {
            LibraryItemLabel(
                title: row.title, subtitle: row.detail(), artworkURL: row.artworkURL,
                typeWord: row.curator?.label.text ?? (row.follow.kind == .curator ? "Curator" : row.follow.kind == .playlist ? "Playlist" : "Artist"),
                color: row.entityColor,
                date: nil, view: view, showsTypeDotInRows: row.curator != nil,
                hollowDot: row.curator != nil && row.curator?.label.role == nil
            )
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
        .accessibilityLabel("\(row.title), \(row.detail())")
    }
}
#endif
