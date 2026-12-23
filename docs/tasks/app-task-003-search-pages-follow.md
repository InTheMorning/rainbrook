# App task 003: Search, the pages and **Follow**

- Decision: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The data source, §Follows items 1 to 3, §Search,
  §The pages items 1 to 4, §The sources of a context items 1 to 3 and §The shared interface rules.
- Plan: [browser and queue plan](../plans/browser-and-queue-phase-plan.md), wave 4, step B.
- Depends on: browser task 002 (`docs/tasks/browser-task-002-follows.md` in commit `4873cdc`), browser task 003 (`docs/tasks/browser-task-003-context.md` in commit `4873cdc`),
  [app task 001](app-task-001-tabs.md) and [app task 002](app-task-002-on-demand-player.md), committed. App task
  005 runs at the same time. The two tasks change different files.
- Operator choice by the main session, 2026-12-04: the kind **Live** of Search and the live items of an artist page
  come with app task 008. App task 004 adds the play of a live item first.
- Operator choice by the main session, 2026-12-04: a release row with `release_kind` `unknown` or null shows the
  type word **Release**. The glossary row "Release" names the group (musicindex commit `4c59721`).
- Operator choice by the main session, 2026-12-04: a tap on a track row of Search opens the page of its release, so
  the listener sees the context before the play.
- ADR 0037 §Search item 4 and plan §Open points: `from` of `GET /v1/artist-names` starts the list at the sort key of
  the text. Stophammer `docs/API.md` at `cf56387` confirms it. So **Artists** shows only the rows whose sort key starts
  with the sort key of the text. The main session records this result in ADR 0037 at the commit.
- Operator choice by the main session, 2026-12-04, at the review: the **Artists** read stops at the first page that
  ends after the sort key of the text, with a maximum of 10 pages. The pages give the context title to
  `playContext`, so app task 008 does not do this step.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The **Search** tab has a search field and the kinds **All**, **Artists**, **Releases**, **Tracks**, **Playlists**
and **Curators**. A row opens a page. The pages are the artist page, the release page, the playlist page and the
curator page. The artist, playlist and curator pages and rows have **Follow**. A release page and a playlist page
show the tracks, and **Play** starts the queue with app task 002. Each tab can open these pages, so app task 004
can open them from **Live** and **Library**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| API client, routes and decoders | extend | Rainbrook/Core/MusicIndexAPI.swift | Rename `SearchKind.albums` to `releases`. Add `releaseKind` (`release_kind`) and `medium` to `SearchRow`. Make no other change. |
| Follow list and its file | reuse | Rainbrook/Core/Follows.swift | `Follow`, `FollowList` and `FollowFileStore`. |
| Context of a release and a playlist | reuse | Rainbrook/Core/BrowserContext.swift | `BrowserContext.load` gives the rows, `items` and `canPlay`. |
| Queue start | reuse | Rainbrook/RadioPlayer.swift | `playContext(_:at:)` of app task 002. Do not change this file. |
| Duration text | reuse | Rainbrook/Core/PlayTimeText.swift | The duration of a track row. |
| Tab roots and navigation stacks | extend | Rainbrook/RootView.swift | The path type changes to `[BrowserRoute]`, the **Search** root shows `SearchView`, and the root view owns the follows model. |
| Search model | new | Rainbrook/Core/BrowserSearch.swift | Searched Rainbrook/Core/ and ~/build/musicindex-lib on 2026-12-04. No type reads search results or groups them by kind. musicindex-lib has no Swift code. |
| Page routes | new | Rainbrook/Core/BrowserRoute.swift | Searched Rainbrook/ and Rainbrook/Core/ on 2026-12-04. No navigation value exists. The tabs keep a path of `String`. |
| Follows model of the app | new | Rainbrook/FollowsModel.swift | Searched Rainbrook/ on 2026-12-04. No app object loads or saves the follows. |
| Search screen | new | Rainbrook/SearchView.swift | Searched Rainbrook/ on 2026-12-04. No search screen exists. |
| Pages and the Follow button | new | Rainbrook/BrowserPages.swift | Searched Rainbrook/ on 2026-12-04. No page of an artist, a release, a playlist or a curator exists. |

## Files to read

- `docs/adr/0037-the-musicindex-browser.md` (all)
- Stophammer `~/build/stophammer/docs/API.md`: `GET /v1/search` (the parameters and the result fields near line 2540),
  `GET /v1/artist-names` (near line 1590 to 1640) and the sort key of ADR 0090 (near line 1567). Read
  `~/build/stophammer/docs/adr/` for ADR 0090 if the sort key needs more detail.
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/Core/Follows.swift`, `Rainbrook/Core/BrowserContext.swift`,
  `Rainbrook/Core/PlayTimeText.swift`, `Rainbrook/Core/PlaybackQueue.swift`
- `Rainbrook/RootView.swift`, `Rainbrook/RadioPlayer.swift` (`playContext` only), `Rainbrook/PlaybackLogStore.swift`
  for the form of an Application Support file
- `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`, `Tests/RainbrookCoreTests/FakeMusicIndexHTTP.swift` (or the
  file that holds the fake) and `Tests/RainbrookCoreTests/Vectors/musicindex/`
- `~/.agents/skills/swiftui-specialist/SKILL.md` if it exists

## Files to change

- `Rainbrook/Core/MusicIndexAPI.swift` and `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`: the rename and the
  two fields only
- `Rainbrook/Core/BrowserSearch.swift` and `Tests/RainbrookCoreTests/BrowserSearchTests.swift` (new)
- `Rainbrook/Core/BrowserRoute.swift` and `Tests/RainbrookCoreTests/BrowserRouteTests.swift` (new)
- `Rainbrook/FollowsModel.swift`, `Rainbrook/SearchView.swift` and `Rainbrook/BrowserPages.swift` (new)
- `Rainbrook/RootView.swift`: the path type, the **Search** root and the follows model only
- A new fixture in `Tests/RainbrookCoreTests/Vectors/musicindex/` if a test needs a search answer with
  `release_kind`. Copy the example of `docs/API.md` and record the stophammer commit in the test.

## Do not touch

- All documents, `project.pbxproj`, `RadioPlayer.swift`, `PlayerView.swift`, `TrackInfoModel.swift`,
  `SettingsView.swift`, and each file in `Rainbrook/Core/` that this file does not name.
- The **Live** and **Library** roots. App task 004 fills them.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0037 §The pages: one page that a row opens.
public enum BrowserRoute: Hashable, Sendable {
    case artistName(key: String, name: String)
    case artistPublisher(feedGuid: String, name: String)
    case release(feedGuid: String, title: String)
    case playlist(feedGuid: String, title: String)
    case curator(feedGuid: String, name: String)
    /// The follow of the page, or nil for a release (ADR 0037 §Follows item 3).
    public var follow: Follow? { get }
}

/// ADR 0037 §Search.
public struct BrowserSearch: Sendable {
    public enum Kind: CaseIterable, Sendable { case all, artists, releases, tracks, playlists, curators }
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: String
        public let kind: Kind               // never `all`
        public let typeWord: String         // "Artist", "Album", "EP", "Single", "Release", "Track", "Playlist", "Curator"
        public let title: String
        public let subtitle: String?        // the artist of a release or a track
        public let imageURL: URL?
        public let route: BrowserRoute
    }
    public static let allRowLimit = 5
    public private(set) var rows: [Kind: [Row]] = [:]
    public private(set) var isUnavailable = false
    public init()
    /// Reads the kind, or each kind for `all`. A failed read keeps the rows of the last read of that kind.
    public mutating func search(_ text: String, kind: Kind, client: MusicIndexClient, now: Double) async
    /// The rows to show for a kind. `all` gives the first five rows of each kind, in the sequence of `Kind`.
    public func shown(_ kind: Kind) -> [Row]
    /// The sort key of stophammer `docs/API.md` (ADR 0090), for the filter of **Artists**.
    public static func sortKey(_ text: String) -> String
}
```

## Constraints

- One `MusicIndexClient` for the app, so the stop after a 429 applies to each browser read (ADR 0037 §The data
  source item 4). Keep it in `FollowsModel` or in one static value of a new app file, and pass it to each page.
- `FollowsModel` is a `@MainActor` `ObservableObject`. It loads the `FollowList` from `FollowFileStore` with the file
  `Rainbrook/follows.json` in the Application Support folder, and saves after each change. `RootView` owns it with
  `@StateObject` and gives it to each tab with `.environmentObject`.
- Each tab path is `[BrowserRoute]`. One view modifier gives `.navigationDestination(for: BrowserRoute.self)` with the
  page of each case. Put it on the root of each of the three tabs, so app task 004 needs no new destination.
- `SearchView` has `.searchable`, and a segmented control or a horizontal row of the kinds. A read starts when the
  text has not changed for 0.5 s, and the text is not empty after a trim. A new read cancels the read before it.
- **Artists**: `GET /v1/artist-names` with `from`. Keep only the rows whose `sortKey(sort_name)` starts with
  `sortKey(text)`. A row with `kind` `name` gives `.artistName`, and a row with `kind` `publisher` gives
  `.artistPublisher` with its `feed_guid`. If `docs/API.md` gives another `kind` value, skip the row and report.
- **Releases**, **Playlists**, **Curators** and **Tracks** use `GET /v1/search` with the kinds of ADR 0037 §Search
  item 1. A track row opens the release page of its `feed_guid`.
- The type word of a release row is **Album**, **EP** or **Single** from `release_kind`, else **Release**.
- **All** reads the five kinds and shows the first five rows of each kind under the name of the kind.
- A row for an artist, a playlist or a curator has **Follow**. The pressed state shows **Following**. A second tap
  removes the follow. The button keeps one width in both states, so it does not move (ADR 0037 §Visual).
- The artist page of `.artistName` shows the releases of `GET /v1/feeds/by-name?artist_key=KEY`. The artist page of
  `.artistPublisher` shows the feeds of the publisher rows with the direction `publisher_to_music`. Both have
  **Follow**. App task 008 adds the live items to this page.
- The release page and the playlist page use `BrowserContext.load`. Each track row shows its title and its duration
  with `PlayTimeText.text`. A row with no `item` shows in the secondary style and cannot play (ADR 0037 §The sources of
  a context item 3). **Play** calls `player.playContext(context.items, at: 0)`. A tap on a row that can play calls
  `player.playContext(context.items, at: row.contextIndex)`. With no row that can play, the page has no **Play**.
  The playlist page has **Follow**.
- The curator page shows the playlists of the publisher rows with the direction `publisher_to_playlist`, and has
  **Follow**.
- When a read fails, the screen keeps its rows and shows one line: "musicindex is not available" (ADR 0037 §The data
  source item 6).
- ADR 0037 §The shared interface rules: each row and each button has a touch target of 44 points. Buttons have title
  case and rows have sentence case. An empty search tells the listener what to type, for example "Type the name of
  an artist, a release or a playlist." A search with no result says "No results for" and the text.
- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names ADR 0037 and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `MusicIndexAPITests`: the search route of `.releases` gives `type=feed` and `medium=music`. A search row decodes
   `release_kind` and `medium`.
2. `BrowserSearchTests`: **Artists** keeps a row whose sort key starts with the text, and removes a row after it.
   The sort key of "The Beatles" and "beatles" agree with `docs/API.md`, as the test cites it.
3. `BrowserSearchTests`: **All** gives a maximum of five rows of each kind, in the sequence of `Kind`.
4. `BrowserSearchTests`: the type word of `album`, `ep`, `single`, `unknown` and null is **Album**, **EP**,
   **Single**, **Release** and **Release**.
5. `BrowserSearchTests`: a failed read keeps the rows of the last read and sets `isUnavailable`. The next good read
   clears it.
6. `BrowserRouteTests`: `follow` gives the kind and the key of ADR 0037 §Follows item 3 for each case, and nil for a
   release.
7. `swift test --build-system native` passes.
8. `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open.

1. A search for an artist shows rows in **All** and in each kind. Each row shows its type word.
2. **Follow** changes to **Following** and back. The button does not move. Both states read clearly in dark mode.
3. An album page shows the tracks with durations. A track that cannot play is gray. **Play** starts the first track,
   and the mini player shows it.
4. A playlist page plays its entries in feed order.
5. A tap on the current tab, on a page, goes back to the root (app task 001 visual item 2).
6. With no network, the screen keeps its rows and shows "musicindex is not available".
7. Each row and each button has a touch target of 44 points.

## Escalation

Stop and report, with no further change, in these conditions:

- `docs/API.md` does not give the sort key in a form that Core can make.
- The publisher rows of a feed do not give the direction `publisher_to_music` or `publisher_to_playlist`.
- A page needs a change of `RadioPlayer` or of a Core file that this file does not name.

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
