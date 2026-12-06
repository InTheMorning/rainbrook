# Mockup task 022: The curator rows of Public

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) item 36. musicindex
  ADR 0119 R-CURATOR-7 to R-CURATOR-9 and ADR 0117 R-CORE-1 in `~/build/musicindex/docs/adr/`. Stophammer ADR 0102
  §5, §5a and §6 in `~/build/stophammer/docs/adr/` give the API fields.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 4b, first part. The artist groups of ADR 0044
  item 5 wait for a musicindex-lib function that gives the artist of a release.
- Depends on: musicindex-lib `d0e5133` in `../../musicindex-lib`. It is not pushed. The gate reads the local
  checkout.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-06.

- The binding pin is `d0e5133` (`scripts/build-musicindex-ffi.sh`, the line `lib_revision=`).
- The curator part of **Public** has one row for each followed curator.
  - When the route `GET /v1/feeds/playlist-publishers` has a row for its GUID, `curatorRows` of `MusicIndexFFI`
    gives the row. The app gives `curatorRows` only the route rows of the followed curators.
  - Else the row stays the present follow row with **Following**. It comes after the rows of `curatorRows`, in the
    sort of the follow rows.
- **Other playlists** has each followed playlist with no `confirmed_publisher`. It also has a followed playlist whose
  confirmed curator is not a followed curator, so that no followed item goes away from the tab. A playlist with
  `unconfirmed_publisher` has the note "unverified link" (R-CURATOR-7 item 3).
- The links of `curatorRows` are the `confirmed_publisher` values of the followed playlists.
- The app reads `confirmed_publisher` and `unconfirmed_publisher` from `GET /v1/feeds/recent?medium=musicL`. The app
  reads the two routes with `limit=200` through `MusicIndexClient.all`, with its limit of ten pages.
- When the node does not name `playlist_links`, or a read fails, **Public** is as now: plain follow rows, then
  **Other playlists** with each followed playlist (R-CURATOR-7 item 5).
- The sort menu gives `CuratorOrder.newest` for **Newest** and `.title` for **A to Z**. **Oldest** and **Z to A**
  give `reversed: true`.
- A curator row shows the role label text, then `countText`, then the date, with " · " between them, for example
  "Curator · 4 playlists · 3 Dec 2026" (R-CURATOR-8 item 2). A nil value shows no text and no " · ". The date is
  `newestPlaylistAt` in Unix seconds, in the format "d MMM yyyy". The app formats the date. The lib does not.
- The row has the dot of `label.role`. A nil role gives the ring dot of R-CURATOR-8 item 1. Use the dot and the
  entity colors that the page header uses. Do not make a new dot view.

## Goal

**Public** of the Playlists tab shows each followed curator with its role label, its playlist count and the date of
its newest playlist. **Other playlists** shows each followed playlist that the curator part does not hold.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Curator rules | reuse | Vendor/musicindex-ffi/MusicIndexFFI | `curatorRows`, `CuratorRouteItem`, `CuratorPlaylistLink`, `CuratorOrder`, `CuratorRow` of musicindex-lib `d0e5133`. |
| Binding build | extend | scripts/build-musicindex-ffi.sh | The pin goes to `d0e5133`. |
| API routes | extend | Rainbrook/Core/MusicIndexAPI.swift | A route for the curators, `medium` and `limit` on the recent feeds, and the decode of the new fields. |
| Capabilities | extend | Rainbrook/Core/NodeCapabilities.swift | It also gives `playlist_links`. |
| Public rows | extend | Rainbrook/Core/LibraryLists.swift | `publicRows` gets the curator details. |
| Follows | reuse | Rainbrook/Core/Follows.swift | The followed curators and playlists. |
| Playlists tab | extend | Rainbrook/PlaylistsView.swift | It loads the data and draws the curator rows. |
| Row views | extend | Rainbrook/ListControls.swift | The follow row gets the detail line and the dot. |

## Files to read

- ADR 0044 items 35 and 36. musicindex ADR 0119 §Decision. Stophammer ADR 0102 §5, §5a and §6.
- `../../musicindex-lib/docs/tasks/publisher-task-001.md`, its "Operator choice" lines.
- `../../musicindex-lib/ffi/src/publisher.rs` and `../../musicindex-lib/ffi/tests/swift/publisher/main.swift`.
- Each file of "Base components", and the tests `LibraryListsTests`, `MusicIndexAPITests` and `FollowsTests`.

## Files to change

- Changed: each file of "Base components" with the status `extend`, and their tests.
- New: one Core file for the data of **Public** when `LibraryLists.swift` becomes longer than 300 lines. Name it in
  the report.

## Do not touch

- All documents and `project.pbxproj`.
- `../../musicindex-lib`. Report a defect in it. Do not correct it.
- The **Artists** list. Its groups wait for a subsequent task.

## Constraints

- Do not copy a rule of `curatorRows` into Swift: the sort, the role label, the count words or the row set
  (musicindex ADR 0117 R-CORE-1). Swift only maps the API rows to the binding types and formats the date.
- `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`.
- Swift 6 language mode with strict concurrency.
- Each control has a touch target of 44 points or more and a VoiceOver name. The VoiceOver name of a curator row
  has the title and the detail line.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `MusicIndexAPITests`: the URL of the curator route has `limit=200`. The recent feeds route with the medium
   `musicL` has `medium=musicL` and `limit=200`. A JSON row of each route decodes with each new field.
2. `MusicIndexAPITests`: `NodeCapabilities` gives `playlistLinks` true only when the list names `playlist_links`.
3. `LibraryListsTests`: two followed curators, one in the route and one not. The first row comes from
   `curatorRows` with its detail line. The second row is a follow row after it.
4. `LibraryListsTests`: a followed playlist with a `confirmed_publisher` of a followed curator is not in
   **Other playlists**. A playlist with a confirmed curator that is not followed is in it. A playlist with
   `unconfirmed_publisher` has the note "unverified link".
5. `LibraryListsTests`: without `playlist_links`, the rows are the same as before this task.
6. `LibraryListsTests`: the detail line of a row with no count and no date is the role label alone. The date
   1764720000 gives "3 Dec 2025" in the time zone UTC.
7. A search of `Rainbrook/` for `two_way_playlist_link_count` gives results only in `Core/MusicIndexAPI.swift`.
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need an iPhone. Until that run, they are open.

1. Follow a curator with confirmed playlists. **Public** shows its row first, with the dot, the role label, the
   count and the date. Compare it with the same curator on musicindex.org.
2. Follow a playlist of that curator. It is not in **Other playlists**.
3. Select **A to Z**, then **Z to A**. The curator rows sort by title and stay above **Other playlists**.
4. With VoiceOver on, a curator row reads its title and its detail line.

## Escalation

Stop and report, with no further change, in these conditions:

- The binding of `d0e5133` does not export `curatorRows` with the types of this file.
- A rule needs a value that this file and the records do not give.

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
