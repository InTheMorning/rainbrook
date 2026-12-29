# Audio cache task 001: The byte cache in Core

- Decision: musicindex ADR 0176 R-AUDIOCACHE-1, R-AUDIOCACHE-2 and R-AUDIOCACHE-4.
- Correction, 2026-12-29: rule 7 accepts a full file with 200. RFC 9110 permits this answer to a range request.
  Cloudflare gives it for a range that covers the full file, so tracks of `music.hostmyownmusic.com` had no colors.
- Owner of the design: this file and Rainbrook ADR 0034 §The preload of the next item.

## Goal

`Rainbrook/Core/` holds the audio cache with no Apple framework. Host tests on Linux prove its rules with a test
transport that records each request.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Stable file name of a URL | reuse | Rainbrook/Core/CoverDiskCache.swift | `CoverDiskCache.key(_:)` gives the name of the entry folder. |
| Disk cache with a limit | new | | Searched Rainbrook/Core/CoverDiskCache.swift and ../../musicindex-lib: `CoverDiskCache` holds only full files in one write. It cannot hold parts, and it cannot keep the current item. |
| Range load | new | | Searched Rainbrook/URLSessionCoverHTTP.swift, Rainbrook/URLSessionEventStream.swift and ../../musicindex-lib/fetch: none of them loads a range. |
| Local HTTP answers | new | | Searched Rainbrook/Core and Tests: no HTTP server code. The model is the loader probe that the iPhone checks accepted. |

## Files

- `Rainbrook/Core/AudioCacheFiles.swift`: the entries on the disk.
- `Rainbrook/Core/AudioCache.swift`: the loads, the current item, the next item and the limit.
- `Rainbrook/Core/AudioCacheHTTP.swift`: the request parser and the answers of the local server.
- `Tests/RainbrookCoreTests/AudioCacheTests.swift` and `Tests/RainbrookCoreTests/AudioCacheHTTPTests.swift`.

Core imports only Foundation and Dispatch here. Do not use `Network`, `AVFoundation` or `URLSession`. Change no other
file.

## The interface

```swift
public struct AudioLoadRequest: Equatable, Sendable { public let url: URL; public let start: Int; public let end: Int? }
public struct AudioLoadResponse: Sendable {
    public let status: Int; public let contentRange: String?; public let contentType: String?
    public let contentEncoding: String?; public let etag: String?; public let lastModified: String?
}
public enum AudioLoadEvent: Sendable { case response(AudioLoadResponse), data(Data), end(failed: Bool) }
public protocol AudioLoadTask: Sendable { func cancel() }
public protocol AudioTransport: Sendable {
    /// Gives each event on `queue`, not before `load` returns.
    func load(_ request: AudioLoadRequest, queue: DispatchQueue,
              receive: @escaping @Sendable (AudioLoadEvent) -> Void) -> any AudioLoadTask
}
public final class AudioCache: @unchecked Sendable {
    public struct Snapshot: Sendable, Equatable { generation: UInt64; length: Int; loaded: [Range<Int>]; isComplete: Bool }
    public let queue: DispatchQueue            // serial, all state is confined to it
    public init(folder: URL, transport: any AudioTransport, limits: AudioCacheLimits = .init())
    public static func accepts(_ url: URL) -> Bool
    public func use(current: URL?)             // async on queue
    public func loadEarly(_ url: URL?)         // async on queue
    public func retry()                        // async on queue: the network came back
    public func snapshot(of url: URL) -> Snapshot?            // queue.sync
    public func isFullyLoaded(_ url: URL) -> Bool             // queue.sync
    public func read(_ url: URL, generation: UInt64, range: Range<Int>) throws -> Data   // queue.sync
    public func remove(_ url: URL)             // async on queue
}
```

`AudioCacheLimits` has the values: total 512 MiB, full item 256 MiB, early part 5 MiB, segment 4 MiB.
A large item also has low mark 4 MiB, load ahead 16 MiB and keep behind 32 MiB. Tests give small values.

`AudioCacheHTTP.swift` gives `AudioCacheServerCore` (confined to `cache.queue`). The iOS file of task 002 owns the
sockets. It gives this type each connection and its bytes, and does its actions:

```swift
public protocol AudioCacheConnection: AnyObject {           // the iOS file and the tests implement it
    func send(_ data: Data, completion: @escaping @Sendable (Bool) -> Void)   // completion on cache.queue
    func close(afterError: Bool)
}
public final class AudioCacheServerCore: @unchecked Sendable {
    public init(cache: AudioCache, secret: String)
    public func path(for url: URL) -> String?   // queue.sync; nil when the source must play with no cache
    public func opened(_ connection: any AudioCacheConnection)
    public func received(_ data: Data, from connection: any AudioCacheConnection)
    public func closed(_ connection: any AudioCacheConnection)
}
```

## The rules

1. `accepts` gives false for a URL that is not `http` or `https`, and for the path extensions `m3u8`, `m3u`, `pls`,
   `mp4`, `m4v`, `mov` and `webm`.
2. An entry is one folder `CoverDiskCache.key(url)` with `entry.json` and segment files. Segment `n` holds the bytes
   from `n * segment`. `entry.json` holds the address, the length, the content type, the ETag, `Last-Modified`, the
   loaded ranges and the time of the last play. A folder with a different address, no valid index or a segment that is
   too short does not give those bytes.
3. Write the bytes before the index. Write the index at the end of a load, at a cancel and after each 1 MiB.
   `FileProtectionType.completeUntilFirstUserAuthentication` applies to each file on Darwin (`#if canImport(Darwin)`).
4. An entry has at most one load. The next byte to load is the first missing byte of the newest open request of the
   player. With no such byte, it is the first missing byte of the file. A load goes to the next loaded byte or to the
   limit of the item. Keep the running load when it gets to the wanted byte within 64 KiB. Else cancel it.
5. Only the current item and the early item load. `use(current:)` for the early item keeps its running load and removes
   its limit. `use(current: nil)` stops the load of the current item. A change of `loadEarly` stops the old early load.
6. The early item loads the first 5 MiB. A request of the player that starts at or after 5 MiB also loads (the index
   at the end of an MP4 file).
7. The answer must be 206. Its `Content-Range` starts at the requested byte and gives the total length. It has no
   content encoding except `identity`. Its content type is not `video/*`, `text/*` or a playlist (`mpegurl`).

   Exception: 200 is correct when the request starts at byte 0 and covers the full file, `Accept-Ranges` is `bytes` and
   `Content-Length` is more than 0. The answer is then the full file.

   Each other first answer gives a **direct** entry: the item plays with no cache. A failed first load, with no loaded
   byte in the entry, also gives a direct entry. A direct entry lasts until the next `use(current:)` or `loadEarly`
   that starts the URL again after it was not in use.
8. The file is the same when the total length is equal, and the ETag is equal when the two have one. With no ETag in one
   of them, `Last-Modified` must be equal when the two have one. A different file removes the parts, makes a new
   `generation` and closes its open connections with an error. The bytes of that answer are then the first bytes of the
   new file. Do not use `If-Range`. After the second different file in one use, the entry is direct.

   Give `onFileChanged: (@Sendable (URL) -> Void)?` of `AudioCache` the URL, so that the app removes the colors.
9. A failed load of an entry with loaded bytes starts again after 2 s, 4 s, 8 s and then each 15 s, while the entry is
   in use. `retry()` and a new request of the player for a missing byte start it at once. Open connections stay open
   and wait.
10. A write or read error does not stop the app. After a write error, the entry is direct and its files go. When the
    system removed a segment, its ranges go out of the entry and load again.
11. An item larger than 256 MiB loads only from the first missing byte of the newest open request to 16 MiB after its
    offset. It starts again when less than 4 MiB are loaded after the offset. The cache removes the full segments that
    end more than 32 MiB before the smallest offset of the open requests, but not a segment of the early part.
    With no open request, it removes none. The current item then loads only segment 0, and the early item loads the
    part of rule 6.
12. The size of the cache is the sum of the loaded bytes. Above the limit, the entry with the oldest play goes first,
    but never the current item or the early item. `use(current:)` and `loadEarly` set the time of the play. The check
    runs at each `use`, `loadEarly` and new segment.
13. The local path is `/SECRET/KEY/GENERATION/audio.EXT` with the path extension of the source. The server gives 404
    for each other path and 405 for each method except GET and HEAD.
14. The server reads `Range: bytes=a-b`, `a-` and `-n`. It gives 206 with `Content-Range`, 200 with no range, and 416
    for a start at or after the length. It gives `Accept-Ranges: bytes`, `Content-Length`, the content type of the
    source, and `Connection: close`. A header larger than 16 KiB closes the connection.
15. The server waits for the length and for each missing byte. It sends blocks of at most 64 KiB, and it sends the next
    block only after the completion of the one before.
16. For a direct entry with no sent header, the server gives `307` with `Location:` and the source URL. The player then
    loads the source as with no cache. After a sent header, the server closes the connection with an error.

## Mechanical acceptance criteria

The tests prove each item. The test transport gives a file with ranges, records each request, and can fail, stop and
change the file. Time in tests: give the retry delays to `AudioCache.init` or call `retry()`. No test sleeps more than
0.2 s.

1. A play to the end loads each byte one time. A second play from a new `AudioCache` on the same folder records no
   request.
2. A request at a later byte loads that part first. Then the load fills the part before it, and no byte loads twice.
3. The early item has its first 5 MiB (or all of a small file) and no more. An index request at the end also loads.
   After `use(current:)`, the rest loads with no byte twice. With the transport off, the loaded part plays.
4. A change of the early item cancels its load.
5. A different file after a break gives no answer with bytes of two files. The old path gives 404.
6. The limit removes the oldest play and keeps the current item and the early item.
7. A large item obeys rule 11.
8. 200 with no exception of rule 7, 404, `video/mp4`, a playlist type, gzip and a failed first load give 307 to the
   source URL.
9. A write error gives a direct entry. A removed segment loads again.
10. The parser gives the results of rules 13 and 14, also for a request that comes in parts.

Run `swift test --filter 'AudioCache'` and then `swift test`.

## Notes for a delegate

- Read `~/.agents/skills/asd-ste100/SKILL.md`. Each comment follows it. Use few comments, and name the rule that a
  part implements.
- Use the style of `Rainbrook/Core/CoverDiskCache.swift`. Lines have at most 120 characters. Swift 6 mode.
- The model for the loads is `.build/loader-probe/LoaderProbe/Cache.swift` and `LocalServer.swift`. Do not change that
  folder.
- Do not commit. Do not record a URL in a log. Do not use `/tmp` for a file above 100 MB.
- If a rule cannot work, stop and report it. Do not change the rule.
