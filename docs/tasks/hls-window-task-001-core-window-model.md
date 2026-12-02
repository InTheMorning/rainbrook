# HLS window task 001: Core window model

- Decision: [ADR 0035](../adr/0035-transport-seek-and-the-hls-window.md) §The HLS window, §Pause and Stop, §A seek is
  not a stall and §The lock screen. musicindex ADR 0085 R-DATE-1 for the time text.
- Depends on: `PlaybackState.paused` (already in the working tree).
- Scope: the pure logic in `Rainbrook/Core/` and its Linux tests. The main session does the `RadioPlayer`, the player
  screen, `PlayerScreenModel` and the Xcode project file.

## Goal

Add five new Core files with tests. Each file contains only `Foundation` code. The phase covers the two station
sources: an Icecast station and an HLS station.

## Files to read

- `docs/adr/0035-transport-seek-and-the-hls-window.md`: §The HLS window, §Pause and Stop, §A seek is not a stall and
  §The lock screen.
- `Rainbrook/Core/HLSMasterPlaylist.swift`: the line split and the `#EXTM3U` check to follow.
- `Rainbrook/Core/StallBudget.swift`: the style of a small value type with a time rule.
- `Rainbrook/Core/PlaybackState.swift`.
- `Tests/RainbrookCoreTests/HLSMasterPlaylistTests.swift` and `Tests/RainbrookCoreTests/StallBudgetTests.swift`: the
  test style.
- `~/.agents/skills/asd-ste100/SKILL.md`: write each doc comment in Simplified Technical English.

## Files to change

New files only:

- `Rainbrook/Core/HLSWindow.swift` and `Tests/RainbrookCoreTests/HLSWindowTests.swift`
- `Rainbrook/Core/HLSMediaPlaylist.swift` and `Tests/RainbrookCoreTests/HLSMediaPlaylistTests.swift`
- `Rainbrook/Core/PlayTimeText.swift` and `Tests/RainbrookCoreTests/PlayTimeTextTests.swift`
- `Rainbrook/Core/SeekWait.swift` and `Tests/RainbrookCoreTests/SeekWaitTests.swift`
- `Rainbrook/Core/TransportModel.swift` and `Tests/RainbrookCoreTests/TransportModelTests.swift`

## Do not touch

- Each existing file. Do not change `Rainbrook.xcodeproj/project.pbxproj`, `RadioPlayer.swift`, `PlayerView.swift`,
  `PlayerScreenModel.swift` or `PlaybackState.swift`.
- Do not commit. The main session reads the diff, runs the checks and makes the commit.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Playlist line split | reuse | Rainbrook/Core/HLSMasterPlaylist.swift | Use the same split and `#EXTM3U` check in the media playlist parser. |
| Playback state | reuse | Rainbrook/Core/PlaybackState.swift | `TransportModel` reads `.paused` and `canStop`. |
| Time rule value type | reuse | Rainbrook/Core/StallBudget.swift | `SeekWait` follows its form: a value type that the caller gives the time. |
| HLS window clamp | new | Rainbrook/Core/HLSWindow.swift | Searched Rainbrook/Core, Rainbrook and ~/build/musicindex-lib for seekableTimeRanges, live edge and target duration. Only a diagnostic log line in RadioPlayer.swift reads the seek range. |
| Media playlist target duration | new | Rainbrook/Core/HLSMediaPlaylist.swift | Searched Rainbrook/Core and ~/build/musicindex-lib for TARGETDURATION. No parser reads it. HLSMasterPlaylist reads variants only. |
| Duration text | new | Rainbrook/Core/PlayTimeText.swift | Searched Rainbrook for m:ss, h:mm and %02d. No formatter exists. |
| Seek wait | new | Rainbrook/Core/SeekWait.swift | Searched Rainbrook/Core/StallBudget.swift and ChimeSetting.swift. Neither knows a seek. |
| Transport model | new | Rainbrook/Core/TransportModel.swift | Searched Rainbrook and Rainbrook/Core for a model of the controls of a source. PlayerScreenModel has only Play and Stop. |

## Core API

```swift
/// ADR 0035 §The HLS window. All values are seconds on the time line of the player item.
public struct HLSWindow: Equatable, Sendable {
    /// ADR 0035 §The HLS window item 5.
    public static let backSeconds: Double = 15
    public let start: Double            // the start of the last seek range
    public let liveEdge: Double         // the end of the last seek range
    public let targetDuration: Double   // #EXT-X-TARGETDURATION
    public let bufferSetting: Double    // the HLS buffer setting of ADR 0020
    /// nil when liveEdge <= start, when targetDuration <= 0, or when a value is not finite.
    public init?(start: Double, liveEdge: Double, targetDuration: Double, bufferSetting: Double)
    public var length: Double                       // liveEdge - start
    /// Item 2: min(max(bufferSetting, 3 * targetDuration), length).
    public var effectiveOffset: Double { get }
    /// Item 3: max(start, liveEdge - 3 * targetDuration).
    public var latestPosition: Double { get }
    /// Items 3 and 6: the position in start...latestPosition.
    public func clamp(_ position: Double) -> Double
    /// Item 5: clamp(position - backSeconds).
    public func backPosition(from position: Double) -> Double
    /// Item 7: clamp(liveEdge - effectiveOffset).
    public var goLivePosition: Double { get }
    /// max(0, liveEdge - position).
    public func distanceBehind(_ position: Double) -> Double
    /// Item 8: distanceBehind(position) > effectiveOffset + 2 * targetDuration.
    public func showsGoLive(at position: Double) -> Bool
    /// Item 10: start <= position. A position before the start needs a new item.
    public func contains(_ position: Double) -> Bool
}

/// ADR 0035 §The HLS window item 2: reads a media playlist.
public enum HLSMediaPlaylist {
    /// The whole-number value of `#EXT-X-TARGETDURATION`, or nil. The text must start with `#EXTM3U`.
    /// Lines can end with CR LF. A value that is not a positive whole number gives nil.
    public static func targetDuration(in text: String) -> Int?
}

/// musicindex ADR 0085 R-DATE-1: a duration as m:ss, or h:mm:ss from one hour.
public enum PlayTimeText {
    /// Rounds down to whole seconds. A negative or non-finite value gives "0:00".
    /// Examples: 0 -> "0:00", 65 -> "1:05", 600 -> "10:00", 3600 -> "1:00:00", 3725.9 -> "1:02:05".
    public static func text(seconds: Double) -> String
    /// ADR 0035 §The HLS window item 8: text(seconds:) + " behind live". 65 -> "1:05 behind live".
    public static func behindLive(seconds: Double) -> String
    /// The VoiceOver text. 65 -> "1 minute 5 seconds", 1 -> "1 second", 0 -> "0 seconds",
    /// 3725 -> "1 hour 2 minutes 5 seconds", 120 -> "2 minutes". Omit a zero part, except "0 seconds" alone.
    public static func spoken(seconds: Double) -> String
}

/// ADR 0035 §A seek is not a stall. The caller gives the time in seconds from a monotonic clock.
public struct SeekWait: Equatable, Sendable {
    /// Item 2.
    public static let graceSeconds: Double = 20
    public init()
    /// The time of the last seek, or nil when no seek wait runs.
    public private(set) var seekTime: Double? { get }
    /// A seek starts a new wait. A second seek during the wait starts the wait again.
    public mutating func seekStarted(at now: Double)
    /// Audio plays, so the wait ends.
    public mutating func audioPlayed()
    /// True while a wait runs and now - seekTime < graceSeconds.
    public func excusesWait(at now: Double) -> Bool
    /// The seconds until the grace ends, or nil when no wait runs. Never less than 0.
    public func remaining(at now: Double) -> Double?
}

/// ADR 0035 §The sources, §Pause and Stop and §The lock screen, for the station sources.
public struct TransportModel: Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case icecastStation
        case hlsStation
    }
    public enum MainControl: Equatable, Sendable {
        case play
        case pause
        case stop
    }
    public enum LockCommand: Hashable, Sendable, CaseIterable {
        case play, pause, stop, togglePlayPause, skipBackward, skipForward,
             nextTrack, previousTrack, changePlaybackPosition
    }
    /// ADR 0035 §The lock screen: the interval of skip backward.
    public static let skipBackwardSeconds: Double = 15
    public let source: Source
    public init(source: Source)
    /// Icecast: [.play, .pause, .stop, .togglePlayPause]. Pause stops the stream, as today.
    /// HLS: [.play, .pause, .togglePlayPause, .skipBackward].
    public var lockCommands: Set<LockCommand> { get }
    /// True for HLS. The seek bar, Back 15 s and Go live need a window as well.
    public var hasWindow: Bool { get }
    /// Icecast: state.canStop ? .stop : .play.
    /// HLS: .pause for .connecting and .playing. .play for each other state, also .paused and .interrupted.
    public func mainControl(for state: PlaybackState) -> MainControl
}
```

## Tests

Each test name says the rule. Each rule above needs a minimum of one test. Use these cases:

- `HLSWindow` with the station of 2026-12-02: start 1000, live edge 1120, target duration 4, buffer 30. The
  effective offset is 30, the latest position 1108 and the Go live position 1090. Back 15 s from 1010 gives 1000.
  A position of 1115 clamps to 1108. The distance at 1081 is 39 and shows **Go live**. The distance at 1083 is 37
  and does not show it (the threshold is 38).
- `HLSWindow` with a buffer of 5 and target duration 4: the effective offset is 12.
- `HLSWindow` with a range of 10 s and target duration 4: the effective offset is 10, the latest position is the
  start, and each clamp gives the start.
- `HLSWindow.init` gives nil for an empty range, a target duration of 0 and a NaN value.
- `HLSMediaPlaylist` with CR LF lines, with no `#EXTM3U`, with no tag, and with `#EXT-X-TARGETDURATION:abc`.
- `PlayTimeText` with each example above.
- `SeekWait` at 0, 19.9 and 20 seconds after a seek, after `audioPlayed()`, and with a second seek at 15.
- `TransportModel` for each source and each `PlaybackState` case.

## Checks

Run these commands from `/home/citizen/build/xcode/rainbrook`:

```bash
swift test --build-system native --filter 'HLSWindowTests|HLSMediaPlaylistTests|PlayTimeTextTests|SeekWaitTests|TransportModelTests'
python3 ~/.agents/skills/asd-ste100/scripts/ste_lint.py --check --no-heuristics docs/tasks/hls-window-task-001-core-window-model.md
```

Without `--build-system native`, the build fails on the BoringSSL headers. Report the test count and each failure.

## Acceptance criteria

### Mechanical

- Each of the five test files exists, and its tests pass with the filter command above.
- `HLSWindow` exposes the effective offset, the clamp, the Back 15 s position, the Go live position and the Go live
  threshold. A test reads each value.
- `TransportModel` exposes the main control and the lock screen commands of each station source. A test reads each
  value.
- No existing file has a change.

### Visual

None in this task. The main session owns the visual criteria of ADR 0035.
