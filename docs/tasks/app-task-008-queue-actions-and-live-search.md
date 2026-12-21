# App task 008: **Play Next**, **Add to Queue**, the kind **Live** of Search and the live items of an artist

- Decision: [ADR 0034](../adr/0034-the-playback-queue.md) §Start, add and remove item 2.
  [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §Search items 1 and 2, §The pages item 1, §A live item and §The
  shared interface rules.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 4, step D.
- Depends on: [app task 004](app-task-004-live-and-library.md) and [app task 005](app-task-005-queue-screen.md),
  committed. No other task runs at the same time.
- Operator choice by the main session, 2026-12-04: a track row gives **Play Next** and **Add to Queue** in a context
  menu and in a swipe from the leading edge. The swipe from the trailing edge stays free.
- Operator choice by the main session, 2026-12-04: each add puts a copy of the item with a new `id` in **Up Next**.
  Then one track can be in **Up Next** two times, and each list row has its own identity.
- Operator choice by the main session, 2026-12-04: the artist page shows the live items of the artist only while
  the listener follows the artist. The Live tab already reads the live items of the followed feeds, and the page uses those
  rows. An artist that is not followed has no live items on its page.
- Operator choice by the main session, 2026-12-04: the section title of the live items on an artist page is
  **Live**. The glossary row "Live, Live item, Live now" covers it.
- Operator choice by the main session, 2026-12-04, after the first run: `RootView.swift` changes in one call only.
  The first run stopped, because the packet did not allow it.
- Operator choice by the main session, 2026-12-04, at the review: two earlier tests of `BrowserSearchTests` get two
  more fixture answers. The kind **All** now reads `view=now` and `view=upcoming` too. The expected kinds of the
  **All** test do not include `live`, because live rows are in `liveRows`. The test checks stay the same.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

A track row of a release page or a playlist page has **Play Next** and **Add to Queue**. Search has the kind **Live**.
It shows the live items of `view=now` and `view=upcoming` whose title or feed title has the query text. A tap on a
live row with a stream plays it. An artist page shows the live items of its followed feeds above its releases.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue item | extend | Rainbrook/Core/PlaybackQueue.swift | Add `withNewID()` to `QueueItem`. Make no other change. |
| Queue moves of the player | reuse | Rainbrook/RadioPlayer.swift | `playNext(_:)` and `addToQueue(_:)` of app task 005. Do not change this file. |
| Live item rows | extend | Rainbrook/Core/LiveTab.swift | Add one static read for Search. It uses the private row map of `rows(_:feeds:client:now:)`, so no second map exists. |
| Search results | extend | Rainbrook/Core/BrowserSearch.swift | Add the kind `live` and its rows. |
| Follows model of the app | extend | Rainbrook/FollowsModel.swift | Add the live rows of one follow from `liveTab` and `followedFeeds`. |
| Live row view | extend | Rainbrook/LiveView.swift | Make `LiveItemLabel` and the play button of `LiveItemsSection` usable by Search and the artist page. Do not make a copy. |
| Track row and artist page | extend | Rainbrook/BrowserPages.swift | The two queue actions on `BrowserTrackRow`, and the **Live** section on an artist page. |
| Search screen | extend | Rainbrook/SearchView.swift | The kind **Live** and its rows. |

## Files to read

- `docs/adr/0034-the-playback-queue.md` §Start, add and remove, `docs/adr/0037-the-musicindex-browser.md` §Search,
  §The pages and §A live item
- `Rainbrook/Core/PlaybackQueue.swift`, `Rainbrook/Core/LiveTab.swift`, `Rainbrook/Core/BrowserSearch.swift`,
  `Rainbrook/Core/BrowserContext.swift`, `Rainbrook/Core/Follows.swift`
- `Rainbrook/FollowsModel.swift`, `Rainbrook/LiveView.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/SearchView.swift`
- `Rainbrook/RootView.swift`: the call of `SearchView` only
- `Rainbrook/RadioPlayer.swift`: `playNext`, `addToQueue` and `playLiveItem` only
- `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`, `Tests/RainbrookCoreTests/LiveTabTests.swift`,
  `Tests/RainbrookCoreTests/BrowserSearchTests.swift`
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/Core/PlaybackQueue.swift` and `Tests/RainbrookCoreTests/PlaybackQueueTests.swift`: `withNewID()` only
- `Rainbrook/Core/LiveTab.swift` and `Tests/RainbrookCoreTests/LiveTabTests.swift`: the Search read only
- `Rainbrook/Core/BrowserSearch.swift` and `Tests/RainbrookCoreTests/BrowserSearchTests.swift`: the kind `live` only
- `Rainbrook/FollowsModel.swift`, `Rainbrook/LiveView.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/SearchView.swift`

## Do not touch

- All documents, `project.pbxproj`, `RadioPlayer.swift`, `TrackInfoModel.swift`, `PlayerView.swift`,
  `QueueView.swift`, `LibraryView.swift`, and each file in `Rainbrook/Core/` that this file does not name.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
// Rainbrook/Core/PlaybackQueue.swift
extension QueueItem {
    /// ADR 0034 §Start, add and remove item 2: a copy with a new identity for Up Next.
    public func withNewID() -> QueueItem
}

// Rainbrook/Core/LiveTab.swift
extension LiveTab {
    /// ADR 0037 §Search item 1: the rows of view=now and view=upcoming whose title or feed title has the text.
    public static func matching(_ text: String, client: MusicIndexClient, now: Double) async throws -> [Row]
}

// Rainbrook/Core/BrowserSearch.swift
// Kind gets the case `live`, after `curators`.
public private(set) var liveRows: [LiveTab.Row]

// Rainbrook/FollowsModel.swift
func liveRows(for follow: Follow) -> [LiveTab.Row]   // liveNow, then startingSoon, of the feeds of the follow
```

## Constraints

- **Play Next** calls `player.playNext(item.withNewID())`. **Add to Queue** calls `player.addToQueue(item.withNewID())`.
  A row with no item has no actions. The context menu and the swipe have the same two buttons, with the symbols
  `text.line.first.and.arrowtriangle.forward` and `text.line.last.and.arrowtriangle.forward`.
- `LiveTab.matching` reads `view=now` and `view=upcoming` with no feed filter. A row matches when its title or its
  feed title contains the trimmed text, with no regard to case and diacritics. Rows of `view=now` come first. The
  section of each row is `.liveNow` or `.startingSoon`, so `showsLiveDot` stays correct.
- `BrowserSearch`: the kind `live` fills `liveRows`. A failed read keeps the earlier `liveRows` and sets
  `isUnavailable`, as the other kinds do (ADR 0037 §The data source item 6). **All** shows the first five live rows.
- Search shows a live row with the live row view of `LiveView.swift`. A row with a stream plays with
  `player.playLiveItem(row)`. A row with no stream has no **Play** (ADR 0037 §A live item item 1). Only a row of
  `.liveNow` shows the dot (ADR 0037 §A live item item 3).
- The artist page of `.artistName` and of `.artistPublisher` shows the section **Live** above the releases while
  `liveRows(for:)` gives a row. Each row uses the same live row view and the same play action.
- Search needs the player for the play action. Give it to `SearchView` through a parameter. In `RootView.swift`,
  change only the call `SearchView()` to `SearchView(player: player)`.
- Each row and each button has a touch target of 44 points. Buttons have title case. Rows have sentence case.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `PlaybackQueueTests`: `withNewID()` gives a different `id` and the same other fields. Two adds of one copy source
   give two rows in `upNext` with different IDs.
2. `LiveTabTests`: `matching` keeps a row whose title matches, a row whose feed title matches, and a match with
   other case and diacritics. It drops a row with no match. Rows of `view=now` come first, with the section
   `.liveNow`.
3. `BrowserSearchTests`: the kind `live` fills `liveRows`. **All** keeps at most five live rows. A failed live read
   keeps the earlier rows and sets `isUnavailable`.
4. `swift test --build-system native` passes. Each earlier test passes with no change.
5. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.
6. The main session checks with `grep` that `LiveItemLabel` has one definition, and that `RadioPlayer.swift` has no
   change.

### Visual

A person must examine these items on an iPhone. Report each item as open.

1. A long press on a track row shows **Play Next** and **Add to Queue**. A swipe from the leading edge shows the same
   two buttons.
2. **Play Next** puts the track at the start of **Up Next**, and **Add to Queue** puts it at the end. One track added
   two times shows two rows.
3. Search with the kind **Live** shows the matching live items. A row of **Live now** has the dot. A tap plays it.
4. The page of a followed artist with a live item shows **Live** above the releases. The page of an artist that is
   not followed has no **Live** section.
5. VoiceOver reads the two actions, and each row and each button has a touch target of 44 points.

## Escalation

Stop and report, with no further change, in these conditions:

- `LiveTab.matching` needs a second row map, or a change of `rows(_:feeds:client:now:)` that changes its result.
- A track row cannot have the swipe and the context menu inside the `List` of a page.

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
