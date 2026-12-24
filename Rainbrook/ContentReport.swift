#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

/// musicindex ADR 0164 R-EXPLICIT-6: opens the email app with the message of the crate. With no email app, a sheet shows
/// the address and the text.
@MainActor
struct ContentReport: DynamicProperty {
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var undoCenter: UndoCenter
    @State private var draft: ReportDraft?

    func open(_ subject: ReportSubject) {
        guard let message = reportMessage(subject: subject, appVersion: AppBuildValues.current.version ?? "",
                                          language: appLanguage),
              let url = reportMailURL(address: AboutLinks.reportAddress, message: message) else { return }
        undoCenter.action()
        openURL(url) { accepted in
            if !accepted { draft = ReportDraft(message: message) }
        }
    }

    var presentation: Binding<ReportDraft?> { $draft }
}

struct ReportMenuLabel: View {
    var body: some View {
        Label(reportLabel(language: appLanguage), systemImage: SlideGlyph.forAction(.report).symbol)
    }
}

struct ReportDraft: Identifiable {
    let id = UUID()
    let message: ReportMessage

    var copyText: String {
        [AboutLinks.reportAddress, message.subject, "", message.text].joined(separator: "\n")
    }
}

private struct ReportCopySheet: View {
    @Environment(\.dismiss) private var dismiss
    let draft: ReportDraft

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(verbatim: draft.copyText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle(reportLabel(language: appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Copy") { UIPasteboard.general.string = draft.copyText }
                }
            }
        }
    }
}

extension View {
    @MainActor func contentReportSheet(_ report: ContentReport) -> some View {
        sheet(item: report.presentation) { ReportCopySheet(draft: $0) }
    }
}
#endif
