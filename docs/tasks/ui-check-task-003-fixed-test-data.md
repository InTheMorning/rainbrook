# UI check task 003: The UI tests start the app with fixed test data

- Decision: musicindex ADR 0148 R-UICHECK-4 and R-UICHECK-5, with the ratchet of
  [UI check task 002](ui-check-task-002-audit-ratchet.md).
- Source: a message from the orchestrator session on 2026-12-18. The open point of task 002 is a defect of the gate:
  the baseline depended on the saved data of one device.
- Status: done on 2026-12-18.

## Goal

Each device and each run of the UI tests gives the same screens. The baseline comes from fixed test data, and the
test data uses no live station.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Station store | reuse | Rainbrook/Core/StationStore.swift | The test data writes the station with the store of the app. |
| Base address argument | reuse | Rainbrook/Core/MusicIndexAPI.swift | `MusicIndexClient.baseArgumentKey` sets the index address of a debug build. |
| Test data | new | Rainbrook/Core/UITestLaunchData.swift | Searched Rainbrook/, Tests/, UITests/ and ~/build/musicindex-lib on 2026-12-18. No code resets the stored data for a test launch. |
| App start | extend | Rainbrook/RainbrookApp.swift | A debug build applies the test data before each model reads its data. |
| UI test | extend | UITests/RainbrookUITests/LibraryPlaylistsUITests.swift | The test gives the arguments and audits **My Stations**. |
| Audit baseline | extend | UITests/RainbrookUITests/AccessibilityAuditBaseline.swift | The baseline comes from the test data. |

## Design

1. With the launch argument `-RainbrookUITestData`, a debug build does these steps before each model starts:
   - It removes the stored settings of the app and the contents of Application Support and Caches.
   - It removes the wallet connection from the Keychain.
   - It stores one station, "Test Station" with the stream `https://test-station.invalid/stream`, as the selected
     station. The `.invalid` host is reserved (RFC 2606), so the station reaches no live station.
2. The UI test also gives `-rainbrook.musicIndexAPIBase https://index.invalid`. Each index read gives the same failure
   on each machine, so the network does not change the screens.
3. A release build does not read the argument (`#if DEBUG`).
4. The Live tab of a new install opens on **Music**. The test opens **My Stations** and audits it as the screen
   `live-my-stations`, so the audit examines the station row.
5. The test sets Light Mode and the text size L, because the device settings change the contrast and the clipped
   text. When the screen scale is not 3, the test stops with a message. A device with the x86sim fidelity "fast"
   draws at 2x with Reduce Transparency.
6. With the test data, a debug build gives each window an identifier that starts with `rainbrook-ui-test-state`.
   It contains the text size, the appearance and Reduce Transparency that the app reads. The test stops with a
   message before the first audit when one value is not the baseline value. Thus a device in the incorrect state does not give a false new issue.
   The identifier is on the window and not on an audited element, because each baseline line names the identifier
   of its element.
7. A run removes the stations and the wallet connection of the device. Run it only on a device that you make for
   the test, or on a pool device that you take for the test. Do not use a device of the operator.
8. The baseline has 11 lines on the screens `launch`, `live-my-stations` and `library-playlists`. The cause comments
   stay.

## Acceptance criteria

Mechanical:

1. `UITestLaunchDataTests` (Linux): the reset removes the stored settings and files and stores only the test
   station. The station host ends with `.invalid`.
2. `xctest_run` of x86sim passes `testPlaylistsSegmentIsSelected` on the device p3, which had a saved live station
   before the run.
3. The same build passes on the device s1.
4. `scripts/check.sh` passes. It does not run the UI tests.
5. `UITestLaunchDataTests` (Linux): the state identifier changes when Reduce Transparency or the appearance changes.
6. On a device with Reduce Transparency, the UI test stops before the first audit with the state message.

Visual: none.

## Results

- `UITestLaunchDataTests` passed on Linux.
- `testPlaylistsSegmentIsSelected` passed on p3 and on s1 with the same build and the same 11 baseline lines. Each
  device was an iPhone 17 Pro with iOS 27.2 and the fidelity "high".
- s1 first had Reduce Transparency, because its fidelity changed from "fast" to "high" before a restart. The mini
  player bar then had a solid color, and the contrast issue of "Rainbrook" did not occur. After `sim_fidelity` with
  the preset "high" while the device operated, the bar was translucent and s1 gave the same issues as p3.
- The guard of the device state: x86sim had no device pool on 2026-12-18. Thus the run used the new device `uitest`
  (iPhone 17 Pro, iOS 27.2), which was made for the test. With the fidelity "high", the test passed with the same
  11 lines.
- With the preset "fast" and no restart, Reduce Transparency was on and the scale stayed 3. The test stopped before
  the first audit with `reduceTransparency=on` in the message.
- No device run examined a different appearance or text size. The Linux test examines the identifier for the
  appearance.
