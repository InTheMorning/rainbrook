# Audio cache task 002: The player and the moodbar read the cache

- Decision: musicindex ADR 0176 R-AUDIOCACHE-1, R-AUDIOCACHE-2 and R-AUDIOCACHE-4, and R-MOODBAR-1 and R-MOODBAR-3.
- Owner of the design: this file and Rainbrook ADR 0034 §The preload of the next item.
- Needs: [task 001](audio-cache-task-001-core-cache.md).

## Goal

A streamed track plays from the audio cache through a local HTTP server. The seek bar shows the colors of its loaded
parts.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Byte cache and server answers | reuse | Rainbrook/Core/AudioCache.swift | |
| Player and preload | extend | Rainbrook/RadioPlayer.swift | It gives the item a local URL and starts the early load. |
| Time of the early load | extend | Rainbrook/Core/QueuePreload.swift | It gets the time rule of R-AUDIOCACHE-4 item 2. |
| Color calculation | extend | Rainbrook/Core/MoodbarCalculation.swift | It gets a source with parts that load and go. |
| Moodbar model | extend | Rainbrook/MoodbarModel.swift | It shows the colors of a cached track. |
| Socket server and range load | new | | Searched Rainbrook/ and Tests/: no socket server, and `URLSessionCoverHTTP` loads no range. |

## Files

- New: `Rainbrook/AudioCachePlayback.swift`. It holds the `URLSession` transport, the `NWListener` server and one main
  actor type `AudioCachePlayback.shared`.
- Changed: `Rainbrook/RadioPlayer.swift`, `Rainbrook/MoodbarModel.swift`, `Rainbrook/PlayerView.swift`,
  `Rainbrook/Core/MoodbarCalculation.swift`, `Rainbrook/Core/QueuePreload.swift` and their tests.

## The transport and the server

1. The transport uses one ephemeral `URLSession` with no URL cache and no cookies. It asks for `Accept-Encoding:
   identity` and a `Range`. The idle time limit is 30 s. It uses a delegate for the data, not `AsyncBytes`.
2. The cache folder is `AudioCache` in the caches folder of the system.
3. The server listens on `127.0.0.1` with a free port, as `.build/loader-probe/LoaderProbe/LocalServer.swift` does. It
   starts at the first use of `RadioPlayer`. After a failure of the listener, it starts again on the same port, or on
   a free port when that port is not free.
4. `AudioCachePlayback.itemURL(for:)` gives the local URL. It gives the source URL when the server is not ready, or when
   `path(for:)` gives nil.
5. One constant in `AudioCachePlayback` sets `allowsExternalPlayback` of the player for a local item. Its value is
   false, because another device cannot open an address of this phone. The sound can still go to AirPlay as audio. For
   each other item, the value is true. The result of the AirPlay check on a phone can change only this constant.

## The player

1. `startPlayer` and `preloadNextItemIfDue` are the only two places that make an item of a track. The two use
   `itemURL(for:)` for a network track. `currentStream.url` and `preload.url` keep the source URL.
2. A track start gives `use(current:)` the source URL before the release of the old player. Thus the running early load
   continues. A file gives nil. A next source of the trial and a selected source also give their URL.
3. `releasePlayer` gives `use(current: nil)` and `loadEarly(nil)`, but not when a track start calls it.
   `releaseItem` in a drop does not.
4. The early load starts one time for each queue revision when `isFullyLoaded` is true for the current source, or when
   60 s or less remain. A current item that plays from a file or with no cache counts as fully loaded only in the last
   60 s. `QueuePreload` holds this rule as a function with a test. The next item comes from `nextQueueItem()`.
5. `dropPreloadIfNextItemChanged` and `dropPreload` also stop the early load when the next item changed or a drop
   starts. A track change to the early item does not stop it.
6. A satisfied network path calls `retry()`.
7. A local item that fails before its first audio starts the same source again with its source URL, one time. This is
   not a failure of the source. A local item that fails also starts the listener again. The time limit for the first
   audio does not start again.
8. `playbackStream`, the stations, the live items and the video sources do not change.
9. Before each track change, the remote commands and the Now Playing data are set. Keep the sequence of `startTrack()`:
   `updateNowPlaying()` comes before the player gets its new item.

## The moodbar

1. `moodbarFile` becomes `moodbarSource`: a downloaded file, or a cached source URL. A track with a picture gives nil.
2. For a cached source, the model reads `snapshot(of:)` each second until the item is complete, outside the main
   thread. When the loaded ranges changed, it calls `calculate` again. A new generation makes a new calculation.
3. `MoodbarCalculation.calculate(loaded:show:)` gives the crate the ranges that went away with `removeLoaded`, so
   that `nextRead` asks only for loaded bytes. Their colors stay.
4. `onFileChanged` removes the record of the source from `MoodbarRecords`.
5. A calculation error gives no colors, and the playback continues.

## Mechanical acceptance criteria

1. `QueuePreloadTests`: the early load starts with a full current item, and with 60 s left. It does not start before.
2. `MoodbarCalculationTests`: a second call with a removed range reads no byte of that range and keeps its colors.
3. `MoodbarCalculationTests`: a removed record starts a new calculation.
4. `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes with no new warning.

## Visual acceptance criteria

The operator makes them on an iPhone: visual items 1 to 5 of musicindex ADR 0176, and the AirPlay check B.

## Notes for a delegate

- Read `~/.agents/skills/asd-ste100/SKILL.md` for the comments. Make the smallest change in `RadioPlayer.swift`.
- Put `~/bin` and `~/.local/bin` in `PATH` for `xtool`.
- Do not record a URL in a log. Do not commit. Do not change `docs/`, `DownloadModel.swift` or `.build/loader-probe`.
- If a rule cannot work, stop and report it.
