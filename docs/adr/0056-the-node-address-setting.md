# ADR 0056: The Node Address Setting

- Status: accepted. Node task 001 gives the code. The visual criteria are open.
- Date: 2026-12-21
- Bar: crosses repositories. Rainbrook applies musicindex ADR 0157, and Rainbrook for Android uses the same labels.
  An agent can also make the opposite choice by mistake: before this record, the index host was fixed in the app.
- Related: [ADR 0058](0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md) items 12 and 14 (the row
  **Node** and the exception of **Save**).
- Uses: musicindex ADR 0157 R-NODE-1 to R-NODE-7. That record owns the node address, the service list, the
  overrides, the change flow and the address check. This record gives only the Rainbrook parts.
- Source: `docs/tasks/node-task-001-node-address-setting.md`.
- Revised: 2026-12-24, items 2 and 7. Operator choice, 2026-12-24, as the orchestrator session relayed: the page has
  no lyrics override.

## Context

Before 2026-12-21, `MusicIndexClient.defaultBase` held `https://api.musicindex.org`, and only a debug launch
argument could change it (ADR 0037 §The data source item 2). musicindex ADR 0157 gives each phone app one node
address, and musicindex-lib commit `1e3209f` gives its check and the service bases.

## Decision

### The page

1. The Settings root has the row **Node** directly before **Diagnostics** (ADR 0058 item 12). Its value is the host of
   the node address. The row opens the page **Node** (musicindex ADR 0157 R-NODE-7 item 1).
2. The page has, from the top: the field **Node address**, the section **Overrides** with **Index** and
   **Image cache**, the button **Save**, the button **Reset to musicindex.org**, and one result line. The page has no
   lyrics override (musicindex ADR 0157 R-NODE-4 items 1 and 5). Node task 001 step 8 gives the text of each label
   and cause. Rainbrook for Android uses the same text. Thus a change of a label is a change in the two apps.
3. The page keeps **Save**. It is the one exception to the rule that each setting applies at once
   ([ADR 0058](0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md) item 14). The cause: musicindex ADR
   0157 R-NODE-6 does not let an address apply before the app checks it. Rainbrook for Android has the same button.

### When a change applies

4. A good **Save** or **Reset** applies the new bases at once, with no restart. Each later index request uses the new
   index base. The library model, the Live tab list and the stations get the new base. The follows, the library
   contents and the downloads stay.
5. At start, the app uses the last good bases at once. It reads the service list again in the background when the
   last good read is more than 24 hours old (musicindex ADR 0157 R-NODE-6 item 4).
6. In a debug build, the launch argument `-rainbrook.musicIndexAPIBase` gives the index base, and the app reads no
   service list. The UI tests use it.
7. Rainbrook keeps the image cache base, and [ADR 0049](0049-the-shared-cover-loader.md) §The copies uses it.
   Rainbrook accepts the field `lyrics` of the service list, but it does not keep or use that base (musicindex ADR
   0157 R-NODE-4 item 5). It ignores a lyrics value that an earlier build stored.

### The guard

8. `scripts/check.sh` searches the source in `Rainbrook/` for a fixed index host or image cache host: the text
   `api.musicindex.org`, `musicindex.org/art`, `musicindex.org/v1`, `musicindex.org/podcast` and the string
   `"https://musicindex.org"`. A match stops the gate (musicindex ADR 0157 Check 3). The default node comes from
   `default_node()` of musicindex-lib. The tests and the links to the website pages are not in the search.

### A private http node

9. `NSAppTransportSecurity` has `NSAllowsLocalNetworking` in `Rainbrook/Info.plist` and in
   `Configuration/xtool-info.plist`. So the app can connect to an `http` node at a private address (musicindex ADR
   0157 R-NODE-1 item 4). The lib check permits no other `http` address.

### Durable And Situational Rules

Each item is situational. It describes the node setting of musicindex ADR 0157. A record that supersedes ADR 0157
supersedes the item that it changes.

## Invariants

- `NodeSettingsModelTests` proves the change flow, Reset and the start read with a fake network (musicindex ADR 0157
  Check 2).
- The guard of item 8 runs in `scripts/check.sh`.

## Acceptance Criteria

Mechanical:

1. `scripts/check.sh` passes with the guard and `NodeSettingsModelTests`.

Visual:

1. The row **Node** shows on the Settings root, and its page shows the node address with the overrides below it.
2. A failed change shows its cause, and the old value stays in the field.

## Consequences

- Until the website serves the service list, the list request gives 404. Thus the index base is
  `https://musicindex.org`, which serves `/v1/` and `/podcast/v1/` (observation of 2026-12-21 in node task 001).
- A person who runs only Stophammer can use Rainbrook with that index.
