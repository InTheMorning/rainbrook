#if os(iOS)
import Foundation
import MusicIndexFFI
import ImageIO
import UIKit
import RainbrookCore

/// Downloads and decodes track artwork off the main thread.
/// ADR 0008 §Artwork and ADR 0015 name these rules.
/// ADR 0033 §The shared load: one download for each image, also when the early download and the screen ask together.
actor ArtworkLoader {
    static let shared = ArtworkLoader()

    private let http: URLSessionCoverHTTP
    private let store: CoverStore
    private let loads = CachedLoads<String, UIImage>(capacity: 8)
    private let viewLoads: CachedLoads<CoverRequest, UIImage>

    private init() {
        let http = URLSessionCoverHTTP()
        self.http = http
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Covers", isDirectory: true)
        store = CoverStore(disk: CoverDiskCache(folder: folder), http: http, isImage: { data in
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
            return CGImageSourceGetType(source) != nil && CGImageSourceGetCount(source) >= 1
        })
        let viewLoads = CachedLoads<CoverRequest, UIImage>(
            capacity: .max, costLimit: 64 * 1024 * 1024, stopsWithLastCaller: true,
            cost: { image in image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0 }
        )
        self.viewLoads = viewLoads
        // The shared loader and this observer have the lifetime of the app.
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil
        ) { _ in
            Task { await viewLoads.removeAll() }
        }
    }

    func playbackImage(for artwork: RelayArtwork, source: CoverSource, event: RelayEvent?) async -> UIImage? {
        guard let url = sourceURL(for: artwork, event: event) else { return nil }
        let key = "\(source):\(ArtworkPolicy.cacheKey(for: artwork))"
        return await loads.value(for: key) { [self] in
            await self.downloadImage(from: url, artwork: artwork, source: source)
        }
    }

    func cover(_ request: CoverRequest) async -> UIImage? {
        await viewLoads.value(for: request) { [store] in
            guard let file = await store.file(for: request.downloadURL, use: .view) else { return nil }
            let image = await Self.decodeCover(file.data, side: request.side)
            if image == nil && !Task.isCancelled { await store.remove(file, for: request.downloadURL) }
            return image
        }
    }

    nonisolated private static func decodeCover(_ data: Data, side: Int) async -> UIImage? {
        guard !Task.isCancelled,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) >= 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue else { return nil }
        let edge = CoverSide.decodedLongestEdge(width: width, height: height, side: side)
        guard let image = thumbnail(from: source, at: 0, maximumSide: edge), !Task.isCancelled else { return nil }
        return UIImage(cgImage: image)
    }

    func sample(for cover: Cover) async -> HeaderGlow.Sample? {
        let (stream, continuation) = AsyncStream<HeaderGlow.Sample?>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let load = Task {
            continuation.yield(await self.makeSample(for: cover))
            continuation.finish()
        }
        let timeout = Task {
            try? await Task.sleep(for: .milliseconds(ColorTokens.glowSampleTimeoutMilliseconds))
            guard !Task.isCancelled else { return }
            continuation.yield(nil)
            continuation.finish()
        }
        defer {
            load.cancel()
            timeout.cancel()
            continuation.finish()
        }
        for await sample in stream { return sample }
        return nil
    }

    private func makeSample(for cover: Cover) async -> HeaderGlow.Sample? {
        guard let image = await self.cover(CoverRequest(cover: cover, side: CoverSide.glow)), !Task.isCancelled,
              let cgImage = image.cgImage,
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let size = ColorTokens.glowSamplePixels
        var rgba = [UInt8](repeating: 0, count: size * size * 4)
        let rendered = rgba.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: size, height: size,
                                          bitsPerComponent: 8, bytesPerRow: size * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        return rendered ? HeaderGlow.sample(rgba: rgba) : nil
    }

    /// Downloads, examines and decodes one image. Gives nil when a step fails.
    private func downloadImage(from url: URL, artwork: RelayArtwork, source: CoverSource) async -> UIImage? {
        let clock = ContinuousClock()
        let start = clock.now
        let data: Data
        let cameFromDisk: Bool
        let stored: (file: CoverFile, url: URL)?
        switch artwork {
        case .url:
            guard let cover = Cover(url, source: source) else { return nil }
            let request = CoverRequest(cover: cover, side: CoverSide.player)
            guard let file = await store.file(for: request.downloadURL, use: .playback) else {
                await PlaybackDiagnostics.record("Artwork download: failed after \(Self.seconds(clock.now - start))")
                return nil
            }
            stored = (file, request.downloadURL)
            data = file.data
            cameFromDisk = file.cameFromDisk
        case .relay:
            stored = nil
            guard let response = try? await http.get(url, headers: [:], maximumBytes: ArtworkPolicy.maximumBytes(for: artwork)),
                  response.status == 200 else {
                await PlaybackDiagnostics.record("Artwork download: failed after \(Self.seconds(clock.now - start))")
                return nil
            }
            data = response.body
            cameFromDisk = false
        }
        guard !Task.isCancelled else {
            await PlaybackDiagnostics.record("Artwork download: failed after \(Self.seconds(clock.now - start))")
            return nil
        }
        let downloaded = clock.now
        guard ArtworkPolicy.accepts(data, for: artwork) else {
            await PlaybackDiagnostics.record("Artwork download: \(Self.kilobytes(data.count)), type not accepted")
            return nil
        }
        // The decode runs off this actor, so a large animated image does not hold the next load.
        let image = await Self.decode(data)
        if image == nil && !Task.isCancelled, let stored { await store.remove(stored.file, for: stored.url) }
        let origin = cameFromDisk ? "Artwork from the phone" : "Artwork download"
        let transfer = cameFromDisk ? "" : " in \(Self.seconds(downloaded - start))"
        await PlaybackDiagnostics.record(
            "\(origin): \(Self.kilobytes(data.count))\(transfer), "
                + "decode \(image == nil ? "failed" : "ok") in \(Self.seconds(clock.now - downloaded))"
        )
        return image
    }

    /// The log text of a duration, for example "2.4 s".
    private static func seconds(_ duration: Duration) -> String {
        let value = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        return String(format: "%.1f s", value)
    }

    /// The log text of a byte count, for example "18432 KB".
    private static func kilobytes(_ count: Int) -> String {
        "\((count + 1023) / 1024) KB"
    }

    private func sourceURL(for artwork: RelayArtwork, event: RelayEvent?) -> URL? {
        switch artwork {
        case .relay(let sha256, _):
            return event.flatMap { relayArtworkUrl(event: $0, sha256: sha256) }.flatMap { URL(string: $0) }
        case .url(let url):
            return URL(string: url)
        }
    }

    // MARK: - Decode

    /// Decodes the data with ImageIO into a smaller image.
    /// A GIF with two or more frames gives an animated image. When the animated decode fails, the first frame gives
    /// a still image. Gives nil when a step fails, or when the caller is canceled.
    /// The function is nonisolated and async, so it runs off the actor of the loader.
    nonisolated private static func decode(_ data: Data) async -> UIImage? {
        guard let format = ArtworkPolicy.format(of: data),
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let frameCount = CGImageSourceGetCount(source)
        guard frameCount >= 1 else {
            return nil
        }
        if format == .gif && frameCount >= 2, let animated = animatedImage(from: source, frameCount: frameCount) {
            return animated
        }
        guard !Task.isCancelled, let cgImage = thumbnail(from: source, at: 0, maximumSide: ArtworkFrames.stillMaximumSide) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    /// Makes an animated image from the frames in the plan of `ArtworkFrames`.
    /// Gives nil when a frame fails, or when the caller is canceled.
    nonisolated private static func animatedImage(from source: CGImageSource, frameCount: Int) -> UIImage? {
        let delays = (0..<frameCount).map { frameDelay(from: source, at: $0) }
        guard let framePixels = reducedFramePixels(from: source) else {
            return nil
        }

        let plan = ArtworkFrames.plan(delays: delays, framePixels: framePixels)
        var frames: [UIImage] = []
        frames.reserveCapacity(plan.count)
        var duration = 0.0
        for kept in plan {
            guard !Task.isCancelled, let cgImage = thumbnail(from: source, at: kept.index, maximumSide: ArtworkFrames.animatedMaximumSide) else {
                return nil
            }
            frames.append(UIImage(cgImage: cgImage))
            duration += kept.delay
        }
        guard !frames.isEmpty else {
            return nil
        }
        return UIImage.animatedImage(with: frames, duration: duration)
    }

    /// Reads the delay of one GIF frame through `ArtworkFrames.delay`.
    nonisolated private static func frameDelay(from source: CGImageSource, at index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let unclamped = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
        let clamped = (gif?[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue
        return ArtworkFrames.delay(unclamped: unclamped, clamped: clamped)
    }

    /// Gives the pixel count of one reduced frame.
    /// The app makes the dimensions of frame 0 smaller until the longest side is a maximum of `animatedMaximumSide`.
    nonisolated private static func reducedFramePixels(from source: CGImageSource) -> Int? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0 else {
            return nil
        }
        let scale = min(1, Double(ArtworkFrames.animatedMaximumSide) / max(width, height))
        let reducedWidth = (width * scale).rounded(.up)
        let reducedHeight = (height * scale).rounded(.up)
        return Int(reducedWidth * reducedHeight)
    }

    /// Makes a decoded thumbnail of one frame, with a maximum side in pixels.
    nonisolated private static func thumbnail(from source: CGImageSource, at index: Int, maximumSide: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumSide,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
    }
}
#endif
