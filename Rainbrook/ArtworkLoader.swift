#if os(iOS)
import Foundation
import MusicIndexFFI
import ImageIO
import UIKit
import RainbrookCore

/// Downloads and decodes track artwork off the main thread.
/// ADR 0008 §Artwork and ADR 0055 name these rules.
/// ADR 0033 §The shared load: one download for each image, also when the early download and the screen ask together.
actor ArtworkLoader {
    static let shared = ArtworkLoader()

    private let http: URLSessionCoverHTTP
    private let store: CoverStore
    private let loads = CachedLoads<String, UIImage>(capacity: 8)
    private struct ViewKey: Hashable {
        let request: CoverRequest
        let imageCache: String?

        var group: Self {
            Self(request: CoverRequest(cover: request.cover, side: 0), imageCache: nil)
        }
    }

    private let viewLoads: CachedLoads<ViewKey, UIImage>

    private init() {
        let http = URLSessionCoverHTTP()
        self.http = http
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Covers", isDirectory: true)
        store = CoverStore(disk: CoverDiskCache(folder: folder), http: http, isImage: { data in
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
            return CGImageSourceGetType(source) != nil && CGImageSourceGetCount(source) >= 1
        })
        let viewLoads = CachedLoads<ViewKey, UIImage>(
            capacity: .max, costLimit: 64 * 1024 * 1024, stopsWithLastCaller: true,
            groupForKey: { $0.group },
            cost: { image in
                (image.images ?? [image]).reduce(0) { total, frame in
                    total + (frame.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
                }
            }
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
        guard let url = sourceURL(for: artwork, source: source, event: event) else { return nil }
        let key = Self.playbackKey(artwork, url: url, source: source)
        return await loads.value(for: key) { [self] in
            await self.downloadImage(from: url, artwork: artwork)
        }
    }

    /// The player image of `cover` in the memory cache, or nil: the original, else the copy.
    nonisolated func cachedPlaybackImage(for cover: Cover) -> UIImage? {
        let originalKey = Self.playbackKey(.url(url: cover.address), url: cover.url, source: cover.source)
        if let original = loads.cachedValue(for: originalKey) { return original }
        guard let key = copyKey(for: CoverRequest(cover: cover, side: CoverSide.player)),
              let url = key.request.downloadURL(imageCache: key.imageCache) else { return nil }
        return loads.cachedValue(for: Self.playbackCopyKey(url))
    }

    nonisolated func setImageCache(_ base: String?) {
        store.setImageCache(base)
    }

    nonisolated func cachedCover(_ request: CoverRequest) -> UIImage? {
        if let key = copyKey(for: request), let copy = viewLoads.cachedValue(for: key) { return copy }
        return viewLoads.cachedValue(for: ViewKey(request: request, imageCache: nil))
    }

    nonisolated func latestCachedCover(_ cover: Cover) -> UIImage? {
        viewLoads.latestCachedValue(in: ViewKey(request: CoverRequest(cover: cover, side: 0), imageCache: nil))
    }

    func cover(_ request: CoverRequest) async -> UIImage? {
        if let key = copyKey(for: request), let copy = await viewImage(for: key) { return copy }
        guard !Task.isCancelled else { return nil }
        return await viewImage(for: ViewKey(request: request, imageCache: nil))
    }

    func earlyCover(_ request: CoverRequest) async {
        guard !Task.isCancelled, let key = copyKey(for: request),
              viewLoads.cachedValue(for: key) == nil,
              let url = key.request.downloadURL(imageCache: key.imageCache),
              let file = await store.copy(for: key.request, use: .early, matching: url),
              !Task.isCancelled else { return }
        _ = await viewLoads.value(for: key) { [store] in
            await Self.decodeViewFile(file, key: key, url: url, store: store)
        }
    }

    private nonisolated func copyKey(for request: CoverRequest) -> ViewKey? {
        guard let copy = request.copy, let base = store.imageCache else { return nil }
        return ViewKey(request: copy, imageCache: base)
    }

    private func viewImage(for key: ViewKey) async -> UIImage? {
        await viewLoads.value(for: key) { [store] in
            let request = key.request
            guard let url = request.downloadURL(imageCache: key.imageCache) else { return nil }
            let file = if request.kind == .copy {
                await store.copy(for: request, use: .view, matching: url)
            } else {
                await store.file(for: url, use: .view)
            }
            guard let file else { return nil }
            return await Self.decodeViewFile(file, key: key, url: url, store: store)
        }
    }

    private static func decodeViewFile(_ file: CoverFile, key: ViewKey, url: URL, store: CoverStore) async -> UIImage? {
        let image = await decodeCover(file.data, side: key.request.side)
        if image == nil && !Task.isCancelled { await store.remove(file, for: url) }
        return image
    }

    func playbackCopy(for cover: Cover) async -> UIImage? {
        let originalKey = Self.playbackKey(.url(url: cover.address), url: cover.url, source: cover.source)
        guard !Task.isCancelled,
              let key = copyKey(for: CoverRequest(cover: cover, side: CoverSide.player)),
              let url = key.request.downloadURL(imageCache: key.imageCache),
              loads.cachedValue(for: originalKey) == nil,
              await !store.hasPlayerOriginal(at: cover.url),
              loads.cachedValue(for: originalKey) == nil else { return nil }
        return await loads.value(for: Self.playbackCopyKey(url)) { [store] in
            guard let file = await store.copy(for: key.request, use: .playback, matching: url) else { return nil }
            let image = await Self.decodeCover(file.data, side: ArtworkFrames.stillMaximumSide)
            if image == nil && !Task.isCancelled { await store.remove(file, for: url) }
            return image
        }
    }

    /// The key of an image at a URL has the download address. Swift sees two address texts as equal when they differ
    /// only in their Unicode form.
    private static func playbackKey(_ artwork: RelayArtwork, url: URL, source: CoverSource) -> String {
        let artwork = if case .url = artwork { RelayArtwork.url(url: url.absoluteString) } else { artwork }
        return "\(source):\(ArtworkPolicy.cacheKey(for: artwork))"
    }

    private static func playbackCopyKey(_ url: URL) -> String { "copy:\(url.absoluteString)" }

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
              let cgImage = (image.images?.first ?? image).cgImage,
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
    private func downloadImage(from url: URL, artwork: RelayArtwork) async -> UIImage? {
        let clock = ContinuousClock()
        let start = clock.now
        let data: Data
        let cameFromDisk: Bool
        let stored: (file: CoverFile, url: URL)?
        switch artwork {
        case .url:
            guard let file = await store.file(for: url, use: .playback) else {
                await PlaybackDiagnostics.record("Artwork download: failed after \(Self.seconds(clock.now - start))")
                return nil
            }
            stored = (file, url)
            data = file.data
            cameFromDisk = file.cameFromDisk
        case .relay:
            stored = nil
            guard let response = try? await http.get(url, headers: [:], maximumBytes: ArtworkPolicy.maximumBytes(for: artwork),
                                               allowsConstrained: true),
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
        let image = await Self.decodeCover(data, side: ArtworkFrames.stillMaximumSide)
        if image == nil && !Task.isCancelled, let stored { await store.remove(stored.file, for: stored.url) }
        let origin = cameFromDisk ? "Artwork from the phone" : "Artwork download" // Log text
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

    private func sourceURL(for artwork: RelayArtwork, source: CoverSource, event: RelayEvent?) -> URL? {
        switch artwork {
        case .relay(let sha256, _):
            return event.flatMap { relayArtworkUrl(event: $0, sha256: sha256) }.flatMap { URL(string: $0) }
        case .url(let address):
            return source == .relay ? URL(string: address) : Cover(address, source: source)?.url
        }
    }

    // MARK: - Decode

    /// Decodes a cover off the loader actor. Gives nil if the decode fails or the caller stops.
    @concurrent
    nonisolated private static func decodeCover(_ data: Data, side: Int) async -> UIImage? {
        guard !Task.isCancelled,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let frameCount = CGImageSourceGetCount(source)
        guard frameCount > 0 else { return nil }
        if frameCount >= 2 {
            return animatedImage(from: source, frameCount: frameCount, side: side)
        }
        guard let dimensions = frameDimensions(from: source, at: 0) else { return nil }
        let edge = CoverSide.decodedLongestEdge(width: dimensions.width, height: dimensions.height, side: side)
        guard let image = thumbnail(from: source, at: 0, maximumSide: edge), !Task.isCancelled else { return nil }
        return UIImage(cgImage: image)
    }

    /// Makes an animated image from the frames in the plan of `ArtworkFrames`.
    nonisolated private static func animatedImage(from source: CGImageSource, frameCount: Int, side: Int) -> UIImage? {
        var delays: [Double] = []
        var edges: [Int] = []
        var maximumPixels = 0
        for index in 0..<frameCount {
            guard !Task.isCancelled, let dimensions = frameDimensions(from: source, at: index) else { return nil }
            let width = dimensions.width
            let height = dimensions.height
            let edge = min(CoverSide.decodedLongestEdge(width: width, height: height, side: side),
                           ArtworkFrames.animatedMaximumSide)
            let scale = Double(edge) / Double(max(width, height))
            let pixels = Int((Double(width) * scale).rounded(.up) * (Double(height) * scale).rounded(.up))
            maximumPixels = max(maximumPixels, pixels)
            edges.append(edge)
            delays.append(frameDelay(from: source, at: index))
        }

        let plan = ArtworkFrames.plan(delays: delays, framePixels: maximumPixels)
        var frames: [UIImage] = []
        frames.reserveCapacity(plan.count)
        var duration = 0.0
        for kept in plan {
            guard !Task.isCancelled,
                  let image = thumbnail(from: source, at: kept.index, maximumSide: edges[kept.index]) else { return nil }
            frames.append(UIImage(cgImage: image))
            duration += kept.delay
        }
        guard !Task.isCancelled else { return nil }
        return UIImage.animatedImage(with: frames, duration: duration)
    }

    /// Reads the delay of one GIF or WebP frame.
    nonisolated private static func frameDelay(from source: CGImageSource, at index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        if let webp = properties?[kCGImagePropertyWebPDictionary] as? [CFString: Any] {
            let unclamped = (webp[kCGImagePropertyWebPUnclampedDelayTime] as? NSNumber)?.doubleValue
            let clamped = (webp[kCGImagePropertyWebPDelayTime] as? NSNumber)?.doubleValue
            return ArtworkFrames.delay(unclamped: unclamped, clamped: clamped)
        }
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let unclamped = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
        let clamped = (gif?[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue
        return ArtworkFrames.delay(unclamped: unclamped, clamped: clamped)
    }

    nonisolated private static func frameDimensions(from source: CGImageSource, at index: Int)
        -> (width: Int, height: Int)? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
              width > 0, height > 0 else { return nil }
        return (width, height)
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
