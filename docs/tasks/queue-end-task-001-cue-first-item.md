# Queue End Task 001: Show The First Item At 0:00 At The End Of The Queue

Owner: Rainbrook ADR 0034 §The end of the queue item 1, which this change edits. The crate rule is in
musicindex-lib `docs/tasks/api-task-066.md` at commit `bdee525`.

Status: done.

## Goal

The last track of a context plays to its end. Then the player shows the first item of the context at 0:00, paused.
Play starts that item. Today the player stops at the end of the last item, and that item cannot play.

`scripts/build-musicindex-ffi.sh` already pins `bdee525`, and `Vendor/musicindex-ffi` is built. The binding enum
`QueueResult` has the new case `cue(item:)`.

## Changes

1. `Rainbrook/RadioPlayer.swift` `nextTrack()`: handle `.cue`. Stop playback, and do not start the item.
   - Set `position` to 0 and `trackDuration` to `validDuration` of the new current item.
   - Do not store an end position, and do not set `queueEnded`. Update Now Playing.
2. Keep the `.endOfQueue` and `.playStation` paths. The crate still gives them for an empty context and for a
   selected station. Keep `queueEnded`, because `.playStation` still uses it.
3. An item with no `duration_seconds` can load with a stored position at its end. In `startTrack()` or in the load
   of a stored queue, set that position to 0 when it is at or after the duration of the loaded audio. Use the
   smallest change. If the code already does this (see `playOrResume()`), make no change and say so.
4. If a part of the decision can move into `Rainbrook/Core/` as a pure function, put it there and test it in
   `Tests/RainbrookCoreTests/`. Do not make a new test series. Do not add a UI test.

Do not change `docs/`, `AGENTS.md` or other files. The main session edits ADR 0034.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Playback queue binding | reuse | Vendor/musicindex-ffi | The crate gives `QueueResult.cue`. |
| Player | extend | Rainbrook/RadioPlayer.swift | `nextTrack()` handles the new case. |

## Acceptance Criteria

Mechanical:

1. `swift build --build-tests` passes, and each new core test passes.
2. The app builds with the `xcodebuild` command of `AGENTS.md`.
3. The `switch` in `nextTrack()` has a `.cue` case, and that case does not call `startTrack()`.

Visual, by the main session on x86sim: after the last track ends, the player shows the first track at 0:00, paused.

## Rules For The Delegate

- Write code comments in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave the change in the working tree.
- `/tmp` is a RAM disk. Put build output in `.build/`.

## Result

- ChatGPT (gpt-6.2-sol, medium) wrote the code. The main session read the diff.
- The gate passed with 593 tests.
- Visual check on x86sim, phone `uitest`, with the UI test playlist and a network mock that gives a 6-second MP3:
  track 3 ended, and the player showed Private Track 1 at 0:00 with **Play**. **Play** started the track.
