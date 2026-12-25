#if os(iOS)
import RainbrookCore
import SwiftUI

/// ADR 0035 §The songs of an episode items 13 and 14: the song list in a sheet of the player.
@MainActor
struct EpisodeSongSheet: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let songs = player.songList
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    ForEach(songs.rows) { row in
                        EpisodeSongRowView(row: row, isCurrent: isCurrent(row, in: songs)) {
                            player.seekTrack(to: row.start)
                        }
                        .earlyCoverRow(row.id)
                    }
                }
                .listStyle(.plain)
                .earlyCoverList(EarlyCoverRow.rows(songs.rows, id: \.id, cover: \.cover))
                .onAppear {
                    if let index = songs.currentIndex { proxy.scrollTo(songs.rows[index].id, anchor: .center) }
                }
            }
            .navigationTitle("Songs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
        .presentationDetents([.medium, .large])
        // An episode that ends removes its songs.
        .onChange(of: songs.rows.isEmpty, initial: true) { _, isEmpty in
            if isEmpty { dismiss() }
        }
    }

    private func isCurrent(_ row: EpisodeSongList.Row, in songs: EpisodeSongList) -> Bool {
        songs.currentIndex.map { songs.rows[$0].id == row.id } ?? false
    }
}

private struct EpisodeSongRowView: View {
    let row: EpisodeSongList.Row
    let isCurrent: Bool
    let play: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At an accessibility text size, the row shows its complete text on as many lines as it needs.
    private var wrapsText: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        Button(action: play) {
            HStack {
                BrowserArtwork(cover: row.cover, color: ColorTokens.track)
                    .overlay { if isCurrent { ArtworkBars() } }
                VStack(alignment: .leading, spacing: 4) {
                    if let title = row.title {
                        Text(title)
                            .fontWeight(isCurrent ? .semibold : .regular)
                            .foregroundStyle(row.isTitleMuted ? AnyShapeStyle(Color(token: ColorTokens.textMuted)) : AnyShapeStyle(.primary))
                            .lineLimit(wrapsText ? nil : 1)
                    }
                    if let artist = row.artist {
                        Text(artist).font(.caption).foregroundStyle(.secondary).lineLimit(wrapsText ? nil : 1)
                    }
                    if wrapsText { time }
                }
                Spacer(minLength: 0)
                if !wrapsText { time }
            }
            .frame(minHeight: ItemRow.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([row.title, row.artist, row.spokenTime].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private var time: some View {
        Text(row.time).font(.caption).monospacedDigit().foregroundStyle(.secondary)
    }
}
#endif
