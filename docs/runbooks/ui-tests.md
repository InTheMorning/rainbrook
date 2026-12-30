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

In one pass of all types, a contrast issue can have no element. Then the test cannot name the control, and it cannot see
that the control is disabled. The cause in XCTest is not known. The parameter `contrastAlone` examines contrast in its
own pass and gives the element. The audits of the pages with a disabled **Play** button use it. On six other screens, a
baseline line with the element `none` hides the names of such issues.

The audit of the queue screen leaves out the types `dynamicType` and `textClipped`. They stop at the 15 s limit
of XCTest on an x86sim device. After a change to the queue screen, take a shot of it at the largest text size and
examine the text.

The audit in `ExplicitTrackUITests` leaves out the type `dynamicType` because of the same limit. The audit
`animated-cover-release` does that check on the same page.

The audits in `LiveRemindersUITests` leave out the type `dynamicType`, but not the audit of **Music**. Its result is not
repeatable. In eight runs, the same texts gave 0 to 5 issues on **My Stations** and on **Notifications**. The cause is
not known. After a change to one of these screens, take a shot of it at a large text size and examine the text.
The audit of **My Stations** also leaves out `elementDetection`. The width of the start time of the row **Next** changes
the row height, and thus the part of the next section that shows behind the mini player.

Each screen also gives one `AUDIT-COUNT` line. Find the lines in the test log in the `out` folder of the
`xctest_run` answer, or in the text attachments.
