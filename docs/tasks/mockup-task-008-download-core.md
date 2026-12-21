# Mockup task 008: The download queue, the download store and the player source in Core

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 15, 16, 25
  to 33 and 47. [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The data source item 4. HitIt ADR 0116
  Decision 14, as ADR 0044 item 26 adopts it.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 6, first of two task packets. Mockup task
  009 gives the session and the views. The main session commits the two tasks together.
- Depends on: [mockup task 006](mockup-task-006-selection-core.md) and
  [mockup task 007](mockup-task-007-selection-views.md), committed as `56947e9`.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The download state is not in `library.json`. The files in the download folder give the state **Downloaded**. The
  queue gives **Downloading** and **Download failed**. Thus the stored format of the Library does not change.
- The app keeps the queue in a file adjacent to the files, so a job that did not start survives a stop of the app.
- An answer of 429 counts as one try. It stops each download from the host of that URL for the seconds of its
  `Retry-After` header, or 30 s with no header (ADR 0037 §The data source item 4). One function parses the header for
  `MusicIndexClient` and for the queue.
- **Remove Download** and **Remove from Library** do not cancel a job at once. The app adds the tracks to the pending
  deletions. When the message goes, the app cancels their jobs and deletes their files (item 33). **Undo** removes
  them from the pending deletions. While a track is in the pending deletions, it has no download state.
- **Undo** of **Download** writes back the Library from before the change, cancels the jobs that the action added
  and deletes their files.
- Item 34 needs no code. `PlayedAudio` counts the played audio time, and the trigger of ADR 0036 does not read the
  audio URL.

## Goal

Core gives these parts:

- The download queue of ADR 0044 item 26, with the tries of item 30.
- The download folder of item 28, with the pending deletions of item 33 and the kept queue.
- The player source of item 29.
- The download states of items 15 and 16, for a track and for a release.
- The texts of item 47 for **Download**, **Remove Download** and **Add to Library** with **Download what you add**.
- The setting **Download what you add** of item 32.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Download queue | new | Rainbrook/Core/DownloadQueue.swift | Searched Rainbrook/Core, ~/build/musicindex-lib and ~/build/HitIt on 2026-12-05. HitIt has `DownloadQueue` in Rust in `src/library/download_queue.rs`, inside the HitIt app. musicindex-lib has the enclosure fetch in `fetch/src/download.rs` and no queue. Neither is in the binding of Rainbrook. |
| Download store | new | Rainbrook/Core/DownloadStore.swift | Searched Rainbrook/Core on 2026-12-05. `LibraryStore` writes one JSON file. This store keeps a folder of audio files. It uses the folder rule of `LibraryStore.standard`. |
| Retry-After parse | extend | Rainbrook/Core/MusicIndexAPI.swift | Move the parse of `response(_:cursor:now:)` into one public function. The queue uses it. Do not copy it. |
| Action message | extend | Rainbrook/Core/ActionMessage.swift | Add the texts and the Undo of the download actions. |
| Setting | new | Rainbrook/Core/DownloadWhatYouAddSetting.swift | Searched Rainbrook/Core on 2026-12-05. Each setting of the Playback screen has its own type, for example `QueueSettings` and `ChimeSetting`. Use the same pattern. |

## Files to read

- ADR 0044 §The Library state, §Downloads and §The messages. ADR 0037 §The data source. HitIt
  `docs/adr/0116-the-music-shell-pages-lists-and-search.md` §14.
- `Rainbrook/Core/LibraryStore.swift`, `Rainbrook/Core/ActionMessage.swift`, `Rainbrook/Core/PlaybackQueue.swift`
  (`QueueItem`), `Rainbrook/Core/MusicIndexAPI.swift` (`MusicIndexClient.response`), `Rainbrook/Core/QueueSettings.swift`.
- `Tests/RainbrookCoreTests/LibraryStoreTests.swift` and `Tests/RainbrookCoreTests/ActionMessageTests.swift`.

## Files to change

- New: `Rainbrook/Core/DownloadQueue.swift`, `Rainbrook/Core/DownloadStore.swift`,
  `Rainbrook/Core/DownloadWhatYouAddSetting.swift`, `Tests/RainbrookCoreTests/DownloadQueueTests.swift`,
  `Tests/RainbrookCoreTests/DownloadStoreTests.swift`
- Changed: `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/ActionMessage.swift`,
  `Tests/RainbrookCoreTests/ActionMessageTests.swift`

## Do not touch

- All documents, `project.pbxproj` and each file outside `Rainbrook/Core/` and `Tests/RainbrookCoreTests/`.
- The stored format of `queue.json` and of `library.json`.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §The data source item 4: the seconds of a Retry-After header, or 30 s with no valid header.
public enum RetryAfter {
    public static func seconds(header: String?) -> Double
}

/// ADR 0044 item 25: one track to download.
public struct DownloadJob: Codable, Equatable, Sendable, Identifiable {
    public var id: String { trackGuid }
    public let feedGuid: String
    public let trackGuid: String
    public let audioURL: URL
    public init(feedGuid: String, trackGuid: String, audioURL: URL)
    public init(track: LibraryTrack)
}

/// ADR 0044 item 15: the state of one track in the queue.
public enum DownloadJobState: Codable, Equatable, Sendable { case queued, running, failed }

/// ADR 0044 item 26 and HitIt ADR 0116 Decision 14.
public struct DownloadQueue: Codable, Equatable, Sendable {
    public static let maximumRunning = 3
    public static let maximumTries = 3
    public init()
    /// Adds the jobs at the end, in their sequence. A job of a track that is queued or running changes nothing.
    /// A failed job becomes queued with three new tries (item 30).
    public mutating func enqueue(_ jobs: [DownloadJob])
    /// Marks the jobs to start now as running and gives them. See §Constraints.
    public mutating func start(now: Double) -> [DownloadJob]
    /// The download of the track is complete. The job leaves the queue.
    public mutating func finished(trackGuid: String)
    /// One failed try. `rateLimitSeconds` is non-nil for an answer of 429.
    public mutating func failed(trackGuid: String, rateLimitSeconds: Double?, now: Double)
    /// Removes the jobs of the tracks in each state.
    public mutating func cancel(trackGuids: Set<String>)
    /// After a start of the app: each running job that is not in `active` becomes queued. Its tries stay.
    public mutating func requeueRunning(except active: Set<String>)
    public func state(trackGuid: String) -> DownloadJobState?
    /// The earliest time when a stopped host can start again, or nil.
    public func nextStart(now: Double) -> Double?
}

/// ADR 0044 items 15 and 16: the download state that a row and a release page show.
public enum DownloadDisplay: Equatable, Sendable {
    case downloading, downloaded, failed
    /// A release with some tracks downloaded, for example 2 of 3.
    case partly(downloaded: Int, of: Int)
    /// The word for VoiceOver and the row: "Downloading", "Downloaded", "Download failed", "2 of 3".
    public var word: String { get }
    /// Item 16: the word of the release page. `partly` gives "Partly downloaded".
    public var pageWord: String { get }
    /// nil when the track has no file and no job.
    public static func track(hasFile: Bool, job: DownloadJobState?) -> DownloadDisplay?
    /// The states of the tracks of a release, in the sequence of the release.
    public static func release(_ tracks: [DownloadDisplay?]) -> DownloadDisplay?
}

/// ADR 0044 items 28 and 33.
public struct DownloadStore: Sendable {
    /// Application Support/Rainbrook/Downloads, with the folder rule of `LibraryStore.standard`.
    public static var standard: DownloadStore { get }
    public init(folder: URL)
    /// Moves the temporary file into the folder. Makes the folder and excludes it from backup (item 28).
    public func store(_ temporary: URL, job: DownloadJob) throws -> URL
    public func file(trackGuid: String) -> URL?
    public func downloadedTrackGuids() -> Set<String>
    public func delete(trackGuids: Set<String>)
    public func readPendingDeletions() -> Set<String>
    public func writePendingDeletions(_ trackGuids: Set<String>) throws
    public func readQueue() -> DownloadQueue
    public func writeQueue(_ queue: DownloadQueue) throws
}

/// ADR 0044 item 29.
public enum PlaybackSource {
    public static func url(for item: QueueItem, store: DownloadStore) -> URL
}

/// ADR 0044 item 32. The default is off.
public struct DownloadWhatYouAddSetting {
    public static let key = "rainbrook.downloads.downloadWhatYouAdd"
    public init(defaults: UserDefaults = .standard)
    public var isEnabled: Bool { get nonmutating set }
}

extension ActionMessageText {
    public static func addedToLibraryDownloading(_ name: String) -> String
    public static func downloading(_ name: String) -> String
    public static func removedDownload(_ name: String) -> String
}
```

`ActionMessage` gets these changes:

- A new field `deleteOnClear: Set<String>`, with the default value `[]` in `init`. It holds the track GUIDs whose
  jobs and files go when the message goes.
- `Undo` gets the case `download(before: LibraryContents, trackGuids: Set<String>)` for **Download** and for **Add
  to Library** with **Download what you add**.
- `Undo` gets the case `keepDownloads` for **Remove Download**. That **Undo** only removes `deleteOnClear` from the
  pending deletions.

## Constraints

- `DownloadQueue.start(now:)` examines the jobs in their sequence. It starts a queued job only when each of these
  conditions is true:
  - Fewer than three jobs run.
  - No running job has the same feed GUID. A job of a busy release waits, and the jobs after it can start.
  - The host of its audio URL has no stop, or `now` is at or after the end of the stop.
- `failed` adds one try. After the third try the job becomes `failed` and does not start again. A failed job does not
  stop the other jobs. With `rateLimitSeconds`, the host of that job stops until `now + rateLimitSeconds`, and the job
  becomes queued again while it has tries.
- `RetryAfter.seconds` gives the same result as the current code of `MusicIndexClient.response`: whole seconds, not
  less than 0, else 30. `MusicIndexClient` uses it.
- `DownloadDisplay.release` gives `downloading` when a track is queued or running. Else it gives `failed` when a track
  failed. Else it gives `downloaded` when each track has a file, `partly` when some tracks have a file, and nil when
  no track has a file.
- `DownloadStore` names a file with the track GUID in a form that is safe for a file name, and the extension of the
  audio URL. With no extension, it uses `mp3`. `file(trackGuid:)` finds the file with each extension.
- `DownloadStore.store` sets `isExcludedFromBackup` to true on the folder with `URLResourceValues`.
- The pending deletions and the queue are two JSON files in the folder. A missing or bad file reads as empty.
- `PlaybackSource.url` gives the file of the track when it exists, else `item.audioURL`.
- The texts of item 47, word for word:
  - `Added NAME to the Library. Downloading.`
  - `Downloading NAME.`
  - `Removed the download of NAME. It stays in the Library.`
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `DownloadQueueTests`: with five jobs of four releases (two of release A first), `start` gives three jobs and not
   the second job of A. After `finished` of the first job of A, `start` gives the second job of A.
2. `DownloadQueueTests`: three `failed` calls give the state `failed`. The other jobs still start. `enqueue` of the
   failed job gives `queued`.
3. `DownloadQueueTests`: `failed` with `rateLimitSeconds: 10` at time 100 stops each job of that host until 110.
   `start(now: 105)` starts no job of that host, and a job of another host starts. `start(now: 110)` starts it.
4. `DownloadQueueTests`: `requeueRunning(except:)` makes each running job queued except the given IDs. `cancel`
   removes jobs in each state. A queue survives a JSON round trip.
5. `DownloadQueueTests`: `DownloadDisplay.release` gives each case of §Constraints, and the words "Downloading",
   "Downloaded", "Download failed", "2 of 3" and "Partly downloaded".
6. `DownloadStoreTests`, in a temporary folder: `store` moves the file, `file(trackGuid:)` finds it, the folder has
   `isExcludedFromBackup`, `delete` removes it. The pending deletions and the queue survive a write and a read.
7. `DownloadStoreTests`: `PlaybackSource.url` gives the file for a downloaded track and the audio URL for another
   track.
8. `ActionMessageTests`: the three texts of §Constraints for one item and for three items. The existing tests of
   `MusicIndexClient` and 429 pass with no change.
9. A search of `Rainbrook/` for `isExcludedFromBackup` finds `DownloadStore.swift`.
10. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

This task has no visual criterion. Task 009 has the visual criteria of phase 6.

## Escalation

Stop and report, with no further change, in these conditions:

- An existing type already has one of the names of §The API.
- The parse of `MusicIndexClient.response` cannot move without a change of its results.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
