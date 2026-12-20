# Glyph Task 001: Plain Glyphs And Icon-Only Slide Buttons

Owner: musicindex ADR 0154 (musicindex 89f0763 and 581b248). Read
`/home/citizen/build/musicindex/docs/adr/0154-the-phone-apps-use-plain-glyphs-and-icon-only-slide-buttons.md` first.

Source: the orchestrator session, 2026-12-20.

Operator choice, 2026-12-20 (relayed): icon-only slide buttons, and no circle variant of an SF Symbol (ADR 0154).

Choice of this session, 2026-12-20: **Remove Download** uses the SF Symbol `icloud.slash`. The iOS 27.2 runtime has
no plain symbol of an arrow down to a line with a slash. `icloud.slash` is a plain glyph, and the Files app uses it
for Remove Download.

Status: done.

## Changes

1. New file `Rainbrook/Core/SlideGlyph.swift`: one mapping from `TrackRowAction` to the SF Symbol and the color of
   R-SLIDEICON-1 items 3 and 4. Put the hex values in this file one time (`#BF5AF2`, `#C45F00`, `#0A84FF`,
   `#248A3D`, `#636366`, `#FF453A`). The same value applies in light and dark mode. Actions and symbols:
   - `.playNext`: `text.line.first.and.arrowtriangle.forward`, purple.
   - `.addToQueue`: `text.line.last.and.arrowtriangle.forward`, orange.
   - `.download`: `arrow.down.to.line`, blue.
   - `.addToLibrary`: `plus`, green.
   - `.removeDownload`: `icloud.slash`, gray.
   - `.removeFromLibrary`: `minus`, gray.
   - `.removeFromPlaylist` and `.removeFromUpNext`: `trash`, red.
   - Each other action (for example `.addToPlaylist`, `.copyRssUrl`): a symbol for the menu only. Select a plain
     glyph (for example `text.badge.plus` and `doc.on.doc`). It has no slide color.
   If a color type of the app already makes a `Color` from a hex string (see `Rainbrook/Core/ColorTokens.swift` and
   `Rainbrook/TokenColor.swift`), use it. Do not copy it.
2. `Rainbrook/TrackRowActions.swift`:
   - A slide button (the `.swipeActions` content) shows only the image of the action, white on its color
     (`.tint`). Its accessibility label is `item.label`, the crate word. Use `Label(item.label, systemImage:)` with
     `.labelStyle(.iconOnly)` or an equal form that keeps the label for VoiceOver.
   - The ⋯ menu (`confirmationDialog`), the context menu and the accessibility actions keep the word, and show the
     same glyph beside the word with no fill color (`Label(item.label, systemImage:)`). Keep one button list. Give it
     a parameter for the slide form.
   - The destructive red of today comes from `ColorTokens.danger`. Replace it with the colors of change 1.
3. `Rainbrook/Core/DownloadQueue.swift`, `LibraryItemState.symbol`: `notInLibrary` gives `plus`, `inLibrary` gives
   `checkmark`, `downloaded` gives `arrow.down`, `failed` gives `exclamationmark`. `queued` keeps `circle.dashed`.
   `downloading` and `partly` keep nil (the drawn rings). Update
   `Tests/RainbrookCoreTests/LibraryItemStateTests.swift`. Make sure the header button of a release page
   (`ReleaseLibraryAction`, `Rainbrook/BrowserPages.swift`) then shows a plain plus in its round button.
4. Replace each other circle variant with its plain glyph:
   - `Rainbrook/StationsSection.swift:94` and `:102`: `ellipsis.circle` becomes `ellipsis`.
   - `Rainbrook/SelectionBar.swift:40,42,43`: `plus.circle` becomes `plus`, `arrow.down.circle` becomes
     `arrow.down.to.line`, `arrow.down.circle.badge.xmark` becomes `icloud.slash`.
   - `Rainbrook/PlayerView.swift:450`: `exclamationmark.circle.fill` becomes `exclamationmark`.
   - `Rainbrook/PlayerView.swift:525`: `info.circle` becomes `info`.
   - `Rainbrook/SettingsView.swift:184`: `exclamationmark.circle` becomes `exclamationmark`.
   - `Rainbrook/SearchView.swift:81`: `xmark.circle.fill` becomes `xmark`.
   - Keep `SelectionCircle` in `Rainbrook/SelectionBar.swift:69` (`circle` and `checkmark.circle.fill`). It is the
     selection mark of a row, not an icon of R-GLYPH-1 item 2. The main session reports it as an open point.
5. `scripts/check.sh`: add a source search (R-GLYPH-1 mechanical check). It fails when a Swift file in `Rainbrook/`
   has a string literal that names an SF Symbol with a `.circle` part, for example `"plus.circle"`,
   `"x.circle.fill"`, `"circle"` as a whole name, or `".circle."`. Allowed: `"circle.dashed"` in
   `Rainbrook/Core/DownloadQueue.swift` (the queued ring) and the two names of `SelectionCircle` in
   `Rainbrook/SelectionBar.swift`. Do not match `Circle()` shapes. Use the `fail` helper. The message names the
   owner and the fix, for example: "musicindex ADR 0154 R-GLYPH-1: FILE:LINE names a circle variant of an SF
   Symbol. Use the plain glyph, for example plus and not plus.circle."
6. Add unit tests in `Tests/RainbrookCoreTests/` for change 1: each action gives its symbol and its hex value of
   R-SLIDEICON-1 item 4, and no symbol has a `.circle` part.
7. `docs/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md` line 38 names `ellipsis.circle`. Do not edit
   it. The main session changes the ADRs.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Track menu and slides | extend | Rainbrook/TrackRowActions.swift | It builds the slide buttons and the menus. |
| State symbol | extend | Rainbrook/Core/DownloadQueue.swift | `LibraryItemState.symbol` maps each state. |
| Hex colors | reuse | Rainbrook/Core/ColorTokens.swift | It already makes colors from hex values. |
| Slide glyph map | new | Rainbrook/Core/SlideGlyph.swift | Searched Rainbrook/, Rainbrook/Core/ and ~/build/musicindex-lib: the crate gives words, not glyphs or colors (ADR 0154: each app selects them). |
| Check script | extend | scripts/check.sh | It holds the gate checks and the `fail` helper. |

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes, with the new source search.
2. The unit tests of change 6 pass, and `LibraryItemStateTests` gives the new names.

Visual (the main session does this on x86sim):

1. A slide of a track row to each side shows icon-only buttons in the colors of R-SLIDEICON-1.
2. The ⋯ menu shows each word with its glyph.
3. The header button of a release that is not in the Library shows a plain plus.

## Notes For The Implementer

- Run the gate as `PATH="$HOME/bin:$HOME/.local/bin:$PATH" APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh`.
- Do not commit. Do not change `AGENTS.md`, the ADRs or this task file. Write comments in Simplified Technical
  English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is a RAM disk. Put temporary files in `$TMPDIR`, and delete them at the end.

## Result

- The ⋯ menu of a track row is a sheet with a list, not a confirmation dialog. A confirmation dialog shows no
  icon, so R-SLIDEICON-2 item 2 needs the sheet.
- Open: `SelectionCircle` (`Rainbrook/SelectionBar.swift`) keeps `circle` and `checkmark.circle.fill`. The source
  search of `scripts/check.sh` allows these two names in that file only.
