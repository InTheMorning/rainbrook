# Mockup task 018: The glow values come from the glow group of tokens.json

- Decision: musicindex ADR 0021 R-ART-5 items 1 to 3 and ADR 0032 R-DOT-2 in `~/build/musicindex/docs/adr/`.
  [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 31.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 9. This task replaces the open point "`tokens.json`
  has no glow group" of §Phase order.
- Source: musicindex-assets `676b594` adds the group `glow` to `tokens/tokens.json`. The main session copied that
  file to `Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json`.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-06.

- The glow values go in `ColorTokens`, in the form of the grain group: Swift constants that `ColorTokensTests`
  compares with the token copy. Core does not read `tokens.json` at run time.
- `HeaderGlow.Style` keeps only the values that the group does not hold: the height, the insets and the transition
  time. These are layout values of the app, as ADR 0107 R-SITE-6 gives them for the website. Each other constant of
  `HeaderGlow.Style` is removed, and its users read the `ColorTokens` value.
- `HeaderGlow.sample(rgba:)` uses `sample-px` and `block-px` in place of the numbers 24, 6 and 576.
- `HeaderGlow.layer` uses `image-count` in place of the number 2, and `opacity-step` in place of 0.01.
- `ArtworkLoader.sample(for:)` stops a sample after `sample-timeout-ms` and then gives no sample.

## Goal

Each glow value that `tokens.json` holds comes from one Swift constant in `ColorTokens`. A test compares each
constant with the token copy. No copy of the `search.html` values stays in `HeaderGlow.swift`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Token values | extend | Rainbrook/Core/ColorTokens.swift | Add the glow group adjacent to the grain group. |
| Token test | extend | Tests/RainbrookCoreTests/ColorTokensTests.swift | Compare the glow constants with the token copy, as the grain test does. |
| Glow | extend | Rainbrook/Core/HeaderGlow.swift | Read the `ColorTokens` values. |
| Image sample | extend | Rainbrook/ArtworkLoader.swift | Add the time limit to `sample(for:)`. |

## Files to read

- `Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json`, the groups `grain` and `glow`.
- `Rainbrook/Core/ColorTokens.swift`, `Rainbrook/Core/HeaderGlow.swift`, `Rainbrook/PageHeaderView.swift`,
  `Rainbrook/ArtworkLoader.swift`.
- `Tests/RainbrookCoreTests/ColorTokensTests.swift`, `Tests/RainbrookCoreTests/HeaderGlowTests.swift`.

## Files to change

- Changed: `Rainbrook/Core/ColorTokens.swift`, `Rainbrook/Core/HeaderGlow.swift`, `Rainbrook/PageHeaderView.swift`
  (only the names of the values), `Rainbrook/ArtworkLoader.swift`, `Tests/RainbrookCoreTests/ColorTokensTests.swift`,
  `Tests/RainbrookCoreTests/HeaderGlowTests.swift` (only the names of the values)

## Do not touch

- All documents, `project.pbxproj` and `tokens.json`.

## Constraints

- Add one constant for each value key of the `glow` group: `blur-px`, `saturate`, `max-opacity`, `opacity-step`,
  `min-contrast`, `safe-opacity` (a pair), `tint-opacity`, `muted.entity-percent`, `muted.art-opacity`,
  `muted.art-blend`, `veil.top` and `veil.mid` (pairs), `veil.mid-stop`, `sample-px`, `block-px`, `candidates`,
  `image-count`, `min-colorfulness` and `sample-timeout-ms`. The note keys need no constant.
- Keep each value in the unit of `tokens.json`. A user converts it where it uses it. For example, `entity-percent`
  40 gives the tint 0.4, and `veil.top.dark` 25 gives 0.25.
- The behavior does not change. Each existing test of `HeaderGlowTests` passes with the same expected values.
- The failure message of each new assertion is the `message` of `ColorTokensTests`.
- Swift 6 language mode with strict concurrency. `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item. The comment of the glow group cites musicindex ADR 0021 R-ART-5,
  not `search.html`.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `ColorTokensTests`: each glow constant is equal to its key in the `glow` group of the token copy.
2. A search of `Rainbrook/Core/HeaderGlow.swift` for `search.html` gives no result.
3. A search of `Rainbrook/Core/HeaderGlow.swift` for `576`, `0.85`, `0.24`, `0.37` and `1.7` gives no result.
4. `HeaderGlowTests` passes with no change of an expected value.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

None. The values do not change.

## Escalation

Stop and report, with no further change, in these conditions:

- A value of the `glow` group is different from the value in `HeaderGlow.Style`.
- An existing expected value of `HeaderGlowTests` must change.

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
