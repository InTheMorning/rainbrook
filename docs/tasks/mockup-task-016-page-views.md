# Mockup task 016: The page header, the actions row and the Tracks section in the views

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 31 to 37 and its
  visual criteria for the pages. [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md)
  items 10 and 11 (the grain). musicindex ADR 0021 R-ART-5, ADR 0054 R-LIST-14 and ADR 0110 R-ROWS-1 in
  `~/build/musicindex/docs/adr/`.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 9, third of four task packets.
- Depends on: mockup task 014 (`docs/tasks/mockup-task-014-grain-and-glow-core.md` in commit `4873cdc`) and
  [mockup task 015](mockup-task-015-page-and-info-models.md). They are in the working tree and have no commit. Use
  their API. Do not change their files, except where §Files to change names them.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The choices of task 014 and task 015 apply.
- The header copies the narrow screen layout of `.hero` in `~/build/musicindex/search.html` (lines 2336 to 2348):
  the art of 160 points, then the type word, the title, the subtitle and the actions, all at the center. The glow
  has a height of 460 points, as `.hero-glow` on a narrow screen.
- The glow copies `.hero-glow`, `.hero-glow-art`, `.hero-glow-tint`, `.hero-glow.muted` and `.hero-glow::after`
  (lines 1286 to 1345). `HeaderGlow.Style` holds each value. The veil is a gradient from the background color at
  `veil-top` (top), at `veil-mid` (55 %) and at 100 % (bottom).
- The glow candidates are the unique image URLs of the page, at most `HeaderGlow.Style.candidateLimit`:
  - A release page and a playlist page: the feed image, then the images of the rows in their sequence.
  - An artist page and a curator page: the images of the linked pages in their sequence.
  - A personal playlist page: the images of its tracks in their sequence.
- Until the samples load, and when `HeaderGlow.layer` gives `nil`, the glow shows the first candidate with
  `HeaderGlow.safeOpacity(dark:)`, as `--glow-safe` does on the website.
- The app target makes the 24 × 24 sample of an image: `ArtworkLoader` downloads the image with its size limit,
  draws it in a 24 × 24 RGBA bitmap in sRGB, and gives the bytes to `HeaderGlow.sample(rgba:)`. A failed download
  gives no sample.
- The grain tile is made one time for each launch of the app from `GrainTile.pixels(svg:)` with the token text. The
  app keeps a copy of `grain.svg` as a string constant in `GrainTile`. `ColorTokensTests` compares it with the
  token copy.
- The title and the subtitle of the header use `ColorTokens.text` and `ColorTokens.textMuted` (task 014 §Operator
  choices). The background stays the system background.
- Operator choice, 2026-12-09, defect correction: the text token goes on the type line and the title only, not on
  the container of the header. On the container, it replaced the label colour of each bordered action. The Play
  label was near black on the accent, with a contrast of 2.8:1. Each action now has its system label colour.
- Operator choice, 2026-12-09, defect correction for musicindex ADR 0042 R-ACT-4: the label of the Filled
  header action (Play) uses `ColorTokens.onAccent`, with the values of musicindex ADR 0063 R-CHECK-5 (dark
  `#0b0d13`, light `#ffffff`). In dark mode the system white label had a contrast of 3.90:1 on the accent. The
  on-accent label has 4.98:1. The accent token does not change. At this time `tokens.json` has no on-accent entry, so
  `ColorTokensTests` compares the token with the ADR values and checks 4.5:1 on the accent.
- A release page and a playlist page get the funding links and the subtitle from the feed read that
  `BrowserContext.load` already makes. No page makes a second read of the same feed.

## Goal

Each page of ADR 0040 item 31 starts with the header of musicindex.org. The actions show in one row in the
sequence of item 32. The Tracks section shows 25 rows, "Show all N", the reverse button and the gray track footer.
**Support links** opens one shared sheet with the title "Links of TITLE".

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page header model | reuse | Rainbrook/Core/PageHeader.swift | Task 015 gives the actions, the type word, the subtitle and the art shape. |
| Tracks section model | reuse | Rainbrook/Core/TrackSection.swift | Task 015 gives the limit, the reverse and the footer. |
| Glow and grain | reuse | Rainbrook/Core/HeaderGlow.swift | Task 014 gives the layer, the opacity and the values of `.hero-glow`. |
| Grain tile | extend | Rainbrook/Core/GrainTile.swift | Add the string constant of `grain.svg`. |
| Token values | reuse | Rainbrook/Core/ColorTokens.swift | The grain opacity, the text colors and the entity colors. |
| Token color | reuse | Rainbrook/TokenColor.swift | `Color(token:)` follows the theme. |
| Context read | extend | Rainbrook/Core/BrowserContext.swift | Keep the funding links, the subtitle and the image URLs of the rows from the feed read. |
| Image download | extend | Rainbrook/ArtworkLoader.swift | Add the 24 × 24 sample of an image URL. Use its download and its size limit. |
| Page view | extend | Rainbrook/BrowserPages.swift | `BrowserPage` gets the header, the actions row and the Tracks section. |
| Personal playlist page | extend | Rainbrook/PersonalPlaylistPage.swift | It gets the same header and actions row. |
| Support links sheet | extend | Rainbrook/PlayerView.swift | Move `SupportLinksSheet` to its own file with a title input. The player and the pages use it. |
| Header view | new | Rainbrook/PageHeaderView.swift | Searched Rainbrook/ on 2026-12-05. No view draws a glow, a grain or a page header. |

## Files to read

- ADR 0040 items 31 to 37 and §Acceptance Criteria. ADR 0041 items 10 and 11. ADR 0031 items 14 to 16 (the sheet).
- `~/build/musicindex/search.html`: the CSS at lines 1286 to 1490 and 2336 to 2348, and `heroHtml` from line 3873.
- Task 014, task 015 and their files in `Rainbrook/Core/`.
- Each file in "Files to change".

## Files to change

- New: `Rainbrook/PageHeaderView.swift`, `Rainbrook/SupportLinksSheet.swift`
- Changed: `Rainbrook/BrowserPages.swift`, `Rainbrook/PersonalPlaylistPage.swift`, `Rainbrook/PlayerView.swift`
  (only the move of `SupportLinksSheet` and its call), `Rainbrook/ArtworkLoader.swift`,
  `Rainbrook/Core/BrowserContext.swift`, `Rainbrook/Core/GrainTile.swift`,
  `Tests/RainbrookCoreTests/BrowserContextTests.swift`, `Tests/RainbrookCoreTests/ColorTokensTests.swift`

## Do not touch

- All documents and `project.pbxproj`.
- `HeaderGlow.swift`, `PageHeader.swift`, `TrackSection.swift`, `InfoMenu.swift`, `MusicIndexAPI.swift`.
- The player screen, except the move of `SupportLinksSheet`. Task 017 changes the player.

## Constraints

### The header (items 31 and 33)

- `PageHeaderView` shows, from the top: the art of 160 points, round when `PageHeader.artIsRound(kind:)` is `true`,
  else with the corner of `BrowserArtwork`; the type word with the entity dot; the title; the subtitle; the actions
  row. With no art, the placeholder of `BrowserArtwork`.
- The subtitle with a route is a `NavigationLink(value:)`. With no route, it is text.
- The glow is behind the header, with a height of 460 points from the top of the page. It does not move the
  layout. The view applies `blur(radius: HeaderGlow.Style.blurRadius)`, `saturation(HeaderGlow.Style.saturation)`
  and the opacity of `HeaderGlow.opacity(layer:entity:dark:)`. Two art images show side by side. `muted` shows the
  entity color at `mutedTint` with the art at `mutedArt` in the luminosity blend mode. `tint` shows the entity
  color at `tint`.
- The grain tiles over the glow with `blendMode(.overlay)` and `ColorTokens.grainOpacity(dark:reduceTransparency:)`.
  With Reduce Transparency, the grain does not show.
- The glow and the grain are hidden from VoiceOver. A change of the theme computes the opacity again.

### The actions row (items 32 and 33)

- The row shows `PageHeader.actions(kind:canPlay:hasFunding:)` in their sequence, in a horizontal `ScrollView`.
- **Play** has the prominent style. Each other action has the bordered style. Each action has an icon and a word,
  and a touch target of 44 points or more.
- **Play**, **More**, the Library action, **Follow** and **Auto-boost** keep their present behavior. **Auto-boost**
  shows the override, for example "Auto-boost: 200 sats" or "Auto-boost: Off".
- The old rows of these actions in the list are removed. The error line and the progress come after the actions
  row (item 34).

### The Tracks section (item 35)

- `BrowserPage` and `PersonalPlaylistPage` use `TrackSection` for the rows to show. "Show all N" is a button row
  after the last row. The reverse button is in the heading row after **Select**, with the accessible name of
  `TrackSection.reverseName(kind:reversed:)`. The footer is `TrackSection.footer(hasGrayTrack:)`.
- **Play** and a tap on a row keep the sequence of the context. The reverse changes only the shown sequence.
- The section heading of the linked pages is **Releases** on an artist page and **Playlists** on a curator page.

### The Support links sheet (item 37)

- `SupportLinksSheet(title:links:)` is in its own file. Its navigation title is "Links of TITLE". The player calls it
  with the name of the source that it shows now. A page calls it with the page title.

### All code

- Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BrowserContextTests`: a context from a feed with funding links and `publisher_feed_guid` gives the funding links
   and the subtitle route of task 015. A feed with no funding row gives none.
2. `ColorTokensTests`: the `grain.svg` constant of `GrainTile` is equal to `grain.svg` of the token copy.
3. A search of `Rainbrook/PlayerView.swift` for `struct SupportLinksSheet` gives no result. A search of
   `Rainbrook/` for `"Support links"` as a navigation title gives no result.
4. A search of `Rainbrook/BrowserPages.swift` for `PagePlaybackActions` gives no result, or each result is in the
   actions row.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. Open a release with colorful art. The header shows the glow of the art with grain, the art, **Album** with its
   dot, the title and the artist link. Compare it with the same release on musicindex.org.
2. The actions row shows **Play**, the Library action, **Auto-boost**, **Support links** and **More** in one row. An
   artist page has no **Auto-boost**.
3. Open a release with black and white art. The glow has the entity color.
4. In the light theme and in the dark theme, the title and the subtitle are easy to read on the glow.
5. Turn on Reduce Transparency. The grain does not show.
6. Open a release with more than 25 tracks. "Show all N" shows. With 8 tracks or more, the reverse button shows, and
   VoiceOver reads its name.
7. Tap **Support links**. The sheet title is "Links of TITLE".

## Escalation

Stop and report, with no further change, in these conditions:

- The API of task 014 or task 015 is different from its packet.
- `BrowserContext.load` cannot give the funding links without a second read of the feed.
- The keyboard or the accessibility check of `scripts/check.sh` fails for the new views and a small change does
  not correct it.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal"

Constraints:
- the items of "Operator choices", "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed and new file
- do not commit and do not stage
