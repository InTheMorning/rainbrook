# Page Header Task 001: The Page Header Of musicindex ADR 0142

- Owner: musicindex ADR 0142 R-PAGEHEADER-1 to R-PAGEHEADER-7, in `../musicindex/docs/adr/`. The lib side is
  musicindex-lib api task 031, commits `6da495e` and `2caa18e`.
- Source: `research_notes/ui-design/page-header-brief.md` in `../musicindex-research`.
- Requester: the orchestrator session, 2026-12-12.
- The main session already changed `scripts/build-musicindex-ffi.sh` to `lib_revision=2caa18e` and built
  `Vendor/musicindex-ffi`. Do not change the pin.

## Goal

The release page, the artist page, the public playlist page, the curator page, the personal playlist page and the
private release page get the header of ADR 0142. The app calls the new lib API. The lib deleted the enum
`PageAction` and the function `pageDateText`. Change each call site.

## Files

Read:

- `../musicindex/docs/adr/0142-the-page-header-of-the-phone-apps.md` (all of it)
- `../musicindex-lib/docs/tasks/api-task-031.md` (the API and the operator decisions in §Review)
- `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`: `PageActions`, `PagePlay`, `PageRightIcon`,
  `PageMenuItem`, `FeedPageHeader`, `FeedPageView`, `PageFooter`, `PageMetadataLine`, `PageLineDate`,
  `PageDatePart`, `ArtistRelease`, and the functions `pageActions`, `pageMetadataText`, `artistMetadataLine`,
  `playlistMetadataLine`, `pageTotalText`, `shuffleOrder`, `artistPlayItems`
- `Rainbrook/PageHeaderView.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/PersonalPlaylistPage.swift`,
  `Rainbrook/PrivateReleasePage.swift`, `Rainbrook/MoreSheet.swift`, `Rainbrook/ListControls.swift`
- `Rainbrook/Core/TrackDateText.swift` (the date formatter pattern), `Rainbrook/Core/TrackSection.swift`
- `Tests/RainbrookCoreTests/ItemRowTests.swift`, `Tests/RainbrookCoreTests/TrackSectionTests.swift`

Change:

- `Rainbrook/PageHeaderView.swift`, `Rainbrook/BrowserPages.swift`, `Rainbrook/PersonalPlaylistPage.swift`,
  `Rainbrook/PrivateReleasePage.swift`
- `Rainbrook/Core/PageHeaderText.swift` (new)
- `Tests/RainbrookCoreTests/PageHeaderTextTests.swift` (new)
- Other files only when the compiler or an existing test needs it. Report each one.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page header view | extend | Rainbrook/PageHeaderView.swift | The one header of each page. It gets the new parts. Keep `PageHeaderGlow`. |
| Page actions and menu | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `pageActions` gives the row and the ⋯ items (R-PAGEHEADER-5). |
| More sheet and track actions | reuse | Rainbrook/MoreSheet.swift | `act(_:rows:anchorID:)` of each page does Play Next, Add to Queue, Download and Add to Playlist. The ⋯ items call it. |
| Follow button | extend | Rainbrook/BrowserPages.swift | `BrowserFollowButton` gets a circular form with an icon only. |
| State icon picture | reuse | Rainbrook/ListControls.swift | `LibraryStatePicture` and `libraryItemTap` give the right icon of a release. |
| Date formatter | extend | Rainbrook/Core/TrackDateText.swift | The `DateFormatter` pattern with a locale. The new file uses the same pattern with the time zone of the reader. |
| Feed page runner | reuse | Rainbrook/Core/SearchListRunner.swift | `ListRunner<FeedPage>` and `openPage` read the release pages of an artist for Play and Shuffle. |
| Page title view model | new | Rainbrook/Core/PageHeaderText.swift | Searched `Rainbrook/Core` and `Rainbrook/*.swift` on 2026-12-12: no code gives a bar title that depends on the scroll position. |

## Design

### 1. Core (`Rainbrook/Core/PageHeaderText.swift`, Linux-tested, no SwiftUI)

```swift
public enum PageHeaderText {
    /// R-PAGEHEADER-5 item 4 and ADR 0085 R-DATE-1 item 1: the short date in the language and the time zone of the
    /// reader. `.year` gives "2025". `.monthYear` gives "Dec 2025" in en_US. The full date gives "Dec 5, 2025" in
    /// en_US and "5 Dec 2025" in en_GB.
    public static func date(unixSecs: Int64, part: PageDatePart?, locale: Locale = .current,
                            timeZone: TimeZone = .current) -> String
    /// The metadata line: calls `pageMetadataText(line:dateText:)` with the formatted date of `line.date`.
    public static func metadata(_ line: PageMetadataLine, locale: Locale = .current,
                                timeZone: TimeZone = .current) -> String
    /// R-PAGEHEADER-1 item 2: the bar title is nil while the header title is in view.
    public static func barTitle(pageTitle: String, headerTitleVisible: Bool) -> String?
}
```

- `date` uses `DateFormatter` with `setLocalizedDateFormatFromTemplate`: `"y"` for `.year`, `"MMMy"` for
  `.monthYear`, and `"yMMMd"` when `part` is nil (the footer date). Set the calendar to Gregorian, and set the
  locale and the time zone from the arguments.

### 2. Top bar (R-PAGEHEADER-1)

- Each page of this task sets `.toolbarRole(.editor)`, so the back arrow has no text.
- Each page sets `.navigationTitle(PageHeaderText.barTitle(...) ?? "")` with `.navigationBarTitleDisplayMode(.inline)`.
  The header title reports its visibility with `onScrollVisibilityChange` or `onGeometryChange` in the scroll view.
  A page that does not scroll shows no bar title.
- ⋯ is a `ToolbarItem(placement: .topBarTrailing)` with a `Menu` and the label `Image(systemName: "ellipsis")`,
  accessibility label "More". The items are `header.actions.menu` in sequence (or `pageActions(...)` before the
  first answer, as today):
  - `playNext`, `addToQueue`, `download`, `addToPlaylist`: call the page action on all rows, as the old **More**
    sheet did with `moreAnchor == nil`.
  - `autoBoost`: the title `overrideTitle`, opens the override sheet. `supportLinks`: opens the support links
    sheet. `select`: starts the selection. `reverseOrder`: toggles `reversed`, with the title of
    `TrackSection.reverseName`.
  - `share`: show no item. Neither musicindex-lib nor musicindex.org gives a page URL now. This is a main session
    choice; it is open.
- With an active selection, the bar shows the toggle-all button of the selection in place of ⋯, as the old section
  header did.

### 3. Header (R-PAGEHEADER-2, R-PAGEHEADER-3, R-PAGEHEADER-6)

`PageHeaderView` gets these inputs in place of `typeWord` and the `actions` view builder: `metadata: String?`,
`description: String?`, and an action row view (`left`, `center`, `right`) or an equivalent. From top to bottom:

1. The artwork, 160 pt, centered. A circle for an artist and a curator, as today.
2. The title, centered, `.title2.bold()`, header trait.
3. The subtitle (release artist or curator) in the accent color with no underline. A link opens its route. No line on
   an artist page.
4. The metadata line in the secondary color, when it is not nil.
5. The action row: a circular Shuffle button (`shuffle`) at the left, a large Play button (`play.fill` and the text
   "Play", `.borderedProminent`) in the center, and the right icon. Circular buttons are 44 pt or more, icon only, with
   an accessibility label ("Shuffle", "Follow"/"Following", and for the release state icon `libraryItemWord(state:)`).
   - `PagePlay.available`: both enabled. `.notAvailable`: both disabled, same positions. `.none`: no Play and no
     Shuffle; the right icon only.
   - `PageRightIcon.library`: the release state icon (`LibraryStatePicture`) in a circle. A tap does
     `libraryItemTap(state:)`, as `ReleaseLibraryAction` does now. Delete `ReleaseLibraryAction` if no code uses it.
   - `PageRightIcon.follow`: the circular form of `BrowserFollowButton` (`plus` / `checkmark`).
   - nil: keep the space, so that Play stays in the center.
6. The description (R-PAGEHEADER-6): `header.description`, at most two lines, secondary color. When the text is
   longer than two lines, "MORE" shows at the end of the second line. A tap on the text or on MORE opens a sheet with
   a close button, the page title and the full text in a `ScrollView`. With no description, nothing shows.

Delete the type dot, the type line and the horizontal `ScrollView` of buttons.

### 4. Per page

- Release and public playlist (`BrowserPage`): metadata `header.metadataLine`; description `header.description`;
  row from `header.actions`.
- Artist (`BrowserPage`, artist routes): metadata `artistMetadataLine(releases:)` with the count of release links
  when the list is complete (`artistView?.hasMore == false`), else nil (gives "Artist"). Play and Shuffle are
  available when the page has one or more release links. A tap opens one `ListRunner<FeedPage>` for each release
  link, waits for each page to give its rows (or a failure, which adds nothing), and calls
  `artistPlayItems(releases:)` with `ArtistRelease(releaseDate: view.release?.releaseDate, items: view.items)`.
  Then Play starts at 0, and Shuffle starts the `shuffleOrder` sequence. While it loads, Play shows a
  `ProgressView` and both buttons are disabled. Close each runner after use.
- Curator: `PagePlay.none`, Follow only.
- Personal playlist: `pageActions(kind: .personalPlaylist, ...)`; metadata `playlistMetadataLine(updated: nil)`
  ("Playlist"), because a personal playlist has only a creation date. Main session choice, open.
- Private release: the new header with metadata `release.typeWord`, Shuffle, Play and the state icon of the release
  as the right icon. Its old More button moves to ⋯ and opens its existing More sheet. Keep its other toolbar items.
- Shuffle on each page: `shuffleOrder(count: UInt32(items.count), seed: UInt64.random(in: .min ... .max))`, then
  `player.playContext(items in that sequence, at: 0, title:)`.

### 5. Under the list (R-PAGEHEADER-4)

- Delete the "Tracks" section header with Select and the reverse button from `PageTracksSection` and the personal
  playlist page. Keep "Show all".
- After the last row, in the secondary color: on a release, `PageHeaderText.date(unixSecs: footer.date, part: nil)`
  on line 1 when `footer.date` is not nil, then `footer.total`. On a public playlist, `footer.total`. On a personal
  playlist, `pageTotalText(durations:)` of the entry durations. On a private release, `pageTotalText` of its tracks.
  Keep the text of `TrackSection.footer(hasGrayTrack:)` under it.

## Acceptance Criteria

Mechanical:

1. `PageHeaderTextTests`: the fixed time 1764892800 (2025-12-05 00:00 UTC) with time zone UTC gives "Dec 5, 2025" in
   `en_US` and "5 Dec 2025" in `en_GB` (ADR 0142 app check 7). The same time gives "2025" for `.year` and "Dec 2025"
   for `.monthYear` in `en_US`. A time near midnight gives the date of the time zone of the reader (two time zones,
   two days).
2. `PageHeaderTextTests`: `barTitle` gives nil while the header title is in view and the page title after it is out
   of view (ADR 0142 app check 6).
3. `PageHeaderTextTests`: `metadata` gives "Album · 2025" and "Playlist · updated Dec 2025" in `en_US`, UTC.
4. No Swift file uses `PageAction`, `pageDateText` or `typeWord:` of `PageHeaderView`.
5. The gate passes: `MUSICINDEX_LIB=/home/citizen/build/musicindex-lib
   MUSICINDEX_ASSETS=/home/citizen/build/musicindex-assets APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`. It builds
   the iPhone app with xtool, so a SwiftUI error fails it.

Visual (the main session checks them on a simulator; the delegate does not):

1. The title shows one time at the top of a release page.
2. Shuffle, Play and the right icon are on one line, with Play in the center.
3. The date and the total time show under the last row.
4. The description shows two lines with MORE, and a tap opens the sheet.

## Rules For The Delegate

- Write prose (comments) in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave the change in the working tree. Only the main session commits.
- Do not change files in other repositories. Do not change `scripts/build-musicindex-ffi.sh`.
- Build output stays in `.build/` of this repository, on disk. Do not put build output in `/tmp` or `$TMPDIR`.
- The gate overwrites `xtool/Rainbrook.app`. That is expected; the main session restores it.
- Do not touch the untracked `.claude/` folder.
- Do not make an architecture choice that this file does not give. Stop and report it.

## Report

The delegate reports the changed files, the gate result with the test count, and each point where it did not follow
this file.

## Review

- Independent review: `gpt-6-astra -e high`, 2026-12-12. It found three defects. The main session corrected them:
  - Artist Play used only the loaded part of the artist list. `artistReleaseGuids()` now loads each page of the
    list before Play starts.
  - The ⋯ menu showed "Reverse order" for a list that cannot reverse. `PageHeaderMenu.canReverse` now hides it.
  - The personal playlist got a reverse, and drag then used the incorrect positions. It has no reverse again.
- The main session also found that artist Play gave the row id in place of the feed guid. The guid now comes from
  the route of each release.
- Main session choice, open: the lib gives `reverseOrder` for each list that can play. The app shows it only when
  `TrackSection.hasReverse` is true, so task 015 §Operator choices stays true.
