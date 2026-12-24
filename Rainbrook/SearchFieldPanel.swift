#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct SearchFieldPanel: View {
    let text: String
    let options: SearchPlanOptions
    let client: MusicIndexClient
    let apply: (SearchFields.Edit) -> Void
    @EnvironmentObject private var library: LibraryModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var runner: ListRunner<ArtistNamesList>?
    /// The names list of `runner`.
    @State private var runnerList: SearchNameList?
    @State private var namesView: ArtistNamesView?
    @State private var namedRequest: Request?
    @State private var contentHeight: CGFloat = 0

    private struct NameRequest: Equatable {
        let request: Request
        let runnerList: SearchNameList?
    }

    private struct Request: Equatable {
        let text: String
        let options: SearchPlanOptions
    }

    private var request: Request { Request(text: text, options: options) }
    private var fields: SearchFields {
        var result = SearchFields(text: text, cursor: text.utf16.count, options: options)
        result.setNames(library: library.fieldNames(for: result),
                        node: namedRequest == request ? namesView?.rows ?? [] : [])
        return result
    }

    private var nameList: SearchNameList? {
        SearchFields(text: text, cursor: text.utf16.count, options: options).nameList
    }

    var body: some View {
        let current = fields
        let namesLine = FilterStateText.artistNamesLine(
            namesView?.filter, isCurrentRequest: namedRequest == request, fields: current
        )
        let namesFailure = FilterStateText.namesFailureLine(
            namesView?.state, isCurrentRequest: namedRequest == request, fields: current
        )
        // The view stays when it has no content, because its tasks get the artist names.
        let hasContent = current.panelHasContent(namesLine: namesLine, namesFailure: namesFailure)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let line = namesLine {
                    Text(line).font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(current.rows.map(SearchFieldPanelRow.init)) { item in
                    Button {
                        if let edit = current.edit(for: item.row, text: text, cursor: text.utf16.count) { apply(edit) }
                    } label: {
                        SearchFieldPanelLabel(item: item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.accessibilityName)
                }
                if let namesFailure {
                    Text(namesFailure).font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 8)
                }
                if let error = current.error {
                    Text(error).font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .frame(maxWidth: .infinity, maxHeight: hasContent ? min(contentHeight, 220) : 0)
        // The scroll view also draws its rows in the safe area below the panel, on top of the results.
        .clipped()
        .background { if hasContent { Rectangle().fill(.regularMaterial) } }
        .accessibilityHidden(!hasContent)
        .task(id: nameList) {
            let wanted = nameList
            if runnerList != wanted {
                let old = runner
                runner = nil
                runnerList = nil
                namesView = nil
                await old?.stop()
            }
            guard let wanted, !Task.isCancelled else { return }
            let current = runner ?? ListRunner(list: wanted.list(baseUrl: client.base.absoluteString), http: client.http)
            await current.bindFilter(SavedCatalogFilter.shared)
            guard !Task.isCancelled else { return }
            runner = current
            runnerList = wanted
            await current.sendState(of: .shared)
            for await view in await current.views {
                guard !Task.isCancelled else { break }
                namesView = view
            }
        }
        .task(id: NameRequest(request: request, runnerList: runnerList)) {
            guard let runner, let runnerList else { return }
            let result = SearchFields(text: text, cursor: text.utf16.count, options: options)
            let current = request
            namesView = nil
            namedRequest = nil
            await runner.send(.closed)
            guard result.nameList == runnerList, let names = result.list.names else { return }
            do { try await Task.sleep(for: .milliseconds(500)) }
            catch { return }
            // Each request examines the options, because a node can lose the capability while the panel shows.
            if runnerList == .hosts {
                let nodeOptions = await client.readNodeOptions(now: ProcessInfo.processInfo.systemUptime)
                guard runnerList.isAvailable(nodeOptions) else { return }
            }
            guard !Task.isCancelled, current == request else { return }
            namedRequest = current
            await runner.send(.open(prefix: names.prefix))
        }
        .onDisappear { Task { await runner?.send(.closed) } }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            Task {
                if newPhase == .active { await runner?.send(.appResumed(nowMs: SearchListRunner.nowMs())) }
                else if oldPhase == .active { await runner?.send(.appPaused) }
            }
        }
    }
}

/// musicindex ADR 0118 R-QUERY-7 item 7: a row is one line, and a text that does not fit ends with an ellipsis.
private struct SearchFieldPanelLabel: View {
    let item: SearchFieldPanelRow

    var body: some View {
        // A long name gets the ellipsis before its source, because each name row states its source (ADR 0042 item 11).
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            ExplicitTitle(title: Text(item.title).font(.subheadline.weight(.semibold)), isExplicit: item.isExplicit)
                .layoutPriority(item.isName ? 0 : 1)
            item.secondaryText
                .font(.caption)
                .layoutPriority(item.isName ? 1 : 0)
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct SearchFieldPanelRow: Identifiable {
    let row: SearchFields.Row
    let id: String
    let title: String
    let values: String
    let detail: String
    var example = ""
    var exampleIsPlaceholder = false

    /// musicindex ADR 0118 R-QUERY-11 item 2: an example with a placeholder has the muted text color.
    var secondaryText: Text {
        guard case .field = row else { return Text(detail).foregroundStyle(.secondary) }
        let line = Text(values).foregroundStyle(.secondary)
        guard !example.isEmpty else { return line }
        let style = exampleIsPlaceholder ? AnyShapeStyle(Color(token: ColorTokens.textMuted)) : AnyShapeStyle(.secondary)
        return line + Text(" · ").foregroundStyle(.secondary) + Text(verbatim: example).foregroundStyle(style)
    }

    var isExplicit: Bool {
        if case .name(let name) = row { name.isExplicit } else { false }
    }

    var isName: Bool {
        if case .name = row { true } else { false }
    }

    /// VoiceOver also reads the description of a field, which the row does not show.
    var accessibilityName: String {
        [title, isExplicit ? appText("Explicit") : "", values, example, detail].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    init(_ row: SearchFields.Row) {
        self.row = row
        switch row {
        case .field(let field):
            id = "field:\(field.token)"
            title = field.token
            values = field.valuesText
            detail = field.description
            example = field.example
            exampleIsPlaceholder = field.placeholder != nil
        case .value(let token, let value):
            id = "value:\(token):\(value.word)"
            title = value.word
            values = ""
            detail = value.description
        case .name(let name):
            id = "name:\(name.id)"
            title = name.name
            values = ""
            detail = name.source.text
        }
    }
}

struct SearchExamples: View {
    let examples: [String]
    let submit: (String) -> Void

    var body: some View {
        Section {
            ForEach(examples, id: \.self) { example in
                Button { submit(example) } label: {
                    Text(example)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("Examples").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        }
    }
}
#endif
