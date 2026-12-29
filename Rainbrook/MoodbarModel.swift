#if os(iOS)
import AVFoundation
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// The downloaded file that a moodbar shows, with the source URL of its record.
struct MoodbarFile: Hashable {
    let file: URL
    let source: URL
}

extension RadioPlayer {
    /// musicindex ADR 0176 R-AUDIOCACHE-3 item 2: the file of the current track. Nil while the track plays from the
    /// network, because that audio can differ from the file.
    var moodbarFile: MoodbarFile? {
        guard PlayerLayout.SeekSlot(source: transport) == .track, let item = queueView.current,
              let source = URL(string: item.audioUrl) else { return nil }
        let file: URL
        if let current = videoPlayer?.currentItem {
            // The player can still have the item of the track before.
            guard let url = (current.asset as? AVURLAsset)?.url, url.isFileURL,
                  downloadTrackGuid(fileName: url.lastPathComponent) == item.trackGuid else { return nil }
            file = url
        } else {
            guard DownloadModel.shared.playsFromFile(item.trackGuid),
                  let url = DownloadStore.standard.file(trackGuid: item.trackGuid) else { return nil }
            file = url
        }
        return MoodbarFile(file: file, source: source)
    }
}

/// The colors of the current track as images with a height of one pixel.
struct MoodbarImages: @unchecked Sendable {
    /// The full track with at most `barColumns` pixels.
    let bar: CGImage
    /// One pixel for each step.
    let steps: CGImage
    var seconds: Double { Double(steps.width) * MoodbarColors.stepSeconds }
    /// The narrowest bar has more pixels than this. Thus the screen shows each column, and no step is lost.
    private static let barColumns = 640

    init?(_ colors: MoodbarColors) {
        guard let bar = Self.image(colors.columns(maximum: Self.barColumns)), let steps = Self.image(colors.rgba) else {
            return nil
        }
        self.bar = bar
        self.steps = steps
    }

    private static func image(_ rgba: [UInt8]) -> CGImage? {
        guard !rgba.isEmpty, let data = CGDataProvider(data: Data(rgba) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        // The color of a step with zero alpha is zero, so the bytes are also correct as premultiplied bytes.
        return CGImage(width: rgba.count / 4, height: 1, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: rgba.count,
                       space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// musicindex ADR 0176 R-MOODBAR-1: the colors of the seek bar and of its lens. Nil images give the gray bar.
@MainActor @Observable
final class MoodbarModel {
    private(set) var images: MoodbarImages?

    /// Shows the colors of `file` until the task ends or is canceled.
    func show(_ file: MoodbarFile?) async {
        images = nil
        guard let file else { return }
        // R-MOODBAR-3 item 4: a video source keeps the plain bar.
        let video = try? await AVURLAsset(url: file.file).loadTracks(withMediaType: .video)
        guard video?.isEmpty != false, !Task.isCancelled else { return }
        await MoodbarCalculation.start(file: file.file, source: file.source, records: .standard) { colors in
            await self.set(MoodbarImages(colors))
        }
    }

    /// A canceled task must not change the colors of the next track.
    private func set(_ images: MoodbarImages?) {
        if !Task.isCancelled { self.images = images }
    }
}
#endif
