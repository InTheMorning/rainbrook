#if os(iOS)
import SwiftUI
import MusicIndexFFI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct SearchFieldPanel: View {
    let text: String
    let options: SearchPlanOptions
    let client: MusicIndexClient
    let apply: (String) -> Void
    let submit: (String) -> Void
    @State private var namedFields: SearchFields?
    @State private var namedRequest: Request?

    private struct Request: Equatable {
        let text: String
        let options: SearchPlanOptions
    }

    private var request: Request { Request(text: text, options: options) }
    private var fields: SearchFields {
        if namedRequest == request, let namedFields { return namedFields }
        return SearchFields(text: text, cursor: text.utf16.count, options: options)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    SearchExamples(examples: SearchFields.examples(options: options), submit: submit)
                } else {
                    let current = fields
                    ForEach(current.rows.map(SearchFieldPanelRow.init)) { item in
                        Button {
                            if let edit = current.apply(row: item.row, to: text) { apply(edit.text) }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title).font(.subheadline.weight(.semibold))
                                if !item.values.isEmpty { Text(item.values).font(.caption).foregroundStyle(.secondary) }
                                if !item.detail.isEmpty { Text(item.detail).font(.caption).foregroundStyle(.secondary) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.accessibilityName)
                    }
                    if let error = current.error {
                        Text(error).font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 8)
                    }
                }
            }
            .padding(.horizontal)
        }
        .frame(maxHeight: 220)
        .background(.regularMaterial)
        .task(id: request) {
            let current = request
            var result = SearchFields(text: text, cursor: text.utf16.count, options: options)
            guard result.error == nil, result.list.names != nil else { return }
            do { try await Task.sleep(for: .milliseconds(500)) }
            catch { return }
            try? await result.readNames(client: client, now: ProcessInfo.processInfo.systemUptime)
            guard !Task.isCancelled, current == request else { return }
            namedFields = result
            namedRequest = current
        }
    }
}

private struct SearchFieldPanelRow: Identifiable {
    let row: SearchFields.Row
    let id: String
    let title: String
    let values: String
    let detail: String

    var accessibilityName: String {
        [title, values, detail].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    init(_ row: SearchFields.Row) {
        self.row = row
        switch row {
        case .field(let field):
            id = "field:\(field.token)"
            title = field.token
            values = field.valuesText
            detail = field.description
        case .value(let token, let value):
            id = "value:\(token):\(value.word)"
            title = value.word
            values = ""
            detail = value.description
        case .name(let name):
            id = "name:\(name)"
            title = name
            values = ""
            detail = ""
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
