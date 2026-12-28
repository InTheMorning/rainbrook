#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The live row of a release page or a show page (musicindex ADR 0140 R-LIVEROW-1).
struct FeedLiveRowView: View {
    let live: FeedLiveRow
    let feedGuid: String
    let group: MediumGroup
    let feedTitle: String
    let imageUrl: String?
    let isExplicit: Bool
    let player: RadioPlayer

    @State private var playing: PlayingStream?

    var body: some View {
        let playing = playing.flatMap { $0.plays(live, feedGuid: feedGuid) ? $0 : nil }
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                label(isPlaying: playing != nil).font(.subheadline)
                Text(live.title).fontWeight(.medium).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let playing {
                RoundLiveButton(control: playing.control, title: live.title) { player.pause() }
            } else if let item = live.playItem(feedGuid: feedGuid, group: group, feedTitle: feedTitle, imageUrl: imageUrl,
                                               isExplicit: isExplicit) {
                RoundLiveButton(control: .play, title: live.title) { player.playLiveItem(item) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .onReceive(player.playingStream) { self.playing = $0 }
    }

    @ViewBuilder
    private func label(isPlaying: Bool) -> some View {
        if isPlaying {
            HStack(spacing: 6) {
                NowPlayingBars().accessibilityHidden(true)
                Text("Playing")
            }
            .foregroundStyle(Color.accentColor)
        } else if case .next(let start) = live.state {
            TimelineView(.everyMinute) { context in
                Text(stationNextText(start: liveStartTime(start: start, now: context.date), language: appLanguage))
            }
            .foregroundStyle(.secondary)
        } else {
            LiveDot()
        }
    }
}

/// The filled round button of a live item (musicindex ADR 0140 R-LIVETAB-5 item 7).
struct RoundLiveButton: View {
    let control: MainControl
    let title: String
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var size = 32.0

    var body: some View {
        Button(action: action) {
            Image(systemName: control.plainSymbol)
                .font(.system(size: size * 0.45))
                .foregroundStyle(Color.onAccent)
                .frame(width: size, height: size)
                .background(Color.accentColor, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: "\(control.spokenName), \(title)"))
    }
}
#endif
