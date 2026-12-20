# Settings Task 001: A Library Row In Settings

- Status: done
- Owner decision: Rainbrook ADR 0048 items 12 and 22 (revised 2026-12-20)

## Defect

Operator finding of 2026-12-20: a listener does not find **Download what you add** in the **Playback** row of
Settings. The toggle is on the Playback screen (`Rainbrook/PlaybackSettingsView.swift` lines 31 to 34), and the
root row shows only the stream quality.

## Change

1. `Rainbrook/Core/SettingsRoot.swift`:
   - Add the case `library` to `SettingsRootRow.Kind`, as the first case.
   - Add the parameter `downloadWhatYouAdd: Bool` to `SettingsRoot.rows` (first parameter).
   - Add the row `.init(kind: .library, title: "Library", value: downloadWhatYouAdd ? "On" : "Off")` as the first
     row, before **Playback**.
   - Change the doc comment to name ADR 0048 item 12 and the Library row.
2. New file `Rainbrook/LibrarySettingsView.swift`, `#if os(iOS)`, with the layout of `PlaybackSettingsView`:
   - One `Form` with one `Section` that holds the toggle **Download what you add**. Keep its line "Downloads each
     release and track that you add to the Library." Move the toggle, its `@State` and its `.onChange` from
     `PlaybackSettingsView`. Give the toggle `.accessibilityIdentifier("downloadWhatYouAddToggle")`.
   - `.navigationTitle("Library")` and `.navigationBarTitleDisplayMode(.inline)`.
   - Doc comment: "ADR 0048 item 22: the Library screen. Each change is stored at once (item 16)."
3. `Rainbrook/PlaybackSettingsView.swift`: remove the toggle, its `@State` and its `.onChange`. Do not change the other
   rows.
4. `Rainbrook/SettingsView.swift`:
   - Add `@State private var downloadWhatYouAdd = DownloadWhatYouAddSetting().isEnabled`. Update it in the function
     that `.onAppear(perform: reloadValues)` calls, the same as `streamQuality`.
   - Give `downloadWhatYouAdd:` to `SettingsRoot.rows`.
   - Add `case .root(.library): LibrarySettingsView()` to the `navigationDestination` switch.
5. If the Xcode project lists each Swift file (`Rainbrook.xcodeproj/project.pbxproj`), add
   `LibrarySettingsView.swift` to the app target, the same as `PlaybackSettingsView.swift`. If the project uses a
   synchronized folder, do not change the project file.
6. `Tests/RainbrookCoreTests/SettingsRootTests.swift`:
   - `testRowOrderAndAllSummaryValues`: add a loop over `downloadWhatYouAdd` in `[false, true]`. Assert the kinds
     `[.library, .playback, .wallet, .boosts, .savedFilter, .diagnostics, .about]`, the titles with "Library" first,
     and the value "On" or "Off" first.
   - `testSavedFilterValueIsOffForBlankTextAndTrimmedTextElse`: the saved filter row is now at index 4. Give the new
     parameter.
   - Find each other caller of `SettingsRoot.rows` (search the repository) and give the new parameter.

Do not change other files.

## Base components

| Component | Status | Location | Reason |
|---|---|---|---|
| Settings root rows | extend | Rainbrook/Core/SettingsRoot.swift | Add the Library row. |
| Download what you add setting | reuse | Rainbrook/Core/DownloadWhatYouAddSetting.swift | The stored value does not change. |
| Settings screen layout | reuse | Rainbrook/PlaybackSettingsView.swift | The new screen has the same layout. |

## Acceptance criteria

Mechanical:

- `SettingsRootTests` asserts the Library row first, with "On" or "Off". The main session runs `scripts/check.sh`.
- The app builds. The main session runs the build.

Visual:

- The Settings root shows **Library** above **Playback**, with "Off" at its end.
- The Library screen shows the toggle. The Playback screen does not show it.

## Rules

- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit.

## Result

- ChatGPT Terra made the changes. The main session read the diff, revised ADR 0048 items 12 and 22 and ran the gate.
- The x86sim screenshots show **Library** with "Off" above **Playback**, and the toggle on the Library screen.
- The glossary word of the row comes from the website session. Until then, the row uses "Library", the word of the
  tab.
