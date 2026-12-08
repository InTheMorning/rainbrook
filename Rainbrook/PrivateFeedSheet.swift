#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct PrivateFeedSheet: View {
    @EnvironmentObject private var library: LibraryModel
    @Environment(\.dismiss) private var dismiss
    @State private var url = ""
    @State private var operation: Task<Void, Never>?
    @State private var failure: String?
    let added: (ActionMessage?) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField(PrivateFeedText.urlLabel, text: $url)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .keyboardDismissal()
            .navigationTitle(PrivateFeedText.sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { operation?.cancel(); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if operation != nil { ProgressView().accessibilityLabel(PrivateFeedText.add) }
                    else {
                        Button(PrivateFeedText.add, action: add)
                            .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .alert(PrivateFeedText.alertTitle, isPresented: Binding(
                get: { failure != nil }, set: { if !$0 { failure = nil } }
            )) {
                Button("OK", role: .cancel) { failure = nil }
            } message: { Text(failure ?? "") }
        }
        .interactiveDismissDisabled(operation != nil)
        .onDisappear { operation?.cancel() }
    }

    private func add() {
        let address = url.trimmingCharacters(in: .whitespacesAndNewlines)
        operation = Task { @MainActor in
            defer { operation = nil }
            do {
                let message = try await library.addPrivateFeed(url: address)
                try Task.checkCancellation()
                added(message)
                dismiss()
            } catch {
                guard !Task.isCancelled else { return }
                failure = (error as? PrivateFeedFetchError)?.text ?? library.error ?? PrivateFeedText.network
            }
        }
    }
}
#endif
