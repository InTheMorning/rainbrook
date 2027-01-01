# Library Pin 110a0a3 Task 002: The Crate Gives The Lines Of Each Row

musicindex ADR 0180 R-ROWTEXT-1 to R-ROWTEXT-4 own the lines below the title of a row. musicindex ADR 0169 R-SINGLES-5
items 10 to 12 own the release row of an artist page. musicindex-lib `110a0a3` gives the lines as `RowLine` values.
The app draws them. It does not select, add, remove or join a part with its own rules.

Read these documents first:

- `/home/citizen/build/musicindex/docs/adr/0180-*.md`, the section "Decision" (the tables of R-ROWTEXT-4 are the target).
- `/home/citizen/build/musicindex-lib/api/README.md`, the section "Row lines", and `/home/citizen/build/musicindex-lib/api/src/row_lines.rs`.
- `/home/citizen/.agents/skills/asd-ste100/SKILL.md`, before you write a comment.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Shared row label | extend | Rainbrook/ListControls.swift | `LibraryItemLabel`, `TrackRowLabel` and `ReleaseRowLabel` draw each release row and each track row. |
| Row rules | extend | Rainbrook/Core/ItemRow.swift | It holds the heights, the layouts and the separator. |
| Date text | reuse | Rainbrook/Core/PageHeaderText.swift | It writes a day, a year and a range of dates. |
| Library types | extend | Rainbrook/Core/LibraryPlatform.swift | It holds the app code of the Library types of the crate. |
| Page track rows | extend | Rainbrook/Core/SearchListRunner.swift | `FeedPageRowText` gives the title and the layout. |
| Live rows | extend | Rainbrook/LiveView.swift | It draws the rows of the Live tab. |
| Row line text | new | Rainbrook/Core/RowLineText.swift | Searched Rainbrook/Core and Rainbrook/ListControls.swift. No type writes a `RowLine` of the crate. |

## Work

### 1. The text of a line (Core)

Add `Rainbrook/Core/RowLineText.swift`: a public value type that turns one `RowLine` into its parts for the screen.

- Each part has the visible text, the spoken text and a mark for a fallback credit.
- A date uses `PageHeaderText.date` with the day or the year. A date range uses `PageHeaderText.singlesSpan`.
- A duration uses `playTimeText` for the screen and `playTimeSpoken` for VoiceOver.
- A start time keeps its number, because its text changes with the clock. The Live rows write it with `startTimeText` and
  `liveStartTime`, as `LiveRowTime` does now.
- Each other part shows the text of the crate without a change.
- The separator on the screen is " · " (`TrackRowLines.separator`, or move it here). The spoken separator is ", ".
- The locale, the time zone and the language are parameters with the same defaults as in `PageHeaderText`.
- A row with its own text gets one plain line with one part. **New** uses it (musicindex ADR 0155 R-NEW-4).

### 2. The lines of the rows that the app makes (Core)

In `LibraryPlatform.swift` (or a small file beside it), make a `RowItem` and call `rowLines(list:item:language:)`:

| Type | Kind | Facts |
| --- | --- | --- |
| `LibraryTrack` | `.episode` for the group podcast, else `.track` | artist as credit, release title as feed title, `pubDate` as date (episode only), duration |
| `LibraryRelease` | `.show` for the group podcast, else `.release` | type word from `storedTypeWordText`, artist as credit, the title of the matched track as item title |
| `LibraryShowRow` | `.show` | artist as credit |
| `PersonalPlaylist` | `.playlist` | the number of entries as count |
| `QueueItem` | as `LibraryTrack` | artist as credit, and the feed title when the item has it |
| `FeedLiveRow` | `.live` | the title as item title, and the live state |

- An empty artist is nil, not an empty text. Each function takes the `RowList` from the caller where more than one list
  is possible.
- `storedRows` must fill `lines` and `listening` of each `FeedPageRow`, with `.showPage` for a show and `.releasePage` for a release.

### 3. The shared label

`LibraryItemLabel`, `TrackRowLabel` and `ReleaseRowLabel` take `lines: [RowLine]`. These parameters go out: `subtitle`, `typeWord`,
`showsTypeDotInRows`, `marker`, `showsTypeWordInRows`, `episodeDate`, `date`, `tileShowsTypeWordFirst`, `duration`.
Keep `color` for the artwork only. The dot of a line has the color of `ColorTokens.entity(dot.color)`, and it is hollow when the line says so.

- Draw each line in the caption style. A fallback credit has the muted color. The other parts have the muted color that
  the second line has now. A duration has `monospacedDigit`.
- The dot stays at the middle of the first text line when the text wraps (the present `dotRise`).
- A line with a duration or a date has no line limit in rows, so its last part stays in view (musicindex ADR 0141
  R-TRACKROW-3 item 1.2). Each other line has one text line. At an accessibility text size, no line has a limit.
- A tile shows the same lines as the row (R-ROWTEXT-1 item 5), and no date line and no "Track" word of its own. The state icon
  is at the end of the first line of the tile. A track tile keeps its present rules: no state icon and no ⋯ button.
- The mark of a private item stays as it is now: its own text (`privateFeedRowMark`), and the lock on a track tile (musicindex
  ADR 0124 R-PRIVATE-4). The lock of a personal playlist row stays (`subtitleSymbol`).
- A page row that loads shows its loading sign and no duration.
- The duration column goes out: `DurationColumn`, `durationColumn(for:)`, `listDurationText` and `EpisodeRowText`. Delete what nothing uses
  in `TrackRowLines`, `ItemRow.tileShowsTypeDot` and `LinkMarker` code. Keep the number column, the row heights, the title
  limits, `LinkStateDot` (pages use it), the bars of the playing row and the state icon column.
- VoiceOver gets the spoken text of each line. A state line keeps the help text of the link state as its hint.

### 4. The rows

| Row | `RowList` or source |
| --- | --- |
| `LibraryView.swift`: Artists, Releases, Tracks, Shows, Episodes | `row.lines`, `.libraryReleases`, `.libraryTracks`, `.libraryShows`, `.libraryEpisodes` |
| Search, **In your Library** | `.searchLibrary`. `matchedTrack` is the item title, so "track "TITLE"" goes out of the second line |
| `PrivateReleasePage.swift` | `.showPage` for a show, `.releasePage` for a release |
| `PersonalPlaylistPage.swift`, also a private track | `.playlistPage` |
| `PlaylistsView.swift` and `PlaylistSheets.swift`: personal playlists | `.personalPlaylists` |
| `FollowListRow` | `row.lines`. Delete `LibraryFollowRow.detail` and its tests |
| `QueueView.swift` | `.queue` |
| `SearchView.swift`, `SearchBrowseView.swift` (also `SinglesGroupRow`) and `BrowserPages.swift` track rows | `row.lines` |
| `BrowserPages.swift` `PageWorkRow` | `work.line`. Delete the private `lineText` |
| `BrowserPages.swift` `PageLink` (artist name page) | the `lines` of the crate row that it comes from |
| `LibraryNewView.swift` | one plain line with `row.subtitle` |
| `LiveView.swift` `LiveStationAddRow` and `LiveItemLabel` | `row.lines`: the name line, then the time line |
| `FeedLiveRowView.swift` | The title comes from the lines of `.livePageRow`. The label above it stays (ADR 0140 R-LIVEROW-1) |

- The Live rows keep their present font, color, link, live dot and clock. Only the text source changes.
- The second line of a followed artist with no release is empty. "Following" there is a recommendation that the operator did
  not accept. Do not build a line that the last column of the tables of R-ROWTEXT-4 marks as open.
- `LibraryArtistRow.detail` goes out when nothing uses it.
- After the change, no Swift file of the app or of Core reads these old crate fields for the text of a row: `SearchListRow.subtitle`,
  `SearchListRow.typeWord`, `SearchListRow.dot`, `SearchListRow.hollow`, `RecentFeedRow.subtitle`, `RecentFeedRow.typeWord`, `RecentTrackRow.subtitle`,
  `ArtistBrowseRow.subtitle`, `ArtistBrowseRow.dot`, `ArtistBrowseRow.hollow`, `LibraryArtistRow.typeWord`, `LibraryArtistRow.hollow`, `SinglesGroup.countText`. In your report, name each use
  that stays and its reason.

### 5. Text and documents

- Replace "ADR 0122" with "ADR 0180" in comments and test messages of `Rainbrook/`, `Tests/` and `UITests/`. The rule ids stay the same.
  The main session changes `AGENTS.md` and `docs/`. Do not change them.
- "on this iPhone" goes out of the rows of Yours. The page header and the footer keep it.
- After you remove a shown word, run `python3 scripts/check-strings.py --update`, then `scripts/build-strings.sh`.
- Update each test that reads the source text of `ListControls.swift`. Delete a test only when its rule went out with the duration
  column or the old second line. Give a list of the deleted tests and the reason for each.
- UI tests in `UITests/` that read a row label must use the new text.

## Acceptance criteria (mechanical)

1. `RowLineTextTests`: each `RowPart` case gives its visible text and its spoken text, with a fixed locale and time zone.
2. `RowLineTextTests`: a fallback credit has the mark, and a line with two parts has the separator one time.
3. A test for each row of the table in section 2 gives the lines of R-ROWTEXT-4. It includes an episode in **Tracks**, in **In your
   Library** and on a show page, a private track on a playlist page, and a release with a matched track.
4. `storedRows` of a show gives "date · duration", and `storedRows` of a release gives the duration.
5. No file in `Rainbrook/` contains `durationColumn`, `listDurationText`, `EpisodeRowText` or `privateTrackRow(`. The last name can stay in `Core/` only if a
   row needs it.
6. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual, the main session examines them on the simulator)

1. Each list of section 4 shows the lines of R-ROWTEXT-4 at the default text size and at an accessibility text size.
2. No row cuts a duration or a date, and the state icons of one list are in one column.

## Rules for the delegate

- Keep the change small where a small change is sufficient. Add no option that no row uses.
- Do not commit, push or stage. Leave the change in the working tree and report it.
- Do not change the three-line layout of an episode row, the progress line, the status icons or the round Play button. Tasks 003
  and 004 own them.
- Put no file larger than 100 MB in `/tmp`. Delete your temporary files at the end.

## Choices of the main session, 2027-01-01

- Main session choice: a live row whose item has the name of its feed has no name line (R-ROWTEXT-2 item 5). The title is then the
  link to the feed page.
- Main session choice: the crate stores a private show in the music group. Its stored word "Show" or "Episode" selects the show
  page lines.
- The crate gives no matched episode title for a show in **In your Library**. The old row showed it. The Orchestrator gets this fact.
