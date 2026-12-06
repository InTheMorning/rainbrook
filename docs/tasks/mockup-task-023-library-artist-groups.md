# Mockup task 023: The artist groups of the Library

- Decision: [ADR 0044](../adr/0044-the-library-holds-items-downloads-and-personal-playlists.md) items 5, 11, 13 and
  23. musicindex ADR 0057 R-ARTIST-1 and R-ARTIST-2, ADR 0117 R-CORE-1 and ADR 0067 items 79 to 101 in
  `~/build/musicindex/docs/adr/`. Stophammer `docs/API.md` §GET /v1/feeds/recent gives the `link_facts` fields.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 4b, second part.
- Depends on: musicindex-lib `24413f0` in `../../musicindex-lib`, and musicindex `d8b54c8` for R-ARTIST-2. They are
  not pushed. The gate reads the local checkout.
- The main session adds each new app file to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that
  file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-06.

- The binding pin is `24413f0` (`scripts/build-musicindex-ffi.sh`, the line `lib_revision=`).
- The artist inputs of a release are its `release_artist`, its `release_artist_source` and each row of its
  `publisher` include with the direction `music_to_publisher`. Do not filter on `music_names_publisher`. The release
  page already reads `GET /v1/feeds/{guid}` with `include=publisher`.
- The app keeps the artist inputs in the Library file. A `LibraryRelease` and a `LibraryTrack` get one optional
  value with these inputs. A track keeps the inputs of its release, not of the track artist. An old Library file
  decodes with no inputs.
- When **Artists** shows, the app reads `GET /v1/feeds/{guid}?include=publisher` one time for each feed GUID of a
  Library item with no inputs. It writes the inputs to the Library file. A failed read leaves the item with no
  inputs. Such an item gives no artist row.
- `releaseArtistRow` of `MusicIndexFFI` gives the artist row of each feed GUID of the Library. The feed GUIDs are
  the releases and the feeds of the single tracks. A release with two or more artist pages shows under each of them
  (R-ARTIST-2 item 2).
- The group of an artist page comes from `artistGroup(rowKind: .publisher, facts:, playlistLinks:)`. The facts come
  from one read of `GET /v1/feeds/recent?medium=publisher&include=link_facts&limit=200` through
  `MusicIndexClient.all`, with its limit of ten pages. The app reads it only when one or more artist pages show. It
  keeps the result in memory for one hour, as `FollowedFeeds.readInterval`. A pull to refresh reads it again.
  On 2026-12-06, api.musicindex.org has 1,797 publisher feeds, which is 9 pages.
- `playlistLinks` is true when `GET /v1/node/capabilities` names `playlist_links`.
- The app reads the facts only when `include_params.feed_list` of the capabilities names `link_facts`. When it does
  not, or the read fails, **Artists** has no groups. It shows one list of each row, with no group heading and no
  hollow dot.
- Operator choice (the orchestrator selected it), 2026-12-05: an artist page with no facts row, or with a nil group,
  shows after the three groups. Its section has the heading **Other artists** and the intro text "The index gives no
  group for these artist feeds." R-ARTIST-1 does not name this case.
- A release with `.name(key:text:)` shows under the name row with that key in **Artist names with no feed**.
- The releases with `.noArtist` show in one row after each other section. The section has the heading
  **Unknown artist**, and the intro text "These releases name no artist." The row has the title **Unknown artist**
  and the detail "N releases". The row is not a link. It can be selected.
- The glossary row "Unknown artist" of musicindex `49bb1f9` (`docs/glossary.md`, ADR 0067 item 78) owns the word.
  That commit is not pushed. The website also shows the word on a release with an artist page and no artist name.
  This group holds only `.noArtist`.
- A followed artist joins the rows: an `artistPublisher` follow by its feed GUID, with the group of its facts. An
  `artistName` follow by its key, in **Artist names with no feed**. A followed artist with no Library item has the
  detail **Following**.
- The title of an artist page row is the title of its facts row. Else it is `remoteFeedTitle` of a link, then the
  follow name, then the feed GUID. The title of a name row is the `text` of `.name`. Else it is the follow name.
- "N releases" counts the different feed GUIDs of the Library items of the row: "1 release", "2 releases".
- **Newest** and **Oldest** use the newest `releaseDate` of the Library items of the row. A row with no date is last
  in each direction (ADR 0044 item 11). The sort applies in each group (R-ARTIST-1 item 3).
- The group headings and intro texts are the texts of musicindex.org (`search.html`):
  - **Stated artists**: "These feeds state rel="artist"."
  - **Inferred artists**: "No feed states rel="artist". The releases link back and credit this name."
  - **Artist names with no feed**: "These names come only from release credits. No artist feed confirms them."
- A group with no row does not show. In the tile view, a row of **Inferred artists** has the hollow dot (ADR 0044
  item 13). Use `hollowDot` of `ListControls.swift`.
- **Select** is also in the title row of **Artists** (ADR 0044 item 23). A selected artist row stands for each
  Library release and single track of the row. A row with no Library item cannot be selected. The count of the
  selection bar uses "1 artist", "2 artists". The actions are the actions of **Releases**.

## Open

- Open: a repeatable `feed_guid` filter on `GET /v1/feeds/recent`. The operator decides.

## Goal

**Artists** of the Library shows the artists of the Library items and the followed artists in the groups of musicindex
ADR 0057 R-ARTIST-1. A release with two artist pages counts under each of them.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Artist rules | reuse | Vendor/musicindex-ffi/MusicIndexFFI | `releaseArtistRow`, `ReleasePublisherLink`, `ReleaseArtistRow`, `artistGroup`, `PublisherFacts` and `ArtistListGroup` of musicindex-lib `24413f0`. |
| Binding build | extend | scripts/build-musicindex-ffi.sh | The pin goes to `24413f0`. |
| API routes | extend | Rainbrook/Core/MusicIndexAPI.swift | `PublisherRow` decodes the link fields. A route reads the publisher facts. |
| Capabilities | extend | Rainbrook/Core/NodeCapabilities.swift | It also gives `include_params.feed_list`. |
| Release data | extend | Rainbrook/Core/BrowserContext.swift | `Release` gets the artist inputs from `FeedResponse`. |
| Library items | extend | Rainbrook/Core/LibraryStore.swift | The items keep the artist inputs. |
| Artist rows | extend | Rainbrook/Core/LibraryLists.swift | `artists` gets the groups. |
| Follows | reuse | Rainbrook/Core/Follows.swift | The followed artists. |
| Selection | extend | Rainbrook/ListControls.swift | The sections get a heading and an intro text, and the selection gets the unit "artist". |
| Library tab | extend | Rainbrook/LibraryView.swift | It loads the data and draws the groups. |

## Files to read

- ADR 0044 items 4, 5, 8, 10 to 13 and 17 to 24. musicindex ADR 0057 §Decision.
- `../../musicindex-lib/docs/tasks/publisher-task-002.md`, its "Operator choice" lines.
- `../../musicindex-lib/ffi/src/publisher.rs` and `../../musicindex-lib/ffi/tests/swift/publisher/main.swift`.
- [Mockup task 022](mockup-task-022-curator-rows.md). Follow its pattern for the data read and the map to the binding
  types.
- Each file of "Base components", and the tests `LibraryListsTests`, `LibraryStoreTests`, `MusicIndexAPITests`,
  `BrowserContextTests` and `FollowsTests`.

## Files to change

- Changed: each file of "Base components" with the status `extend`, and their tests.
- New: one Core file for the artist data and the artist sections, for example `Rainbrook/Core/LibraryArtists.swift`,
  with its test file. Name it in the report.

## Do not touch

- All documents and `project.pbxproj`.
- `../../musicindex-lib`. Report a defect in it. Do not correct it.
- **Public** and the curator rows of task 022.

## Constraints

- Do not copy a rule of the binding into Swift: the artist pages of a release, the name key, the group of a feed or
  the role words (musicindex ADR 0117 R-CORE-1). Swift maps the API rows to the binding types. It joins the rows by
  feed GUID and by key, counts the feed GUIDs and sorts with `ListOrder`.
- `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`.
- Swift 6 language mode with strict concurrency.
- Each control has a touch target of 44 points or more and a VoiceOver name. The VoiceOver name of an artist row has
  the title, the group and the detail.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `MusicIndexAPITests`: a JSON `publisher` row with each link field decodes to a `ReleasePublisherLink`. A row with
   the direction `publisher_to_music` gives no link. The URL of the facts route has `medium=publisher`,
   `include=link_facts` and `limit=200`. A JSON facts row decodes to `PublisherFacts` with each field.
2. `MusicIndexAPITests`: `NodeCapabilities` gives `linkFacts` true only when `include_params.feed_list` names
   `link_facts`.
3. `LibraryStoreTests`: a Library file with no artist inputs decodes. An item with inputs encodes and decodes with
   the same inputs.
4. `BrowserContextTests`: a `FeedResponse` with two `music_to_publisher` rows gives a `Release` with two links in
   the sequence of the rows.
5. Test of the new Core file: a release with two artist pages, one stated and one inferred, shows under each of
   them. The stated group comes first, then the inferred group. Each row has "1 release".
6. Test of the new Core file: a release with `.name` and a followed `artistName` with the same key give one row in
   **Artist names with no feed**, with "1 release". A followed artist with no item has **Following**.
7. Test of the new Core file: an artist page with no facts row is in **Other artists**. A `.noArtist` release is in
   **Unknown artist**. With no facts, the result is one section with no heading.
8. Test of the new Core file: **Newest** puts a row with no date last, and **Oldest** also puts it last.
9. Test of the new Core file: the Library items of a selected artist row are each release and each single track of
   that row.
10. A search of `Rainbrook/` for `two_way_validated` and `remote_release_artist` gives results only in
    `Core/MusicIndexAPI.swift`.
11. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need an iPhone. Until that run, they are open.

1. Add a release whose artist feed states `rel="artist"`, and a release with no artist feed. **Artists** shows
   **Stated artists** first, then **Artist names with no feed**, each with its intro text. Compare the texts with
   musicindex.org.
2. Add a release with two artist pages. Each artist shows "1 release".
3. Select **Tiles**. A row of **Inferred artists** has the hollow dot.
4. Select **Newest**, then **Oldest**. The rows sort in each group, and a followed artist with no item is last.
5. Tap **Select**, select an artist and tap **Remove from Library**. Each release and track of that artist leaves
   the Library, and **Undo** brings them back.
6. With VoiceOver on, an artist row reads its title, its group and its detail.

## Escalation

Stop and report, with no further change, in these conditions:

- The binding of `24413f0` does not export `releaseArtistRow` or `artistGroup` with the types of this file.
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
