#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore
import MusicIndexFFI

/// Adds a station or changes a station. ADR 0054 §The station and §The station list.
@MainActor
struct StationEditorView: View {
    /// The station to change, or nil for a new station.
    private let station: StationRow?
    private let onDelete: () -> Void
    @State private var name: String
    @State private var streamText: String
    @State private var alternateStreamText: String
    @State private var trackInfoText: String
    private enum Field: Hashable {
        case name, stream, alternateStream, trackInfo
    }

    @FocusState private var focusedField: Field?
    @State private var error: String?
    @State private var saving = false
    @Environment(\.dismiss) private var dismiss

    init(station: StationRow?, onDelete: @escaping () -> Void) {
        self.station = station
        self.onDelete = onDelete
        _name = State(initialValue: station?.name ?? "")
        _streamText = State(initialValue: station?.stream ?? "")
        _alternateStreamText = State(initialValue: station?.alternateStream ?? "")
        _trackInfoText = State(initialValue: station?.trackInfo ?? "")
    }

    /// The stream is necessary. Save examines the other rules.
    private var canSave: Bool {
        !streamText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    Section {
                        TextField("Name", text: $name, prompt: Text("Station name"))
                            .focused($focusedField, equals: .name)
                            .id(Field.name)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .stream }
                            .accessibilityIdentifier("stationName")
                    } header: {
                        Text("Name").foregroundStyle(.textMuted)
                    }

                    Section {
                        urlField(appText("Stream"), text: $streamText, prompt: "https://radio.example.org/live", focus: .stream)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .alternateStream }
                            .accessibilityIdentifier("stationStream")
                    } header: {
                        Text("Stream").foregroundStyle(.textMuted)
                    }

                    Section {
                        urlField(appText("Alternate stream"), text: $alternateStreamText, prompt: appText("Optional"), focus: .alternateStream)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .trackInfo }
                            .accessibilityIdentifier("stationAlternateStream")
                    } header: {
                        Text("Alternate stream").foregroundStyle(.textMuted)
                    } footer: {
                        Text("The app plays this stream when the stream fails.").foregroundStyle(.textMuted)
                    }

                    Section {
                        urlField(appText("Live value address"), text: $trackInfoText, prompt: appText("Optional"), focus: .trackInfo)
                            .submitLabel(.done)
                            .onSubmit { focusedField = nil }
                            .accessibilityIdentifier("stationTrackInfo")
                    } header: {
                        Text("Live value address").foregroundStyle(.textMuted)
                    } footer: {
                        Text("Paste the live value address from the stream producer. Leave it empty to use the stream title only.").foregroundStyle(.textMuted)
                    }

                    if let error {
                        Section {
                            Text(error)
                                .foregroundStyle(Color.danger)
                                .accessibilityIdentifier("stationError")
                        }
                    }

                    if station != nil {
                        Section {
                            // With the destructive role, the button has the system red and not the token.
                            Button("Delete Station") {
                                onDelete()
                                dismiss()
                            }
                            .tint(Color.danger)
                            .accessibilityIdentifier("deleteStation")
                        }
                    }
                }
                // A tap on the last field did not keep the field in view. The keyboard moved the page, and the
                // listener had to scroll down (operator report, 2026-12-15). Thus the focused field moves to the
                // middle of the visible area after the keyboard shows, and at each change of the focus.
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                    guard let focusedField else { return }
                    withAnimation { proxy.scrollTo(focusedField, anchor: .center) }
                }
                .onChange(of: focusedField) { _, field in
                    guard let field else { return }
                    withAnimation { proxy.scrollTo(field, anchor: .center) }
                }
            }
            .keyboardDismissal(.screen)
            .navigationTitle(station == nil ? "Add Station" : "Edit Station")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!canSave || saving)
                        .accessibilityIdentifier("saveStation")
                }
            }
        }
    }

    private func urlField(_ label: String, text: Binding<String>, prompt: String, focus: Field) -> some View {
        TextField(label, text: text, prompt: Text(prompt))
            .focused($focusedField, equals: focus)
            .id(focus)
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }

    /// Sends the fields to the crate. An error keeps the editor open.
    private func save() {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            let id = station?.id ?? UUID().uuidString
            let event: StationEvent = station == nil
                ? .addTyped(id: id, name: name, stream: streamText,
                            alternateStream: alternateStreamText, trackInfo: trackInfoText)
                : .updateTyped(id: id, name: name, stream: streamText,
                               alternateStream: alternateStreamText, trackInfo: trackInfoText)
            guard let result = await StationsModel.shared.send(event) else { return }
            if let error = result.error {
                self.error = stationErrorText(error: error, language: appLanguage)
            } else {
                dismiss()
            }
        }
    }
}
#endif
