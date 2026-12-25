# Page Info Task 001: The Information Button And Its Sheet

A page gets the button `info.circle` at the left of ⋯. The button opens a sheet with the sections **Links**,
**Payments** and **Credits**. The ⋯ sheet of a track row gets the entry **Information**.

The owners are musicindex ADR 0167 R-INFOSHEET-1 to R-INFOSHEET-7 and ADR 0166 R-PAGEHEADER-1 items 3 and 4, in
musicindex commit `de80522`. Read them in `/home/citizen/build/musicindex/docs/adr/`. ADR 0166 supersedes ADR 0142 and
keeps its rule IDs. The crate work is `/home/citizen/build/musicindex-lib/docs/tasks/page-info-task-001.md`.

The **subject** is the feed or the track whose data the sheet shows.

The pin is musicindex-lib `8b7b59d`, and the binding is built. Do not build it again. The generated Swift is
`Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`.

## The names of the binding

- A page: `FeedPageHeader.information: InformationSheet?` is the sheet. `PageActions.information: Bool` shows the button.
- A track row: the object `TrackInformation` with `TrackInformationEvent`, `TrackInformationView` and `ListEffect`.
- The records: `InformationSheet`, `InformationLinks`, `InformationLink`, `InformationPayments`, `InformationBlock`,
  `PaymentRoutes`, `PaymentRouteSegment`, `PaymentRouteGroup`, `PaymentRoute`, `InformationTimeSplit`,
  `InformationSplitRecipients` (`local`, `remote`), `InformationCredits` and `InformationCredit`.
- `TrackRowAction.information` is the menu item of a track row.
- `FeedPageRow.feedGuid` and `FeedPageRow.trackGuid` give the subject of a page row, also for a row that cannot play.

These changes of the binding need an edit in each caller, also in the tests:

- `SearchListRowTarget.track(feedGuid, trackGuid, title)` is a new case. Its route is
  `BrowserRoute.release(feedGuid:title:trackGuid:)`.
- `pageActions` has the new parameter `hasInformation` after `hasFunding`. A page gives `header.information != nil`. A
  personal playlist and a private release give `false`.
- `TrackRowInput.hasGuids` is new. It is `true` only for a row with a feed GUID and a track GUID of the index that are
  not empty. A row of a private feed gives `false`.
- `InfoMenuInput.group` is new. It is the medium group of the play. A podcast then gets `&group=podcast` in its site
  address. Use the group that the queue item or the play feed already has. With no known group, use `.music`.

## What the crate must give

The app makes no rule of its own (R-INFOSHEET-7). The main session examined the binding `8b7b59d`, and it has each
part of this list. If one of these parts is missing, stop and
report it. Do not write the rule in Swift.

1. For a page: the button or no button, from the read that the page already made. No button shows before the read
   of the subject ends, after that read fails, or for a subject with no data. The subject of a release page is the feed.
   Its button can thus show while the page still reads its tracks. This is correct.
2. For the sheet: the title of the subject and the rows of each section in their sequence. A section with no
   data is absent.
3. For a track row: the action **Information** in its position in `trackRowActions`, or no action. The crate decides it
   from `hasGuids` and `privateFeed`. The crate gives no row for a track that ADR 0164 hides, so the menu needs no input
   for the explicit state.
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
    - A value time split has its time, its label and its recipients. A remote split shows its cover, title, artist,
      percentage and `statusText`. A tap on a remote split with a `target` closes the sheet and opens its route.
    - The open row of a recipient shows the full address with a copy button, the type, the shares and the custom key and
      value, with the labels of the crate.
    - The line "From the release" and the note of a publisher feed are above the blocks.
13. **Credits**: one row for each person, with the name, the roles and the marker of the link state. Use the marker view
    of `Core/LinkStatePresentation.swift`. A person with an `npub` has the link "Nostr". A tap on a row
    with a `target` closes the sheet and opens `target.route` with `openBrowserRoute`. For a Name, that route is the
    search (R-INFOSHEET-6 item 3). A row with no `target` is not a button. The Nostr link stays a control of its own.
14. For a track row, the sheet shows a loading state. A failed read shows an error with **Try Again**. A subject with no
    data shows "No information.".
15. The runner of the reads is `ListRunner`, with `TrackInformation` as one more `CrateList`. Do not write a second runner.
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
- `docs/runbooks/app-store/encryption.md` and `docs/tasks/language-task-001-string-catalog.md`, the lib pin.

The older task files keep "ADR 0142", because they record the work of their time.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Effect runner | extend | Rainbrook/Core/SearchListRunner.swift | `TrackInformation` becomes one more `CrateList`. |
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

1. `ListRunner` with `TrackInformation` sends the requests of the crate through the shared HTTP pause, and gives the view after
   the answer. A close cancels an open request.
2. A failed read gives the error state, and a new open sends the request again.
3. The action **Information** has the glyph `info.circle`, and `MoreAction` gives nil for it.
4. The menu of a track row has **Information** directly before **Report This Content**. The leading and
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
