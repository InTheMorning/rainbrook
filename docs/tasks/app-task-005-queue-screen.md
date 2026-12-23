# App task 005: The queue screen and **Then play the station**

- Decision: [ADR 0034](../adr/0034-the-playback-queue.md) §The parts of the queue, §Start, add and remove items 2
  to 4, §The end of the queue item 2, §The words and §The shared interface rules.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 4, step B.
- Depends on: queue task 001 (`docs/tasks/queue-task-001-playback-queue.md` in commit `4873cdc`) and
  [app task 002](app-task-002-on-demand-player.md), committed. App task 003 runs at the same time. The two tasks
  change different files.
- Operator choice by the main session, 2026-12-04: **Play Next** and **Add to Queue** on a track row come with app
  task 008. App task 003 makes the track rows at the same time as this task, and two tasks do not change one file at
  the same time. This task gives the player functions that those rows call.
- Operator choice by the main session, 2026-12-04: the queue keeps the title of its context, so the screen can show
  **Playing from** and the title. App task 008 gives the title from the pages.
- Operator choice by the main session, 2026-12-04, at the review: when **Then play the station** starts the station,
  the queue is also marked as ended. Then a later Play of the queue starts the track at 0 s. The drag handle has the
  VoiceOver label "Reorder".
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The player screen opens a queue screen. It shows the current item, **Up Next**, the remaining items of the context below
**Playing from**, and **History**. The listener can reorder **Up Next**, remove an item from it and **Clear** it.
Settings has the switch **Then play the station**. When it is on, the selected station starts at the end of the
queue.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue | extend | Rainbrook/Core/PlaybackQueue.swift | Add `contextTitle`, with a decode that accepts a file with no such key. Make no other change. |
| Queue moves of the player | extend | Rainbrook/RadioPlayer.swift | Add the functions of "The API". Each one changes `queue` and saves it as app task 002 does. |
| Setting in `UserDefaults` | extend | Rainbrook/Core/StreamSettingsDraft.swift | Add `thenPlayStation`, as `chimeEnabled` is. |
| Setting store | new | Rainbrook/Core/QueueSettings.swift | Searched Rainbrook/Core/ on 2026-12-04. `ChimeSetting` keeps one other value. A new type keeps the queue setting apart, in the same form. |
| Settings screen | extend | Rainbrook/SettingsView.swift | Add one `Toggle` and its save, in the form of **Chime while connecting**. |
| Player screen | extend | Rainbrook/PlayerView.swift | Add one toolbar button that opens the queue screen. |
| Duration text | reuse | Rainbrook/Core/PlayTimeText.swift | The duration of a row. |
| Queue screen | new | Rainbrook/QueueView.swift | Searched Rainbrook/ on 2026-12-04. No list of queue items exists. |

## Files to read

- `docs/adr/0034-the-playback-queue.md` (all)
- `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/TransportModel.swift` (`next(in:)`),
  `Rainbrook/Core/StreamSettingsDraft.swift`, the file of `ChimeSetting`
- `Rainbrook/RadioPlayer.swift`: the queue path of app task 002, the end of the queue and `playFromControls`
- `Rainbrook/SettingsView.swift`, `Rainbrook/PlayerView.swift`
- `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`, `Tests/RainbrookCoreTests/StreamSettingsDraftTests.swift` if
  it exists
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/Core/PlaybackQueue.swift` and `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`: `contextTitle` only
- `Rainbrook/Core/QueueSettings.swift` and `Tests/RainbrookCoreTests/QueueSettingsTests.swift` (new)
- `Rainbrook/Core/StreamSettingsDraft.swift` and its tests: the new field only
- `Rainbrook/RadioPlayer.swift`: the functions of "The API" and the end of the queue only
- `Rainbrook/SettingsView.swift`: the switch only
- `Rainbrook/PlayerView.swift`: the queue button and its sheet only
- `Rainbrook/QueueView.swift` (new)

## Do not touch

- All documents, `project.pbxproj`, `RootView.swift`, `TrackInfoModel.swift`, `SearchView.swift`,
  `BrowserPages.swift`, `FollowsModel.swift`, and each file in `Rainbrook/Core/` that this file does not name.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
// Rainbrook/Core/PlaybackQueue.swift
public private(set) var contextTitle: String?
public mutating func startContext(_ items: [QueueItem], at index: Int, title: String? = nil)

// Rainbrook/Core/QueueSettings.swift
/// ADR 0034 §The end of the queue item 2.
public struct QueueSettings {
    public static let thenPlayStationKey = "rainbrook.queue.thenPlayStation"
    public init(defaults: UserDefaults = .standard)
    public var thenPlayStation: Bool { get nonmutating set }   // default false
}

// Rainbrook/RadioPlayer.swift
func playContext(_ items: [QueueItem], at index: Int, title: String? = nil)
func playNext(_ item: QueueItem)
func addToQueue(_ item: QueueItem)
func moveUpNext(from source: IndexSet, to destination: Int)
func removeUpNext(at offsets: IndexSet)
func clearUpNext()
```

Keep the call `playContext(items, at: index)` of app task 003 valid.

## Constraints

- At `.endOfQueue`, when `QueueSettings().thenPlayStation` is true and a station is selected, the player starts the
  station as **Play** of the station path does. Else it does what app task 002 does. The queue stays (ADR 0034 §A
  station and a live item item 2).
- The queue screen opens in a sheet from a toolbar button of `PlayerView` with `list.bullet` and the label
  **Up Next**. The button shows only when `player.queue.current` is not nil.
- The sections, from the top:
  - the current item, with its title, its artist and its duration.
  - **Up Next**, with **Clear** at the right side of the section header. **Clear** shows only when **Up Next** has
    an item.
  - **Playing from**, followed by `contextTitle` when it is not nil: the context items after the current position.
  - **History**: the items of `queue.history`, newest first.
- A row shows the title, the artist in the secondary style and the duration with `PlayTimeText.text`. Rows have
  sentence case. Buttons have title case.
- **Up Next** reorder: the drag handle is at the left side of the row, and a reorder shows an insertion line
  (musicindex ADR 0080 R-LIST-2 and R-LIST-3). A swipe removes a row. Each reorder and each removal calls the player
  function.
- An empty **Up Next** shows one line: "Play Next and Add to Queue put a track here." (musicindex ADR 0026
  R-EMPTY-1).
- Each row and each button has a touch target of 44 points.
- The switch **Then play the station** is in the section of **Chime while connecting**, below it. It uses the draft
  and the save of that section.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0034 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PlaybackQueueTests`: `startContext` with a title keeps it. A new context with no title clears it. A queue file
   with no `contextTitle` key decodes with nil. Each earlier test passes with no change.
2. `QueueSettingsTests`: the default is false. A set value reads back from the same `UserDefaults` suite.
3. The test of `StreamSettingsDraft` covers `thenPlayStation`.
4. `swift test --build-system native` passes.
5. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

A person must examine these items on an iPhone after app task 008 adds **Play Next** and **Add to Queue**. Report
each item as open.

1. The queue screen shows the current item, **Up Next**, **Playing from** with the title, and **History**.
2. A drag by the left handle reorders **Up Next** and shows an insertion line. A swipe removes a row. **Clear**
   removes all rows of **Up Next**, and the context stays.
3. An empty **Up Next** shows the line of the constraints.
4. With **Then play the station** on, the station starts after the last track. With it off, playback stops on the
   last track.
5. Each row and each button has a touch target of 44 points, and VoiceOver reads each label.

## Escalation

Stop and report, with no further change, in these conditions:

- SwiftUI on iOS 17 cannot put the drag handle at the left side of the row with an insertion line.
- The end of the queue cannot start the station without a change of the station path.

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
