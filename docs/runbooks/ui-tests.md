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

## The Accessibility Audit

Each UI test calls `auditAccessibility(of:screen:)` on each screen that it opens (musicindex ADR 0148
R-UICHECK-5). The gate is a ratchet ([UI check task 002](../tasks/ui-check-task-002-audit-ratchet.md)).
`AccessibilityAuditBaseline.swift` lists the known issues:

- A line `AUDIT-NEW` is a new issue, and it fails the test. Correct the defect. If you cannot, add a baseline line
  with a comment that gives the cause.
- A line `AUDIT-FIXED` is a baseline issue that the audit did not find, and it fails the test. Remove its baseline
  line in the same commit.
- A line `AUDIT-SKIP` is a contrast issue of a disabled control, and it does not fail the test.

Each screen also gives one `AUDIT-COUNT` line. Find the lines in the test log in the `out` folder of the
`xctest_run` answer, or in the text attachments.
