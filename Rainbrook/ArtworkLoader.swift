#if os(iOS)
import Foundation
import MusicIndexFFI
import ImageIO
import UIKit
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// Downloads and decodes track artwork off the main thread.
/// ADR 0008 §Artwork and ADR 0015 name these rules.
/// ADR 0033 §The shared load: one download for each image, also when the early download and the screen ask together.
actor ArtworkLoader {
    private static let requestTimeout: TimeInterval = 20
    private static let chunkSize = 65_536

    private let session: URLSession
    private let loads: CachedLoads<String, UIImage>

    init(session: URLSession = .shared, capacity: Int = 8) {
        self.session = session
        self.loads = CachedLoads(capacity: capacity)
    }

    /// Gives the decoded image for the track artwork.
    /// The image comes from the cache, from the download that runs for it, or from a new download and decode.
    /// Gives nil when a step fails. A relay artwork needs the event. A URL artwork, for example of a queue item,
    /// needs no event.
    func image(for artwork: RelayArtwork, event: RelayEvent?) async -> UIImage? {
        guard let url = sourceURL(for: artwork, event: event) else { return nil }
        return await loads.value(for: ArtworkPolicy.cacheKey(for: artwork)) { [self] in
            await self.downloadImage(from: url, artwork: artwork)
        }
    }

    func sample(for url: URL) async -> HeaderGlow.Sample? {
        let (stream, continuation) = AsyncStream<HeaderGlow.Sample?>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let load = Task {
            continuation.yield(await self.makeSample(for: url))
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

    private func makeSample(for url: URL) async -> HeaderGlow.Sample? {
        guard let image = await image(for: .url(url: url.absoluteString), event: nil), !Task.isCancelled,
              let cgImage = image.cgImage ?? image.images?.first?.cgImage,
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
        guard let data = await download(from: url, maximumBytes: ArtworkPolicy.maximumBytes(for: artwork)) else {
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
        await PlaybackDiagnostics.record(
            "Artwork download: \(Self.kilobytes(data.count)) in \(Self.seconds(downloaded - start)), "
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

    // MARK: - Download

    /// Reads the response body as a byte stream.
    /// Gives nil when the status is not 200, or when the body has more bytes than the limit.
    /// Each path cancels the data task. A canceled task also cancels the data task.
    private func download(from url: URL, maximumBytes: Int) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = Self.requestTimeout

        guard let (bytes, response) = try? await session.bytes(for: request) else {
            return nil
        }
        let dataTask = bytes.task
        defer { dataTask.cancel() }

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200,
              httpResponse.expectedContentLength <= Int64(maximumBytes) else {
            return nil
        }

        return await withTaskCancellationHandler {
            await readBody(bytes, maximumBytes: maximumBytes)
        } onCancel: {
            dataTask.cancel()
        }
    }

    /// Reads the bytes into a buffer in chunks.
    /// Gives nil when the buffer gets more bytes than the limit, or when the read fails.
    private func readBody(_ bytes: URLSession.AsyncBytes, maximumBytes: Int) async -> Data? {
        var body = Data()
        var chunk: [UInt8] = []
        chunk.reserveCapacity(Self.chunkSize)
        do {
            for try await byte in bytes {
                chunk.append(byte)
                if chunk.count == Self.chunkSize {
                    guard body.count + chunk.count <= maximumBytes, !Task.isCancelled else {
                        return nil
                    }
                    body.append(contentsOf: chunk)
                    chunk.removeAll(keepingCapacity: true)
                }
            }
        } catch {
            return nil
        }
        guard body.count + chunk.count <= maximumBytes, !Task.isCancelled else {
            return nil
        }
        body.append(contentsOf: chunk)
        return body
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
