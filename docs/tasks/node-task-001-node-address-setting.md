# Node Task 001: The Node Address Setting

Status: done.
Owner: musicindex ADR 0157 (`~/build/musicindex/docs/adr/0157-*.md`, R-NODE-1 to R-NODE-7) and Rainbrook ADR 0056.

## Goal

Rainbrook gets one node address setting with an override for each service. musicindex-lib commit `1e3209f` gives
the address check and the service bases. The app has no address check of its own (R-NODE-5 item 1).

## Files To Read

- `~/build/musicindex/docs/adr/0157-*.md`
- `docs/adr/0056-the-node-address-setting.md`
- `~/build/musicindex-lib/ffi/src/node.rs` (the FFI names: `check_node_address`, `NodeAddressError`,
  `parse_service_list`, `service_list_url`, `node_services`, `ListResponse`, `Overrides`, `Services`,
  `ServicesError`, `default_node`)
- `Rainbrook/Core/MusicIndexAPI.swift`, `Rainbrook/FollowsModel.swift`, `Rainbrook/LibraryModel.swift`,
  `Rainbrook/StationsModel.swift`, `Rainbrook/SettingsView.swift`, `Rainbrook/Core/SettingsRoot.swift`
- `Rainbrook/Core/CachedLoads.swift` for the lock pattern of a `nonisolated` value

## Steps

1. Set `lib_revision=1e3209f` in `scripts/build-musicindex-ffi.sh`.
2. In `Rainbrook/Core/`, add a node settings store and a view model (`NodeSettingsModel`, `@MainActor`, testable
   on Linux). Keep in `UserDefaults`: the node address, the three overrides, the last good `Services`, and the time
   of the last good list read. The default node is `default_node()` of the lib. Do not write the host in Swift.
3. The change flow (R-NODE-6 items 1 and 2), for Save:
   - Check the node address and each nonempty override with `check_node_address`.
   - Send GET to `service_list_url(node)`. Status 200 gives `ListResponse.body`, 404 gives `notFound`, each other
     result gives `failed`.
   - Call `node_services`. Then send one GET to `INDEX/v1/node/capabilities` with the new index base.
   - Only when all steps pass, keep the values and the new `Services`, and apply them. Otherwise keep the old values
     and give the cause.
   - Send each request through a protocol that a test can replace. Use the `MusicIndexHTTP` protocol if it fits.
4. Reset (R-NODE-6 item 3): set the default node, remove each override, and run the same check of the default node.
   If the check fails, keep the default node and no override, and use the bases of R-NODE-3 for the default node.
   Choice of the main session, 2026-12-21: Reset never keeps the bases of the old node.
5. At start (R-NODE-6 item 4): use the last good `Services` at once. With no saved `Services`, use
   `node_services(node, .notFound, overrides)`. When the last good read is more than 24 hours old, read the list
   again in the background. A good read applies the new bases. A failed read or a bad list keeps the last good bases.
6. Apply at once, with no restart. `MusicIndexClient.base` becomes a value that can change, behind a lock, so each
   later read of `client.base` gives the new index base. The objects that keep the base from their construction get
   the new base: the FFI library model of `LibraryModel`, the `LiveTabList` and `liveRunner` of `FollowsModel`, and
   `StationsModel`. Keep the follows, the library contents and the downloads.
7. In a debug build, the launch argument `-rainbrook.musicIndexAPIBase` stays. When it is given, it is the index
   base, and the app reads no service list. The UI tests use it.
8. Settings root: a row "Node" after "Saved filter" and before "Diagnostics". Its value is the host of the node
   address. It opens the page "Node". The labels are agreed with Rainbrook for Android. Use them exactly:
   - Field "Node address", placeholder "https://musicindex.org" (from `default_node()`). Footer: "The node gives the
     addresses of the index, the image cache and the lyrics."
   - Section "Overrides": the fields "Index", "Image cache" and "Lyrics". Each placeholder shows the base that the
     node gives, or "None". Footer: "Leave a field empty to use the address from the node."
   - Button "Save". While it runs, it shows "Checking…", and the fields and buttons are disabled.
   - Button "Reset to musicindex.org".
   - Below the buttons, one line: "Saved." after a good change, or the cause in red after a failed change:
     - "The address is not valid: " and the text of the `NodeAddressError` or of the error of `node_services`.
     - "The node gave a list that is not valid."
     - "Rainbrook cannot connect to the node."
     - "The index answered with status N." (N is the status code.)
   - The fields of a failed change keep the text that the person typed. The kept values do not change.
   - Give each field and button an accessibility identifier that starts with `node-`.
9. Remove each fixed index host and image cache host from `Rainbrook/` (R-NODE-1, Check 3). Remove
   `MusicIndexClient.defaultBase`. Each user of it reads the current index base. The links to the website pages
   (`musicindex.org/rainbrook/...` and `musicindex.org/#feed=...`) are not service hosts and stay.
10. Add `NSAllowsLocalNetworking` to `NSAppTransportSecurity` in `Configuration/xtool-info.plist`.
    `Rainbrook/Info.plist` has it already.
11. Add a guard to `scripts/check.sh` (Check 3). It searches `Rainbrook/` (not `Tests/` or `UITests/`) for
    `api.musicindex.org`, `musicindex.org/art`, `musicindex.org/v1`, `musicindex.org/podcast` and the exact string
    `"https://musicindex.org"`. A match fails with this message:
    "Rainbrook ADR 0056 §The guard (musicindex ADR 0157 Check 3): FILE:LINE holds a fixed service host. Read the
    base from the node settings, or use default_node() of musicindex-lib."
12. Tests in `Tests/RainbrookCoreTests/NodeSettingsModelTests.swift` with a fake network (Check 2):
    - A good list and a 200 capabilities answer keep the new node and its bases.
    - A 404 list gives the node address as the index base and no image cache.
    - A bad list, a network error, and a capabilities answer of 500 each keep the old values and give the cause.
    - An address that is not valid sends no request.
    - Reset gives the default node and removes each override.
    - The start read: a read less than 24 hours old sends no request. An older read that fails keeps the last
      good bases.
    - An override replaces only its service.

## Acceptance Criteria

Mechanical:

- `scripts/check.sh` passes, with the new tests and the guard.
- The guard fails when `api.musicindex.org` is in a file of `Rainbrook/` (check it one time by hand, then undo).
- `NodeSettingsModelTests` covers each item of step 12.

Visual (the main session does these in x86sim):

- The row "Node" shows on the Settings root, and its page shows the node address with the overrides below it.
- A failed change shows its cause, and the old value stays.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Address check and service bases | reuse | ../../musicindex-lib/ffi/src/node.rs | The lib owns the check (R-NODE-5). |
| Index HTTP protocol | extend | Rainbrook/Core/MusicIndexAPI.swift | The node requests go through the same protocol. |
| Settings root rows | extend | Rainbrook/Core/SettingsRoot.swift | The new row "Node". |
| Lock around a value | reuse | Rainbrook/Core/CachedLoads.swift | The pattern for a base that can change. |
| Node settings model | new | Rainbrook/Core/NodeSettingsModel.swift | Searched Rainbrook/Core and musicindex-lib/ffi/src: no model keeps a node address. |

## Rules

- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit.
- Put large temporary files on the usual disk, not in `/tmp`. Remove your temporary files.
- If a step needs a design choice that this file does not give, stop and tell what is missing.

## Observation

On 2026-12-21, `https://musicindex.org/.well-known/musicindex.json` gives 404. Thus R-NODE-3 makes the index base
`https://musicindex.org` until the website serves the list. On that host, `/v1/node/capabilities`, `/v1/search` and
`/podcast/v1/feeds/recent` give 200. `/v1/liveitems` and `/socket.io/` give 404 there, but Rainbrook takes those
addresses from the feed, not from the index base. Operator choice, 2026-12-21, relayed by the orchestrator: commit
as ADR 0157 says.

## Result

- Rainbrook saves the node address and overrides when the checks pass. It then applies the new service addresses.
- `scripts/check.sh` passed. All 630 Linux tests passed. The total has 10 tests from `NodeSettingsModelTests`.
- The guard rejected a test file with `api.musicindex.org` in `Rainbrook/`. The test file was removed.
- The simulator app compiled and linked. The visual checks are open because the host could not make a user namespace.
- Main session: Reset now applies the default node at once (step 4). The gate passed with 630 tests. The guard
  failed on a probe file with `api.musicindex.org` in `Rainbrook/`. In x86sim, the row "Node" shows
  "musicindex.org". `http://example.com` gave "The address is not valid: Use a private IP address with http.", and
  `http://192.168.1.20:8008` gave "Rainbrook cannot connect to the node." The row kept "musicindex.org".
