# Run The UI Tests On Linux

This runbook is advisory. No ADR owns it.

The folder `UITests/` has one XCUITest target in its own Xcode project. That project has no app target, and the
test finds the app by the bundle identifier `org.musicindex.rainbrook`. Thus `Package.swift` and
`Rainbrook.xcodeproj` do not change.

`xtool` cannot build a test bundle. `xtool dev` has only the commands `generate-xcode-project`, `build`, `run` and
`build-server`. Use the `xcodebuild` of x86sim for the two builds.

## Steps

Run the commands from the repository root. Give `-derivedDataPath` as an absolute path, because `xcodebuild`
finds a relative path from the folder of the project.

1. Build the app for the simulator:

   ```bash
   /etc/aiwrap-x86sim tool xcodebuild -project Rainbrook.xcodeproj -scheme Rainbrook -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "$PWD/.build/x86sim-dd" CODE_SIGNING_ALLOWED=NO APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING=NO build
   ```

2. Build the test bundle and its runner:

   ```bash
   /etc/aiwrap-x86sim tool xcodebuild -project UITests/RainbrookUITests.xcodeproj -scheme RainbrookUITests -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "$PWD/.build/x86sim-uitests" CODE_SIGNING_ALLOWED=NO build-for-testing
   ```

   The runner is `.build/x86sim-uitests/Build/Products/Debug-iphonesimulator/RainbrookUITests-Runner.app`.

3. Turn on the device feature `xctest` with the x86sim tool `feature_set`. Then restart the device with
   `sim_restart`.

4. Run the x86sim tool `xctest_run`. Set `ui_test_runner` to the runner of step 2. Set `app` to
   `.build/x86sim-dd/Build/Products/Debug-iphonesimulator/Rainbrook.app`.

The answer gives the result of each test and the path of each screenshot attachment.

## The Test Data

The UI test starts the app with the index address `https://index.invalid` and the argument `-RainbrookUITestData`.
Then a debug build removes the stored data of the app. It keeps one test station
([UI check task 003](../tasks/ui-check-task-003-fixed-test-data.md)). It also keeps releases with a wide cover, a tall cover and no cover, and
**Releases** shows tiles ([tile task 001](../tasks/tile-task-001-square-cover-box.md)). Thus each
device gives the same screens. The run removes the stations and the wallet connection of the device. Run it only on a device that you make for the
test with `sim_add_device`, or on a pool device that you take with `phone_take`. Do not use a device of the
operator.

The baseline needs a device with the x86sim fidelity "high". When the screen scale is not 3, the test stops.
After a restart, apply `sim_fidelity` with the preset "high" again while the device operates. Without this step, Reduce
Transparency can stay on. Then the test stops before the first audit with the message "the device state is …".
The message gives the text size, the appearance and Reduce Transparency that the app reads.

## The Accessibility Audit

Each UI test calls `auditAccessibility(of:screen:)` on each screen that it opens (musicindex ADR 0148
R-UICHECK-5). The gate is a ratchet ([UI check task 002](../tasks/ui-check-task-002-audit-ratchet.md)).
`AccessibilityAuditBaseline.swift` lists the known issues:

- A line `AUDIT-NEW` is a new issue, and it fails the test. Correct the defect. If you cannot, add a baseline line
  with a comment that gives the cause.
- A line `AUDIT-FIXED` is a baseline issue that the audit did not find, and it fails the test. Remove its baseline
  line in the same commit.
- A line `AUDIT-SKIP` is a contrast issue of a disabled control, and it does not fail the test.

The harness runs `contrast` and `dynamicType` in two passes of their own, and the other types in a third pass:

- With all types in one pass, a contrast issue can have no element. Then the test cannot name the control, and it cannot
  see that the control is disabled.
- With other types in the same pass, `dynamicType` gave 0 or 5 issues at random on an artist page that did not change
  (2026-12-30).

The passes `dynamicType` and `textClipped` set 12 text sizes, one after the other. XCTest does not wait until the app
shows a size. With many open pages, the app missed one or two sizes. Measured on 2027-01-01, **Notifications**:

| `dynamicType` passes | Result |
| --- | --- |
| 25 passes, and the app drew each size from XXXL | No issue |
| 4 passes, and the app missed a size from XXXL | An issue for each text of the screen |

On **Settings**, the pass `textClipped` did not find a known issue in 1 of 4 passes. Thus the app draws each size at
once when it has the UI test data (`drawEachTextSizeAtOnce` in `RainbrookApp.swift`). With this correction, 20 passes on
the two screens gave the same result each time.

The harness also does the `dynamicType` pass again when it finds a new issue, with a maximum of three passes. A new
issue fails the test only when each pass gives it. A line `AUDIT-RANDOM` is an issue that did not come again, and it does
not fail the test. Such a line can show that the app missed a size again.

Each issue line gives the frame of the element, and each audit stores a picture of the screen. Use the two to measure
the pixels of a contrast issue. The audit does not calculate the contrast of text on glass correctly, and it also
examines a row that is behind the mini player. The comments of the baseline name these two causes.

XCTest stops each pass after 15 s, and the `dynamicType` pass of the queue screen needs more on an x86sim device. The
parameter `timeLimit` of `auditAccessibility` gives a screen a longer limit. XCTest has no public setting for this limit.
Thus the harness changes the private XCTest class `XCAXAuditConfiguration`, only in the test runner. If a new Xcode
version does not have this class, the test stops with the error `NoTimeLimitSetting`.

`LiveRemindersUITests` starts the app in a time zone where the time is 0:31. A longer clock time, such as "11:10 AM", can
make two lines, and then other rows are behind the mini player. Its audits of **My Stations** and **Music** leave out
`elementDetection`. On **Music**, that check gives an issue for each row **Starting soon**, but each text has an element.
The test examines these elements by their names.

Each screen also gives one `AUDIT-COUNT` line. Find the lines in the test log in the `out` folder of the
`xctest_run` answer, or in the text attachments.
