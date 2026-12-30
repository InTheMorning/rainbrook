#if os(iOS)
import MusicIndexFFI
import RainbrookCore
import SwiftUI

@MainActor
struct NodeSettingsView: View {
    let model: NodeSettingsModel
    @State private var draft: NodeSettingsDraft
    @FocusState private var focusedField: String?

    init(model: NodeSettingsModel) {
        self.model = model
        _draft = State(initialValue: model.settings)
    }

    var body: some View {
        Form {
            Section {
                addressField(appText("Node address"), text: $draft.address, placeholder: defaultNode(), id: "node-address")
            } footer: {
                Text("The node gives the addresses of the index and the image cache.").foregroundStyle(.textMuted)
            }
            Section {
                addressField(appText("Index"), text: $draft.index, placeholder: model.advertised.index, id: "node-index")
                addressField(appText("Image cache"), text: $draft.imageCache, placeholder: model.advertised.imageCache ?? appText("None"),
                             id: "node-image-cache")
            } header: {
                Text("Overrides").foregroundStyle(.textMuted)
            } footer: {
                Text("Leave a field empty to use the address from the node.").foregroundStyle(.textMuted)
            }
            Section {
                Button(model.isChecking ? "Checking…" : "Save") {
                    focusedField = nil
                    let submitted = draft
                    Task { await model.save(submitted) }
                }
                .accessibilityIdentifier("node-save")
                Button("Reset to musicindex.org") {
                    focusedField = nil
                    draft = NodeSettingsDraft()
                    Task { await model.reset() }
                }
                .accessibilityIdentifier("node-reset")
            } footer: {
                if let result = model.result {
                    Text(result.text)
                        .foregroundStyle(result == .saved ? Color.textMuted : Color.danger)
                        .accessibilityIdentifier("node-result")
                }
            }
        }
        .disabled(model.isChecking)
        .keyboardDismissal()
        .navigationTitle("Node")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func addressField(_ title: String, text: Binding<String>, placeholder: String, id: String) -> some View {
        LabeledContent {
            TextField(title, text: text, prompt: Text(verbatim: placeholder))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .focused($focusedField, equals: id)
                .accessibilityIdentifier(id)
        } label: {
            Text(title)
                .accessibilityHidden(true)
        }
    }
}
#endif
