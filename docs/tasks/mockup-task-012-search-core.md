# Mockup task 012: Search reads the shared query text in Core

- Decision: [ADR 0042](../adr/0042-search-reads-the-shared-query-text.md) items 1 to 11 and 14 to 17, and its
  §Open Points.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 8, first of two task packets. Mockup task
  013 gives the views. The main session commits the two tasks together.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The binding moves to musicindex-lib `c03b25a`, the minimum commit of ADR 0042 §Open Points. Its file
  `ffi/src/search.rs` gives the Swift names: `searchPlan`, `searchNote`, `scopeNote`, `fieldListRows`,
  `exampleQueries`, `sortKey` and `orderKey`.
- Each scope reads one page of its request. The count of a scope is the count of the rows of that page (musicindex
  ADR 0118 R-QUERY-9 item 1).
- **Artists** keeps the rows of the publisher page whose `agreed_roles` has `artist`. **Labels** keeps the rows whose
  `agreed_roles` has `label`. A row with no known role shows only under **All**, with the type word **Feed**. A row
  with the role `curator` shows only under **All**, with the type word **Curator** (ADR 0042 item 9). An inferred
  artist of musicindex.org is not in **Artists**, because the row gives no stated role.
- The sorts **A to Z**, **Z to A**, **Newest** and **Oldest** sort the rows of the loaded page in the app.
  **Relevance** keeps the sequence of the node.
- The name rows of the field list come only for `artist:`. They read `GET /v1/artist-names` with the order key of
  the crate. The crate also asks for names of `release:`, `playlist:` and `host:`. Rainbrook gives no names for
  them until a record gives a source.
- When the node cannot give its capabilities, each option of `SearchPlanOptions` is `false`.

## Goal

Core gives these parts:

- The plan of the requests, the requests, the rows, the counts and the notes of the five scopes.
- The field list with its edit of the text, the name rows of `artist:` and the example queries.
- The capabilities of the node as `SearchPlanOptions`.
- No Swift copy of the order key and no live row in Search.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Binding build | extend | scripts/build-musicindex-ffi.sh | Change `lib_revision` to `c03b25a`. |
| Search plan, notes, field list, examples, order key | reuse | /home/citizen/build/musicindex-lib/ffi/src/search.rs | The crate owns the rules (ADR 0042 item 1). Swift writes no parser. |
| HTTP client | extend | Rainbrook/Core/MusicIndexAPI.swift | A route for a request of the plan and for `GET /v1/node/capabilities`. The search row reads `agreed_roles`. |
| Search results | extend | Rainbrook/Core/BrowserSearch.swift | Replace the 7 kinds with the 5 scopes. Delete the Live part and `sortKey`. |
| List sort | reuse | Rainbrook/Core/ListSort.swift | `ListSort` and `ListOrder` sort the rows. A result row is `ListSortable`. |
| Field list | new | Rainbrook/Core/SearchFields.swift | Searched Rainbrook/Core and ~/build/musicindex-lib/ffi on 2026-12-05. The crate gives the rows and the edit range. Core needs the text edit in UTF-16 and the name rows. |
| Node capabilities | new | Rainbrook/Core/NodeCapabilities.swift | Searched Rainbrook/Core on 2026-12-05. No code reads `GET /v1/node/capabilities`. |

## Files to read

- ADR 0042. musicindex ADR 0118 R-QUERY-7 to R-QUERY-9 and R-QUERY-21 in `~/build/musicindex/docs/adr/`. musicindex
  ADR 0085 R-SCOPE-1.
- `~/build/musicindex-lib/ffi/src/search.rs` and `~/build/musicindex-lib/ffi/tests/swift/search/main.swift` at `c03b25a`.
- `scripts/build-musicindex-ffi.sh`, `Rainbrook/Core/BrowserSearch.swift`, `Rainbrook/Core/MusicIndexAPI.swift`,
  `Rainbrook/Core/ListSort.swift`, `Rainbrook/Core/BoostSplit.swift` (the import of `MusicIndexFFI`).
- `Tests/RainbrookCoreTests/BrowserSearchTests.swift` and `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`.

## Files to change

- New: `Rainbrook/Core/SearchFields.swift`, `Rainbrook/Core/NodeCapabilities.swift`,
  `Tests/RainbrookCoreTests/SearchFieldsTests.swift`
- Changed: `scripts/build-musicindex-ffi.sh`, `Rainbrook/Core/BrowserSearch.swift`,
  `Rainbrook/Core/MusicIndexAPI.swift`, `Tests/RainbrookCoreTests/BrowserSearchTests.swift`,
  `Tests/RainbrookCoreTests/MusicIndexAPITests.swift`

## Do not touch

- All documents, `project.pbxproj` and each file outside `Rainbrook/Core/`, `Tests/RainbrookCoreTests/` and
  `scripts/build-musicindex-ffi.sh`.
- `LiveTab` and its tests. The Live tab keeps `LiveTab.matching` if it has a caller there. Delete it only when no
  caller stays.

## Constraints

### The scopes and the requests (items 1 to 10)

- `BrowserSearch.Scope` has `all`, `releases`, `tracks`, `artists` and `labels`, in this sequence. The titles are
  **All**, **Releases**, **Tracks**, **Artists** and **Labels**.
- A run gets `searchPlan(text:options:)`. For `.send`, Core sends each request that is not nil with its own type:
  `feed`, `track` or `publisher`. It sends `q` when the request has one, then each parameter in the sequence of the
  crate. It adds no other filter. For `.skip`, Core sends nothing.
- Under **All**, the feed request always has `type=feed` (ADR 0042 §Open Points).
- Each scope keeps its rows, its count and its note. The note of a run that sends nothing is
  `searchNote(text:options:library:)` with `.absent`. A scope whose entity has no request gets
  `scopeNote(text:options:entity:)`.
- **All** shows the rows of each entity, a maximum of 5 for each. The publisher rows of **All** include each role.
- A read error keeps the earlier rows and sets the unavailable state, as now (ADR 0037 §The data source item 6).
- No search reads a live item. Delete `liveRows` and the Live kind.
- `BrowserSearch.Sort` has `relevance` and the four cases of `ListSort`. **Relevance** is the default.

### The counts (item 6)

- `BrowserSearch.countText(scope:)` gives "20" for 20 rows and no more page, "20+" for 20 rows and more pages, and
  `nil` for a scope that did not load, for **All**, and for 0 rows with more pages.
- `BrowserSearch.countLabel(scope:)` gives the name for VoiceOver, for example "Releases, 20 or more results"
  (R-QUERY-9 item 4).

### The field list and the examples (items 11, 12 and 15)

- `SearchFields` in Core wraps `fieldListRows(text:cursor:library:options:)` with `.absent`. The cursor is a
  UTF-16 offset.
- `apply(row:to:)` replaces the `edit` range of the text with the row and gives the new text and the new cursor in
  UTF-16. A field row puts its token. A value row puts the token and the value word, then one space.
- When `names` has the token `artist:`, Core reads `GET /v1/artist-names` from the prefix. It keeps the names whose
  `sort_name` starts with `sortKey(text:)` of the binding, a maximum of 8. A name row puts `artist:` and the name in
  quotes when the name has a space.
- `examples(options:)` gives `exampleQueries(options:)`.

### The capabilities (§Open Points)

- `NodeCapabilities.read(client:now:)` reads `GET /v1/node/capabilities` and gives `SearchPlanOptions`:
  `sendExclusionsOnly` from `search_exclusion_only`, `searchMedium` from `search_medium` and `searchRoleFilter` from
  `search_role_filter`. A read error gives `false` for each.

### The order key (item 4)

- Delete `BrowserSearch.sortKey`. Each caller uses `sortKey(text:)` of `MusicIndexFFI`. Delete the inline order key
  vectors of `BrowserSearchTests`. The case file of the lib tests them (item 16).

### All code

- `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `BrowserSearchTests`: with a stub client, `artist:"mira quell" kind:single` gives the requests of the plan, each
   with its type, `q` only when the plan has it, and the parameters of the crate.
2. `BrowserSearchTests`: `-host:"wavlake.com"` gives the requests of the plan for the options with
   `sendExclusionsOnly` `true`, and no request and the note of the crate for `false`.
3. `BrowserSearchTests`: the count texts "20", "20+" and `nil` of §The counts.
4. `BrowserSearchTests`: a publisher page with the roles `artist`, `label`, `curator` and no role gives the rows of
   **Artists**, **Labels** and **All** of §Operator choices.
5. `BrowserSearchTests`: a text that matches the title of a live item gives no live row, and the stub client gets
   no request for `/v1/live-items`.
6. `SearchFieldsTests`: an empty text gives no row of `is:`, `playlist:`, `has:` or `in:` (item 2).
7. `SearchFieldsTests`: `apply` of a field row and of a value row on a text with "é" and "🖖" gives the expected
   text and cursor.
8. `MusicIndexAPITests`: the capabilities route and the three options; an error gives `false` for each.
9. A search of `Rainbrook/` for `func sortKey` gives no result.
10. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes the Core tests. The iOS step can fail in
    `Rainbrook/SearchView.swift` only. Report each error there. Task 013 changes that file.

### Visual

This task has no visual criterion. Task 013 has the visual criteria of phase 8.

## Escalation

Stop and report, with no further change, in these conditions:

- `c03b25a` does not build with `scripts/build-musicindex-ffi.sh`, or a Swift name of §Operator choices is not in
  the generated file.
- A search row of the node has no `agreed_roles`, so **Artists** and **Labels** have no source.
- A name of the binding is the same as a name in `Rainbrook/Core/`.
- The iOS step fails in a file other than `Rainbrook/SearchView.swift`.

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
