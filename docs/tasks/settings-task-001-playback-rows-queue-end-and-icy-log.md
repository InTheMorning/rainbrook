# Settings task 001: The Playback rows, At end of queue and the ICY log

- Status: code done. The gate passed with 818 tests. The visual criteria are open.
- Owner decisions: [ADR 0034](../adr/0034-the-playback-queue.md) §The end of the queue items 2 and 3,
  [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 22 and 23, and
  [ADR 0022](../adr/0022-playback-log-and-artwork-retry.md) §The playback log. The three records are revised in
  place on 2026-12-07.
- Source: Findings 1, 2 and 3 of the [manual check of 2026-12-07](../reviews/2026-12-07-manual-check-findings.md).
- Operator choice, 2026-12-07: the switch **Then play the station** becomes the setting **At end of queue**, with
  **Stop**, **Play selected station** and **Repeat**. Each Playback row gets one line below its name. An ICY line
  goes into the playback log only when it is not a repeat.

## Rules For The Delegate

- Do not commit. Leave each change in the working tree and report it. The main session reads the diff, runs the
  checks and makes the commit.
- Write each code comment in Simplified Technical English. The skill is
  `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not change a file in `docs/`. Do not add a file to `Rainbrook.xcodeproj`. The build uses `Package.swift`.
- Do not make an architecture decision. If a rule of this task does not fit the code, stop and report.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue setting store | extend | Rainbrook/Core/QueueSettings.swift | Replace `thenPlayStation` with `endAction`, and move the stored switch value. |
| Queue | extend | Rainbrook/Core/PlaybackQueue.swift | Add `restartContext()` for **Repeat**. |
| End of the queue in the player | extend | Rainbrook/RadioPlayer.swift | `nextTrack()` at `.endOfQueue` reads `endAction`. |
| Playback screen | extend | Rainbrook/PlaybackSettingsView.swift | One picker in place of the switch, and one line below each row name. |
| ICY log line | new | Rainbrook/Core/IcyLogLine.swift | Searched Rainbrook/Core/ and Rainbrook/TrackInfoModel.swift on 2026-12-07. The ICY line is made inline in `TrackInfoModel.icyTextChanged`, and no Core type can test it. |
| ICY log in the track info | extend | Rainbrook/TrackInfoModel.swift | `icyTextChanged` writes the line from `IcyLogLine`, and each new `IcySync` resets it. |

## Files to read

- `Rainbrook/Core/QueueSettings.swift` and `Tests/RainbrookCoreTests/QueueSettingsTests.swift`
- `Rainbrook/Core/PlaybackQueue.swift`, the functions `advance()` and `recordCurrent()`, and
  `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`
- `Rainbrook/RadioPlayer.swift`, the function `nextTrack()` near line 317
- `Rainbrook/PlaybackSettingsView.swift`
- `Rainbrook/TrackInfoModel.swift`, the function `icyTextChanged` near line 903 and the two lines
  `sync = IcySync()` near lines 344 and 358
- `docs/adr/0034-the-playback-queue.md` §The end of the queue

## The changes

### 1. `QueueSettings`

```swift
public enum QueueEndAction: String, CaseIterable, Sendable {
    case stop, playStation, repeatContext
    public var label: String   // "Stop", "Play selected station", "Repeat"
}

public struct QueueSettings {
    public static let endActionKey = "rainbrook.queue.endAction"
    public static let thenPlayStationKey = "rainbrook.queue.thenPlayStation"   // the earlier switch
    public var endAction: QueueEndAction { get nonmutating set }
}
```

- `endAction` reads `endActionKey`. With no stored value, it reads the earlier switch one time: a stored `true`
  gives `.playStation`, and other values give `.stop`. It then stores the result in `endActionKey` and removes
  `thenPlayStationKey` (ADR 0034 item 3).
- An unknown stored text gives `.stop`.
- Delete the property `thenPlayStation`.

### 2. `PlaybackQueue.restartContext()`

```swift
/// ADR 0034 §The end of the queue item 2, **Repeat**.
@discardableResult
public mutating func restartContext() -> QueueItem?
```

- With an empty context, it changes nothing and gives nil.
- Else it records the current item in the history, as `advance()` does. It sets the context position to 0, the
  current item to the first context item, the origin to `.context` and `resumeSeconds` to 0. It gives that item.

### 3. `RadioPlayer.nextTrack()`

At `.endOfQueue`, use a `switch` on `QueueSettings().endAction`:

- `.playStation`: keep the present code for a selected station. With no selected station, use the code for `.stop`.
- `.repeatContext`: if `queue.restartContext()` gives an item, save the queue as `advance()` callers do, then call
  `startTrack()`. Else use the code for `.stop`.
- `.stop`: the present stop code.

### 4. `PlaybackSettingsView`

- Replace the switch with a `Picker` with the name "At end of queue" and the three labels of `QueueEndAction`.
  Store each change at once, as the other rows do. Use the identifier `queueEndPicker`.
- Give each row a second `Text` in its label, below the name. SwiftUI shows it as a secondary line:

| Row | Line below the name |
| --- | --- |
| Chime while connecting | Plays a sound until the stream starts. |
| At end of queue | What plays after the last track of the queue. |
| Download what you add | Downloads each release and track that you add to the Library. |
| Stream quality | Sets one fixed bitrate for HLS streams. Applies at the next Play. |
| HLS buffer | A larger buffer survives a longer network gap, but you hear the stream later. Applies at the next Play. |

- Delete the footer of the section.

### 5. `IcyLogLine` and `TrackInfoModel`

```swift
/// ADR 0022 §The playback log: one log line for each ICY text that is not a repeat.
public struct IcyLogLine {
    public init()
    /// Gives the log line, or nil when the text and the segment play ID are equal to the last ICY text.
    public mutating func line(for icy: IcyText) -> String?
}
```

- The line is the same text as now: `"ICY: \(text), segment \(playId ?? "null")"` with a segment frame, else
  `"ICY: \(text)"`.
- `TrackInfoModel` keeps one `IcyLogLine`. `icyTextChanged` records the line only when it is not nil. Each line
  `sync = IcySync()` also makes a new `IcyLogLine`, so a new stream logs its first ICY text again.
- The sync still gets each ICY text. Only the log line changes.

## Acceptance criteria

### Mechanical

1. `QueueSettingsTests`: the default is `.stop`. Each value persists. A stored switch `true` gives `.playStation`,
   and `false` gives `.stop`. After the move, `thenPlayStationKey` has no value. An unknown text gives `.stop`.
2. `PlaybackQueueTests`: `restartContext()` on an empty context gives nil and changes nothing. On a context of
   three items at its end, it gives the first item, the position is 0, the origin is `.context`, and the history
   gets the last item.
3. `IcyLogLineTests`: the first text gives a line. The same text and the same play ID give nil. The same text with
   a different play ID gives a line. A different text gives a line. A new `IcyLogLine` gives a line again.
4. `grep -rn thenPlayStation Rainbrook Tests` finds only `thenPlayStationKey` in `QueueSettings.swift` and in its
   tests.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a person on the iPhone. Report each check as open.

1. The Playback screen shows each row with its line below the name, and no footer.
2. **At end of queue** shows **Stop**, **Play selected station** and **Repeat**.
3. At the end of the queue, each option does what ADR 0034 §The end of the queue item 2 states.
4. The playback log of an HLS live item shows an ICY line only when the text or the segment changes.

## Checks

Run `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` from the repository root. Report the test count and each failure.
