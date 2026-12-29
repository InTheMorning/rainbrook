#if os(iOS)
import AVFoundation
import MusicIndexFFI
import SwiftUI
import RainbrookCore

enum MoodbarSource: Hashable, Sendable {
    case file(URL, source: URL)
    case cached(URL)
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

    /// Shows the colors of the source until the task ends or is canceled.
    func show(_ source: MoodbarSource?) async {
        guard !Task.isCancelled else { return }
        images = nil
        guard let source else {
            PlaybackDiagnostics.record("Moodbar: no source")
            return
        }
        switch source {
        case .file(let file, let url):
            PlaybackDiagnostics.record("Moodbar: reads the downloaded file")
            let video = try? await AVURLAsset(url: file).loadTracks(withMediaType: .video)
            guard video?.isEmpty != false, !Task.isCancelled else { return }
            await MoodbarCalculation.start(file: file, source: url, records: .standard) { colors in
                await self.set(MoodbarImages(colors))
            }
        case .cached(let url):
            PlaybackDiagnostics.record("Moodbar: reads the audio cache")
            await Self.showCached(url, cache: AudioCachePlayback.shared.cache) { colors in
                await self.set(MoodbarImages(colors))
            }
        }
    }

    @concurrent
    private nonisolated static func showCached(_ url: URL, cache: AudioCache,
                                   show: @Sendable (MoodbarColors) async -> Void) async {
        var previous: AudioCache.Snapshot?
        var calculation: MoodbarCalculation?
        while !Task.isCancelled {
            let snapshot = cache.snapshot(of: url)
            if let snapshot, snapshot != previous {
                if snapshot.generation != previous?.generation || snapshot.length != previous?.length {
                    let generation = snapshot.generation
                    calculation = MoodbarCalculation(source: url, length: UInt64(snapshot.length), records: .standard) {
                        try cache.read(url, generation: generation, range: Int($0.lowerBound)..<Int($0.upperBound))
                    }
                }
                let loaded = snapshot.loaded.map { UInt64($0.lowerBound)..<UInt64($0.upperBound) }
                if await calculation?.calculate(loaded: loaded, show: show) == false {
                    calculation = nil
                    await PlaybackDiagnostics.record("Moodbar: the crate cannot read the file")
                }
                if snapshot.isComplete, cache.snapshot(of: url) == snapshot { return }
            } else if snapshot == nil, previous != nil {
                calculation = nil
                await show(MoodbarColors(parts: []))
            }
            previous = snapshot
            try? await Task.sleep(for: .seconds(1))
        }
    }

    /// A canceled task must not change the colors of the next track.
    private func set(_ images: MoodbarImages?) {
        guard !Task.isCancelled else { return }
        if self.images == nil, images != nil { PlaybackDiagnostics.record("Moodbar: the first colors show") }
        self.images = images
    }
}
#endif
