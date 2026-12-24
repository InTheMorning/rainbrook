# Page Info Task 001: The Information Button And Its Sheet

A page gets the button `info.circle` at the left of ⋯. The button opens a sheet with the sections **Links**,
**Payments** and **Credits**. The ⋯ sheet of a track row gets the entry **Information**.

The owners are musicindex ADR 0167 R-INFOSHEET-1 to R-INFOSHEET-7 and ADR 0166 R-PAGEHEADER-1 items 3 and 4, in
musicindex commit `de80522`. Read them in `/home/citizen/build/musicindex/docs/adr/`. ADR 0166 supersedes ADR 0142 and
keeps its rule IDs. The crate work is `/home/citizen/build/musicindex-lib/docs/tasks/page-info-task-001.md`.

The **subject** is the feed or the track whose data the sheet shows.

**Start condition.** [Source task 002](source-task-002-typed-station-stream.md) is committed. The main session changes
the pin and builds the binding. Do not build the binding again. `PageInfo` is the planned name of the crate model. The
main session writes the final names here before the work starts.

## What the crate must give

The app makes no rule of its own (R-INFOSHEET-7). Examine the binding first. If one of these parts is missing, stop and
report it. Do not write the rule in Swift.

1. For a page: the button or no button, from the read that the page already made. A page that reads, a failed read and a
   subject with no data give no button.
2. For the sheet: the state, the title of the subject and the rows of each section in their sequence. A section with no
   data is absent.
3. For a track row: the action **Information** in its position in `trackRowActions`, or no action. The crate decides it
   from the GUIDs, the private flag and the explicit state of the row.
4. For ⋯: `pageActions` with no **Support links** on a page with the button. A public playlist and a curator page keep
   it.
5. The label of the claim marker, the line "From the release", the note of a publisher feed and "No information.", in
   the language that the app gives.

## Work: the button

All paths are in `Rainbrook/` when no folder is given.

1. `BrowserPages.swift`, `.toolbar`: the button is at the left of `PageHeaderMenu`. It shows only when the crate gives
   it. It has the symbol `info.circle`, the accessibility label "Information" and the identifier `pageInformation`. In a
   selection, **Select All** replaces the button and the menu, as now.
2. With no button, the bar has no empty space for it.
3. The support links sheet of the page stays for a public playlist and a curator page. `SupportLinksSheet.swift` does
   not change its content.
4. Pages of a podcast show and of an episode, and the page with one track, use the same view. They need no second
   button.
5. `PersonalPlaylistPage.swift` and `PrivateReleasePage.swift` get no button.

## Work: the entry of a track row

6. The new case of `TrackRowAction` goes into each exhaustive switch: `Core/SlideGlyph.swift` (`info.circle`) and
   `Core/LibraryPlatform.swift` (`MoreAction`, which gives nil).
7. `TrackRowActions.swift` opens the sheet in one location, as it does for `.report`. The rows of Search, Library, a
   playlist, the queue and a page all use this modifier. Do not add a sheet to each caller.
   - The modifier gets the subject of the row from the caller, as it gets `reportSubject`.
   - The accessibility actions and the context menu use the same list, so they get the entry with no more work.
   - Library > New makes its own `TrackRowActions` from `row.menu`. Its swipe actions must not get **Information**.
8. The state menu of the player (`PlayerStateMenu.swift`) and the info menu of the player do not get the entry.
9. The app reads the data when the person opens the entry, not for each row (R-INFOSHEET-2 item 3). A close of the sheet
   ends the read.

## Work: the sheet

10. New file `InformationSheet.swift`. It is a `NavigationStack` with a `List`, the title "Information" and **Done**.
    The title of the subject is the first text. The sheet has the detents of `SupportLinksSheet`.
11. **Links**: move the row of `SupportLinksSheet` into one shared view and use it in the two sheets. The support links
    have their heading. A tap opens the URL that the crate gives.
12. **Payments**: extend the views of `BoostSheetSections.swift`. The bar, the names line, the groups and the open row
    stay the same in the two uses. The sheet shows no sats, and it has no control that pays.
    - A value time split has its time, its label and its recipients.
    - The line "From the release" and the note of a publisher feed are above the blocks.
13. **Credits**: one row for each person, with the name, the roles and the marker of the link state. Use the marker view
    of `Core/LinkStatePresentation.swift`. A person with an `npub` has the link "Nostr". A tap on a name with no link
    closes the sheet and starts a search for the name (R-INFOSHEET-6 item 3).
14. For a track row, the sheet shows a loading state. A failed read shows an error with **Try Again**. A subject with no
    data shows "No information.".
15. The runner of the reads is `ListRunner`, with `PageInfo` as one more `CrateList`. Do not write a second runner.
16. Each text that the crate does not give goes into `Localizable.xcstrings` with `fr` and `fr-CA`. The words and their
    French forms are in `/home/citizen/build/musicindex/docs/glossary.md`.

## Work: the citations

17. Change "ADR 0142" to "ADR 0166" in `BrowserPages.swift:591` and `Core/PageHeaderText.swift:4`.

## Records

The main session changes these texts in the same commit:

- Rainbrook ADR 0058 items 36 and 37 (**Support links** on a page), new items for the button, the sheet and the row
  entry, and its "Revised" and "Uses" lines.
- Rainbrook ADR 0044, the citations of ADR 0142.
- `docs/runbooks/iphone-setup.md`, the two **Support links** checks of mockup task 016.
- `AGENTS.md`, one line about the sheet.

The older task files keep "ADR 0142", because they record the work of their time.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Effect runner | extend | Rainbrook/Core/SearchListRunner.swift | `PageInfo` becomes one more `CrateList`. |
| Top bar menu | reuse | Rainbrook/PageHeaderView.swift | The crate gives its items. |
| Page | extend | Rainbrook/BrowserPages.swift | It gets the button and the sheet. |
| Track row menu | extend | Rainbrook/TrackRowActions.swift | It opens the sheet for each track row. |
| Link row | extend | Rainbrook/SupportLinksSheet.swift | Its row becomes a shared view. |
| Payments views | extend | Rainbrook/BoostSheetSections.swift | They need a form with no sats. |
| Link state marker | reuse | Rainbrook/Core/LinkStatePresentation.swift | It gives the marker of a claim. |
| Information sheet | new | Rainbrook/InformationSheet.swift | Searched `Rainbrook/SupportLinksSheet.swift`, `Rainbrook/BoostSheetSections.swift` and `Rainbrook/MoreSheet.swift`. None shows three sections. |

## Acceptance criteria (mechanical)

Each one is a Core test in `Tests/RainbrookCoreTests/`. The crate cases own the rules of the rows. These tests prove
that the app uses the crate correctly.

1. `ListRunner` with `PageInfo` sends the requests of the crate through the shared HTTP pause, and gives the view after
   the answer. A close cancels an open request.
2. A failed read gives the error state, and a new open sends the request again.
3. The action **Information** has the glyph `info.circle`, and `MoreAction` gives nil for it.
4. The menu of a track row has **Information** before **Share** and before **Report This Content**. The leading and
   trailing swipe actions do not have it, also in Library > New.
5. A private track row has no **Information**.
6. A release page has no **Support links** in its menu actions. A public playlist with funding links has it.
7. `python3 scripts/check-strings.py` accepts the new texts.

## Visual checks

The main session does these checks in the simulator with recorded answers. Checks 1 to 4 are the visual checks of
ADR 0167, and they stay open for the operator on an iPhone.

1. A release with support links, payments and credits: the button opens the sheet, and the three sections show.
2. An artist with a publisher feed that has payments: the note is above the payments.
3. An artist with only a name: no button, and no empty space.
4. ⋯ of a track row, then **Information**: the sheet shows the data of the track.
5. The boost sheet looks the same as before the change.
6. The sheet in French, in dark mode and at the largest accessibility text size.

## Rules

- Read `AGENTS.md` first. Write comments and text in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`). Use few comments.
- Do not change an ADR, a runbook or `AGENTS.md`. Do not commit. Put temporary files of more than 100 MB in `.build/`,
  and delete your temporary files at the end.
- Checks: `swift build --build-tests`, `swift test`, `python3 scripts/check-strings.py` and
  `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`. If the last command cannot run in your sandbox, say so.
- Report each choice that this packet did not make, and each check with its result.
