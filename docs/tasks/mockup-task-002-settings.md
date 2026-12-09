# Mockup task 002: Settings in four screens, with each change stored at once

- Decision: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) items 12 to 30.
  [ADR 0036](../archive/adr/0036-boosts.md) §Settings and §Overrides, as ADR 0040 changes them.
  [ADR 0039](../adr/0039-a-custom-daily-limit-and-no-limit.md) items 1 to 5 and 7.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 2.
- Depends on: [mockup task 001](mockup-task-001-keyboard.md), committed as `d07fdb9`.
- Operator choice, selected by Rainbrook, 2026-12-05 (plan §Phase order): the **Stations** section stays at the top
  of the Settings root until phase 3. The **Boost history** row stays at the end of the Boosts screen until phase
  10. **Download what you add** comes in phase 6.
- Operator choice, selected by Rainbrook, 2026-12-05: the error texts of the fields that ADR 0040 does not give
  follow the form of ADR 0040 item 27. They are in the table of §Constraints.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Goal

The Settings sheet has a root list with four rows: **Playback**, **Wallet**, **Boosts** and **Diagnostics**. Each
row opens its screen. Each change is stored at once, so Settings has no **Save** and no **Cancel**. Core gives the
result of each edit of a text field or a number field. An override has no artist target, and the app deletes the
stored artist overrides.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Edit result | new | Rainbrook/Core/FieldEdit.swift | Searched Rainbrook/Core, ~/build/musicindex-lib and ~/build/HitIt for an edit result or a field check type on 2026-12-05. None exists. BoostSettings.parseAmount and parseMinimumPlaySeconds give no error text. |
| Settings root model | new | Rainbrook/Core/SettingsRoot.swift | Searched Rainbrook/Core on 2026-12-05. SettingsView computes its rows in the view, and StreamSettingsDraft holds a draft for Save. |
| Boost settings | extend | Rainbrook/Core/BoostSettings.swift | Keep parseAmount and parseMinimumPlaySeconds. The edit results call them. |
| Daily limit | reuse | Rainbrook/Core/SpendingLimit.swift | DailyLimit.customRange gives the range of the custom field. |
| Override store | extend | Rainbrook/Core/BoostOverride.swift | Remove the artist targets, and drop stored artist overrides. |
| Settings sheet | extend | Rainbrook/SettingsView.swift | It becomes the root list. |
| Playback screen | new | Rainbrook/PlaybackSettingsView.swift | Searched Rainbrook/ on 2026-12-05. The rows are in SettingsView. Move them. Do not copy them. |
| Wallet screen | extend | Rainbrook/WalletSettingsView.swift | It becomes a screen with the wallet items only. |
| Boosts screen | new | Rainbrook/BoostsSettingsView.swift | Searched Rainbrook/ on 2026-12-05. The boost rows are in WalletSettingsView. Move them. Do not copy them. |
| Auto-boost screen | extend | Rainbrook/AutoBoostSettingsView.swift | It stores each change at once and gets the daily limit. |
| Daily limit part | extend | Rainbrook/DailyLimitPicker.swift | It stores each valid change and shows the error. |

`Rainbrook/Core/StreamSettingsDraft.swift` and its test go away, because ADR 0040 item 14 removes **Save**.

## Files to read

- `docs/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md` §The Settings root to §The Diagnostics screen
- `docs/adr/0036-boosts.md` §Settings and §Overrides
- `docs/adr/0039-a-custom-daily-limit-and-no-limit.md` §Decision
- Each file in "Files to change"
- `Rainbrook/RootView.swift` (it presents the sheet), `Rainbrook/PlaybackLogView.swift`,
  `Rainbrook/KeyboardDismissal.swift`, `Rainbrook/Core/QueueSettings.swift`, `Rainbrook/Core/ChimeSetting.swift`,
  `Rainbrook/Core/SpendingLimit.swift`, `Rainbrook/BoostModel.swift` (it calls `onDemandTargets`)

## Files to change

- New: `Rainbrook/Core/FieldEdit.swift`, `Rainbrook/Core/SettingsRoot.swift`, `Rainbrook/PlaybackSettingsView.swift`,
  `Rainbrook/BoostsSettingsView.swift`, `Tests/RainbrookCoreTests/FieldEditTests.swift`,
  `Tests/RainbrookCoreTests/SettingsRootTests.swift`
- Changed: `Rainbrook/Core/BoostSettings.swift`, `Rainbrook/Core/BoostOverride.swift`, `Rainbrook/SettingsView.swift`,
  `Rainbrook/WalletSettingsView.swift`, `Rainbrook/AutoBoostSettingsView.swift`, `Rainbrook/DailyLimitPicker.swift`,
  `Rainbrook/BrowserPages.swift`, `Rainbrook/BoostModel.swift`, `Rainbrook/Core/AutoBoostLine.swift`,
  `Rainbrook/Core/BoostStatusText.swift`, `Tests/RainbrookCoreTests/BoostOverrideTests.swift`,
  `Tests/RainbrookCoreTests/AutoBoostLineTests.swift`, `Tests/RainbrookCoreTests/BoostPlanTests.swift`
- The first run found four more files: `AutoBoostLine.swift`, `BoostStatusText.swift`, `AutoBoostLineTests.swift`
  and `BoostPlanTests.swift`. In them, remove only the artist override cases, their texts, their tests and the
  `artist` argument of the resolver. Do not change other lines.
- Deleted: `Rainbrook/Core/StreamSettingsDraft.swift`, `Tests/RainbrookCoreTests/StreamSettingsDraftTests.swift`

## Do not touch

- All documents, `project.pbxproj`, `StationEditorView.swift`, `PlaybackLogView.swift`, `BoostOverrideSheet.swift`,
  `BoostSheet.swift` and `PlayerView.swift`.
- The UserDefaults keys and the stored format of each setting, except the override list.
- The station rows. Move the **Stations** section to the top of the new root list with no other change.

## The API

The names are a proposal. If an existing type already has one of these names, stop and report.

```swift
/// ADR 0040 item 18: the result of an edit of a text field or a number field.
public enum FieldEdit<Value: Equatable & Sendable>: Equatable, Sendable {
    /// The view stores this value.
    case valid(Value)
    /// The view shows this text below the field and stores nothing.
    case invalid(String)
}

public enum SettingsEdit {
    public static func boostAmount(_ text: String, stored: Int) -> FieldEdit<Int>
    public static func minimumPlaySeconds(_ text: String, stored: Int) -> FieldEdit<Int>
    public static func customDailyLimit(_ text: String, stored: Int) -> FieldEdit<Int>
    public static func boostMessage(_ text: String) -> FieldEdit<String>
    public static func senderName(_ text: String) -> FieldEdit<String>
    public static func appName(_ text: String) -> FieldEdit<String>
}

/// ADR 0040 item 12: a row of the Settings root.
public struct SettingsRootRow: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case playback, wallet, boosts, diagnostics }
    public let kind: Kind
    public let title: String
    /// The short value at the end of the row. Nil for Diagnostics.
    public let value: String?
}

public enum SettingsRoot {
    public static func rows(
        streamQuality: StreamQuality, walletConnected: Bool, autoBoostOn: Bool
    ) -> [SettingsRootRow]
}
```

Use the real name of the stream quality type of `SettingsView`. If it is not `StreamQuality`, use that name.

## Constraints

### The edit results (ADR 0040 items 17 and 18)

| Field | Valid text | Error text |
| --- | --- | --- |
| Boost amount | a whole number from 1 to 100,000 (`BoostSettings.parseAmount`) | `Enter 1 to 100,000 sats. The amount stays N sats.` |
| Minimum play time | a whole number from 0 to 600 (`BoostSettings.parseMinimumPlaySeconds`) | `Enter 0 to 600 seconds. The time stays N seconds.` |
| Custom daily limit | a whole number in `DailyLimit.customRange` | `Enter 1 to 1,000,000 sats. The limit stays N sats.` |
| Boost message | a maximum of `BoostSettings.maxMessageLength` characters | `Use a maximum of 200 characters.` |
| From | a maximum of `BoostSettings.maxNameLength` characters | `Use a maximum of 64 characters.` |
| App name | a maximum of `BoostSettings.maxNameLength` characters | `Use a maximum of 64 characters.` |

- N is the stored value, with a comma for each group of three digits, for example `1,000`. Do not use the locale of
  the phone, so the text is the same in each test.
- The App name stores the text as the listener types it. An empty value gives the default "Rainbrook" when a boost
  is sent (ADR 0036 §Settings). Keep that rule where it is now.
- A view keeps the text of the field in `@State`. At each change, it calls the edit function. On `.valid`, it stores
  the value at once and shows no error. On `.invalid`, it shows the text below the field in the danger color of
  `ColorTokens` and stores nothing. When the screen opens, the field shows the stored value.
- The custom daily limit field is a text field with a number pad, not a `TextField` with `format: .number`, so the
  view can show the error.

### The Settings root (ADR 0040 items 12 to 15)

- `SettingsView` is a `NavigationStack` with a `List`. The sections, in this sequence:
  1. **Stations**, as now (plan §Phase order).
  2. The four rows of `SettingsRoot.rows`. Each row is a `NavigationLink` to its screen, with the value at the end
     in the secondary color.
  3. The footer "Each change applies at once.", then the version line with **Copy**, as now.
- The row values: **Playback** shows the shown name of the stream quality. **Wallet** shows "Connected" or "Not
  connected". **Boosts** shows "Auto-boost on" or "Auto-boost off". **Diagnostics** has no value.
- The toolbar has **Done** only. **Done** closes the sheet. Remove **Save**, **Cancel** and `StreamSettingsDraft`.
- The root reads the values again when a screen closes, so a changed value shows at once.
- `.keyboardDismissal(.screen)` stays on the root only while the root has a text field. If the root has no text
  field, remove it.

### The screens

- **Playback** (items 22 and 23): **Chime while connecting**, **Then play the station**, **Stream quality** and
  **HLS buffer**, in that sequence, and the footer of the current General section. Each change is stored at once in
  its store.
- **Wallet** (items 24 and 25): the wallet rows of `WalletSettingsView` with no daily limit and no boost row. The
  footer with a wallet is "The boost settings are on the Boosts screen." **Disconnect** keeps its confirmation.
  If the screen has no text field after the change, remove `.keyboardDismissal`.
- **Boosts** (items 26 to 28):
  - With no wallet: the first group is the text "Boosts need a wallet." and the button **Connect a Wallet**. The
    button opens the Wallet screen in the same navigation stack. The other rows are not active.
  - **Auto-boost**: a `NavigationLink` to `AutoBoostSettingsView`, with "On" or "Off".
  - The group **Each boost**: **Boost amount**, **Boost message**, **From** and **App name**, with the edit results.
  - The group **Last boost**: the result of the last boost, if there is one.
  - **Boost history**: the current link, at the end (plan §Phase order).
  - The screen applies `.keyboardDismissal(.screen)`.
- **Auto-boost** (item 29): the first group has **Auto-boost**, **Minimum play time** and **Once per song each
  day**, and no **Boost amount**. Its footer is "Auto-boost pays your boost amount of N sats, unless an override
  applies." with the stored amount. The group **Limit** has the `DailyLimitPicker` and **Sats sent today**, with the
  footer "The daily limit stops auto-boost, not a manual boost." Keep the groups **Where it applies** and
  **Overrides**. Each change is stored at once.
- **Diagnostics** (item 30): one row **Playback log**, a `NavigationLink` to `PlaybackLogView`. It can be a small
  view in `SettingsView.swift`.

### The overrides (ADR 0040 item 29)

- Remove the cases `artistName` and `artistPublisher` of `BoostOverrideTarget`. The resolver checks the release,
  then the station, then the default amount. Remove the parameter `artist`.
- `onDemandTargets` gives only the release target. Remove the parameter `followedArtistFeeds` if no other use needs
  it. Change `BoostModel.swift` to match.
- `BrowserPages.swift`: an artist page has no **Auto-boost** row. Only a release page keeps it.
- The store decodes the stored list one element at a time. An element that does not decode, such as a stored
  artist override, is dropped. When the read drops an element, the store writes the remaining list back at once.
  Thus the first read after the update deletes the artist overrides, and the other overrides stay.
- A test stores a JSON list with a release override, an `artistName` override and a station override, in the stored
  format of commit `d07fdb9`. After one read, the list has the release and the station override, and the stored
  data has no artist override.

### All code

- `Rainbrook/Core/` imports only `Foundation`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `FieldEditTests`: for the boost amount, "250" gives `.valid(250)`. "0", "100001" and "abc" give
   `.invalid("Enter 1 to 100,000 sats. The amount stays 100 sats.")` with a stored value of 100.
2. `FieldEditTests`: one valid and one invalid case for each other field of the table, with the exact error text.
   The custom daily limit test uses a stored value of 1000 and expects `1,000` in the text.
3. `SettingsRootTests`: the rows are **Playback**, **Wallet**, **Boosts** and **Diagnostics**, in that sequence,
   with the values of §The Settings root, for a wallet that is connected and one that is not, and for auto-boost on
   and off.
4. `BoostOverrideTests`: the stored artist override test of §The overrides. The precedence test checks the release,
   then the station, then the default.
5. A search of `Rainbrook/` and `Tests/` for `StreamSettingsDraft`, `artistName(key:` and `artistPublisher(feedGuid:`
   in override code gives no result. `Follow.Kind.artistName` stays.
6. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

These checks need a Mac and an iPhone or a simulator. Until that run, they are open.

1. Settings shows **Stations**, then **Playback**, **Wallet**, **Boosts** and **Diagnostics** with their values, the
   footer, the version line and **Done** only.
2. Change **Stream quality**, close Settings and open it again. The new value shows on the root row and on the
   Playback screen.
3. On the Boosts screen, type `0` in **Boost amount**. The error shows below the field. Close the screen and open it
   again. The field shows the last valid amount.
4. With no wallet, the Boosts screen shows "Boosts need a wallet." and **Connect a Wallet** opens the Wallet screen.

## Escalation

Stop and report, with no further change, in these conditions:

- A stored setting has no store type, and the view writes UserDefaults directly.
- A file that is not in "Files to change" uses `StreamSettingsDraft`, an artist override target or the `artist`
  parameter of the resolver.
- The Wallet screen needs a boost value that it does not show.

## Prompt for lower-context coding model

You are implementing one bounded task from a larger plan.

Implement only this task. Do not redesign the architecture.

Read:
- this file, then each file of "Files to read"

Goal:
- the items of "Goal", with the names of "The API"

Constraints:
- the items of "Constraints" and "Do not touch"

Before you finish:
- run the checks of "Acceptance criteria / Mechanical" and give their output
- give a list of each changed, new and deleted file
- do not commit and do not stage
