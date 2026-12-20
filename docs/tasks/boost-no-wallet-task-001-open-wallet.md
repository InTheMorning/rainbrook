# Boost No Wallet Task 001: A Boost Tap With No Wallet Opens The Wallet Page

## Defect

With no wallet, the player heart and the **Boost** button of the mini player do not help the listener. The
listener cannot find out why a boost does not occur, and cannot go to the wallet page from there.

Operator choice, 2026-12-20, relayed by the orchestrator session. With no wallet, the heart and the mini player
**Boost** button stay gray but are active. A tap opens the wallet page of Settings. With a wallet and no payable
target, the current behavior stays.

## Change

1. In `Rainbrook/Core/`, add one value type that gives the state of a **Boost** button from two inputs: the wallet
   is connected (`Bool`) and `TrackActions.isBoostActive`. The states:
   - `openSheet`: a wallet is connected and the boost is active. A tap opens the boost sheet (current behavior).
   - `inactive`: a wallet is connected and the boost is not active. The button is disabled (current behavior).
   - `openWallet`: no wallet is connected. The button is active, and it shows the gray color of the disabled
     state (`.secondary` foreground). A tap opens the wallet page.
   Put the type in an existing Core file about boost actions if one fits, else in a new file.
2. `BoostModel` (`Rainbrook/BoostModel.swift`) publishes if a wallet is connected. It reads `walletStore.connection()`,
   as it does before a payment. Add a function that reads it again. Call that function in a `.task` of the two buttons,
   and when the wallet sheet of item 3 closes. Until the first read ends, use `inactive` or `openSheet` as now, not
   `openWallet`.
3. The wallet page opens in a sheet, the same as the boost sheet opens `SettingsView` with `opensAutoBoost`
   (`Rainbrook/BoostSheet.swift:67`, `Rainbrook/SettingsView.swift:27-31` and `:194`). Extend that `init` with a
   start path for the wallet: `[.root(.wallet)]`. Do not make a copy of `SettingsView` or `WalletSettingsView`.
4. Apply the state to the player heart (`Rainbrook/PlayerView.swift`, near line 277) and to the mini player **Boost**
   button (`Rainbrook/RootView.swift`, near line 214).
5. VoiceOver: the label stays "Boost". In the state `openWallet`, add the hint "Set up a wallet to boost."
   Use `.accessibilityHint`. Keep the identifiers `boostButton` and `bolt.heart`.
6. Do not change the payment code, the auto-boost code or the boost sheet.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Settings sheet with a start path | extend | Rainbrook/SettingsView.swift | The boost sheet already opens Settings at a route. Add the wallet route. |
| Wallet connection read | reuse | Rainbrook/BoostModel.swift | `walletStore.connection()` already gives the wallet before a payment. |
| Boost actions of a track | reuse | Rainbrook/Core/TrackActions.swift | `isBoostActive` stays the input for a connected wallet. |
| Boost button state | new | Rainbrook/Core/ | Searched Rainbrook/Core/TrackActions.swift, Rainbrook/BoostModel.swift and Rainbrook/BoostsSettingsView.swift: no type combines the wallet and the boost target. |
| UI test launch | reuse | UITests/RainbrookUITests/LibraryPlaylistsUITests.swift | `launchApp(extraArguments:)` starts the app with the test data, which removes the wallet. |

## Tests

1. Core tests (in `Tests/RainbrookCoreTests/`) for the value type of item 1: the three states, from the four
   input pairs. A connected wallet with no target gives `inactive`.
2. A UI test in a new file `UITests/RainbrookUITests/BoostNoWalletUITests.swift`, or in the file of the UI tests
   of the player if one exists. Use `launchApp` of the existing UI tests (find it with grep). The test data has
   no wallet and has the mini player. The test taps the mini player **Boost** button (identifier `bolt.heart`) and
   expects the navigation title "Wallet". Then it closes the sheet, opens the player ("Open the player"), taps the
   heart (identifier `boostButton`) and expects "Wallet" again. Attach a screenshot of the player with the gray
   heart, and one of the wallet page, with `XCTAttachment` and `lifetime = .keepAlways`.
3. If the UI tests run `performAccessibilityAudit` on each new screen (see the existing tests), do the same, and do
   not add lines to `AccessibilityAuditBaseline.swift`. The main session adds a baseline line if the audit finds
   an issue.

## Checks

- `swift build --build-tests` and `swift test --skip-build` pass.
- Do not run the UI test. The main session runs it on x86sim.
- Write comments in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- Do not commit. Do not change files that this task does not name, and do not change ADRs. Temporary files of
  more than 100 MB go in `.build/`, not in `/tmp`.

## Acceptance Criteria

Mechanical:

1. The Core type gives `openWallet` with no wallet, `openSheet` with a wallet and a target, and `inactive` with a
   wallet and no target (Core tests).
2. With no wallet, a tap on the mini player **Boost** button and on the player heart shows the page "Wallet"
   (UI test, main session on x86sim).
3. `scripts/check.sh` passes (main session).

Visual (open until a person examines it):

1. With no wallet, the heart and the mini player **Boost** button are gray.
