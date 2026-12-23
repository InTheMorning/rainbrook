# App task 002: The player path of a track, Now Playing, the lock screen and the seek bar

- Decision: [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The sources, §Previous and Next of a
  track, §The seek of an on-demand item, §Pause and Stop, §A seek is not a stall, §The lock screen and §The player
  screen. [ADR 0034](../adr/0034-the-playback-queue.md) §A station and a live item, §The end of the queue item 1
  and §Persistence. [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The tabs item 2.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 4, step A.
- Depends on: transport task 001 (`docs/tasks/transport-task-001-track-source.md` in commit `4873cdc`) and
  queue task 001 (`docs/tasks/queue-task-001-playback-queue.md` in commit `4873cdc`), committed. App task 006 runs at the same time. The two tasks
  change different files.
- Operator choice by the main session, 2026-12-04: in this task, the Boost button of a track is not active. ADR 0036
  §Auto-boost of an on-demand item and the manual boost of a track come with app task 007.
- Operator choice by the main session, 2026-12-04: the mini player shows while a station is selected or the queue has
  a current item. This replaces the choice of app task 001.
- Operator choice by the main session, 2026-12-04, at the review: a tap on a station in Settings calls
  `playStationFromControls()`. `playFromControls()` continues the last source, so a tap after a track must not use it.
- Operator choice by the main session, 2026-12-04, at the review: the event parameter of `ArtworkLoader.image` is
  optional. The artwork of a queue item is a URL, and it needs no station event.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

`RadioPlayer` plays a track of the queue with the same `AVPlayer`. The transport source is `track` while a track is
the source. Previous, Next, the seek bar, Now Playing and the lock screen follow ADR 0035 for a track. At the end of a
track, the next item plays. At the end of the queue, playback stops on the last item. The queue stays in a file, and
after a restart the player shows the current item, stopped at its position.

App task 003 adds the first caller, **Play** on an album page. So in this task no screen starts a queue, and the
visual criteria wait for app task 003.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Player and audio session | extend | Rainbrook/RadioPlayer.swift | Add the track path beside the station path. Keep one `AVPlayer`, one audio session and one Now Playing writer. |
| Queue and its file | reuse | Rainbrook/Core/PlaybackQueue.swift | `PlaybackQueue` and `PlaybackQueueFileStore`. Do not change this file. |
| Previous and Next of a track | reuse | Rainbrook/Core/TransportModel.swift | `previous(in:positionSeconds:)`, `next(in:)`, `lockCommands`, `previousNext` and `seekRange`. |
| Time text | reuse | Rainbrook/Core/PlayTimeText.swift | `text(seconds:)` and `spoken(seconds:)` give the times of the seek bar. |
| Player screen state | extend | Rainbrook/Core/PlayerScreenModel.swift | Add the seek row of a track, as `WindowRow` is for the HLS window. |
| Player screen | extend | Rainbrook/PlayerView.swift | Add Previous, Next and the seek bar of a track. |
| Lines and artwork | extend | Rainbrook/TrackInfoModel.swift | While a track is the source, the lines and the artwork come from the queue item. |
| Artwork download | reuse | Rainbrook/ArtworkLoader.swift | The artwork of a queue item uses the loader of the station artwork. |
| Mini player | extend | Rainbrook/RootView.swift | Show it also when the queue has a current item. |

## Files to read

- `docs/adr/0035-transport-seek-and-the-hls-window.md` §Decision
- `docs/adr/0034-the-playback-queue.md` §Decision
- `Rainbrook/RadioPlayer.swift` (all), `Rainbrook/PlayerView.swift`, `Rainbrook/RootView.swift`
- `Rainbrook/TrackInfoModel.swift`: `init`, `updateLines`, the artwork functions and `updateNowPlaying`
- `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/TransportModel.swift`, `Rainbrook/Core/PlayerScreenModel.swift`,
  `Rainbrook/Core/PlayTimeText.swift`, `Rainbrook/Core/SeekWait.swift` if it exists
- `Rainbrook/PlaybackLogStore.swift` for the form of an Application Support file
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/RadioPlayer.swift`
- `Rainbrook/TrackInfoModel.swift`
- `Rainbrook/PlayerView.swift`
- `Rainbrook/RootView.swift`: the condition of the mini player only
- `Rainbrook/Core/PlayerScreenModel.swift`
- `Tests/RainbrookCoreTests/PlayerScreenModelTests.swift`
- `Rainbrook/RadioPlayer+Queue.swift` (new), if the track path does not fit in `RadioPlayer.swift` as an extension

## Do not touch

- All documents, `project.pbxproj`, each file in `Rainbrook/Core/` except `PlayerScreenModel.swift`,
  `BoostModel.swift`, `SettingsView.swift`, `BoostSheet.swift` and the station rules of ADR 0014, ADR 0017, ADR 0020
  and ADR 0021.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
// Rainbrook/Core/PlayerScreenModel.swift
public struct PlayerScreenModel {
    /// ADR 0035 §The seek of an on-demand item.
    public struct SeekRow: Equatable, Sendable {
        public let elapsed: String        // PlayTimeText.text, at the left side
        public let remaining: String      // "-" followed by PlayTimeText.text, at the right side
        public let spokenValue: String    // "1 minute 5 seconds of 3 minutes 20 seconds"
        public let fraction: Double       // 0 to 1
        public init(positionSeconds: Double, durationSeconds: Double)
    }
    public let seekRow: SeekRow?          // set only for the source `track` with a known duration
}

// Rainbrook/RadioPlayer.swift (main actor)
@Published private(set) var queue: PlaybackQueue
/// ADR 0034 §Start, add and remove item 1: makes the items the context and plays the item at the index.
func playContext(_ items: [QueueItem], at index: Int)
func previousTrack()
func nextTrack()
/// Seeks a track. The existing `seek(to:)` stays the seek of the HLS window.
func seekTrack(to seconds: Double)
```

## Constraints

- Keep one `AVPlayer`. A start of a track stops the station, and a start of the station stops the track.
  ADR 0034 §A station and a live item: the queue stays when a station starts. Before the station starts, keep the
  position of the current item in `queue.resumeSeconds`.
- **Play** from the controls plays the station when the station is the last source, and the current item of the
  queue when a track is the last source. Keep the last source in a property. After a restart of the app, the last
  source is the track when the queue has a current item.
- The source `track` sets `transport = TransportModel(source: .track)`. Use `transport.mainControl(for:)`,
  `previousNext`, `seekRange` and `lockCommands` from the model. Do not repeat a rule of the model in the app.
- **Previous** calls `TransportModel.previous(in:positionSeconds:)`. `.restart` seeks to 0. `.play(item)` plays the
  item from 0. **Next** and the end of an item call `TransportModel.next(in:)`. `.endOfQueue` stops playback on the
  last item at its end, with the main control **Play** (ADR 0034 §The end of the queue item 1). A **Play** after the
  end plays that item from 0. App task 005 adds **Then play the station**. Do not add it here.
- Use `AVPlayerItemDidPlayToEndTime` of the current item for the end of an item.
- **Pause** keeps the item and its position (ADR 0035 §Pause and Stop item 2). The main control of a track is never
  **Stop**.
- A seek of a track moves the position when the listener releases the bar. Playback continues in the state that it
  had. A seek uses the existing seek wait, so a wait for audio after a seek is not a stall (ADR 0035 §A seek is not a
  stall).
- The connection time limit and the chime of ADR 0021 apply while a track connects, as for a station. When the stall
  rules make a new item for a track, the new item starts at the position of the old item, not at 0.
- Save the queue with `PlaybackQueueFileStore` after each change of the queue, and keep `resumeSeconds` current at a
  pause, at a station start and when the app goes to the background. The file is `Rainbrook/queue.json` in the
  Application Support folder, as `PlaybackLogStore` makes its path. Load it at the start. Playback does not start by
  itself (ADR 0034 §Persistence).
- Now Playing of a track gives the title, the artist, the artwork, `MPMediaItemPropertyPlaybackDuration`,
  `MPNowPlayingInfoPropertyElapsedPlaybackTime`, `MPNowPlayingInfoPropertyPlaybackRate` and
  `MPNowPlayingInfoPropertyIsLiveStream` false. Write the elapsed time and the rate at each play, pause and seek. For a
  station, Now Playing does not change.
- `updateRemoteCommands` enables each command of `transport.lockCommands`. Add the handlers of `nextTrackCommand`,
  `previousTrackCommand` and `changePlaybackPositionCommand`. Each handler calls the same function as the button.
- `TrackInfoModel`: while the source is a track, the lines are the title and the artist of `queue.current`, with no
  album and no date. The artwork is `queue.current.imageURL` through `ArtworkLoader`. The relay display, the ICY sync
  and the station event give nothing to the lines while a track plays. The Boost button is not active, so call the
  boost model with no track. When the station starts again, the station lines come back as today.
- `PlayerView` for a track: the row of the controls has **Previous**, the main control and **Next**. Previous and Next
  are round icon buttons with no fill, with `backward.end.fill` and `forward.end.fill`, and the labels "Previous" and
  "Next". The seek bar shows `seekRow.elapsed` at the left side and `seekRow.remaining` at the right side. It uses
  the `seekDraft` pattern of the HLS bar. VoiceOver reads `seekRow.spokenValue` as the value of the bar.
- ADR 0035 §The player screen item 4: the main control keeps its position when the source changes. A control that a
  source does not have takes no space from the other controls. Use the frame of the hidden control to keep the
  positions.
- Each control and the seek bar have a touch target of 44 points.
- `RootView` shows the mini player while `hasSelectedStation` is true or `player.queue.current` is not nil.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PlayerScreenModelTests`: `SeekRow` at 65 s of 200 s gives "1:05", "-2:15" and a fraction of 0.325. At 0 s it
   gives "0:00". A position past the duration gives a fraction of 1 and "-0:00". A duration of one hour or more gives
   the form `h:mm:ss`.
2. `PlayerScreenModelTests`: the model gives a `seekRow` for the source `track` with a duration, and nil for a station
   and for a track with no duration.
3. `swift test --build-system native` passes. The station tests and the transport tests pass with no change.
4. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.
5. The main session checks with `grep` that `RadioPlayer` makes one `AVPlayer` and that `updateRemoteCommands`
   reads each command from `transport.lockCommands`.

### Visual

A person must examine these items on an iPhone after app task 003. Report each item as open.

1. **Play** on an album page plays the first track. The player shows Previous, Pause and Next, and the seek bar with
   the elapsed time and the remaining time.
2. A drag of the bar moves the position when the finger lifts. No chime plays.
3. **Next** plays the next track. **Previous** after 3 s goes to the start of the track. **Previous** at the start
   plays the track before.
4. At the end of the last track, playback stops on that track, and the main control shows **Play**.
5. The lock screen shows the elapsed time and the duration. Its Previous, Next and the bar operate.
6. A start of the station stops the track. After a stop of the station, **Play** in the station path plays the
   station. A tap on a track starts the track again.
7. After a restart of the app, the mini player shows the last track, stopped. **Play** continues it at its position.
8. The main control does not move when the source changes between a station and a track.

## Escalation

Stop and report, with no further change, in these conditions:

- The track path needs a second `AVPlayer` or a second audio session.
- A rule of `TransportModel` or `PlaybackQueue` is not sufficient, and the task must change a Core file other than
  `PlayerScreenModel.swift`.
- The stall rules of ADR 0021 cannot keep the position of a track.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints"

Do not touch:
- the items of "Do not touch"

Acceptance criteria:
- the items of "Acceptance criteria", section "Mechanical"

Test commands:
- `swift test --build-system native`
- `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`

At the end, report:
1. files changed
2. tests run
3. behavior changed
4. deviations from task
5. unresolved concerns
