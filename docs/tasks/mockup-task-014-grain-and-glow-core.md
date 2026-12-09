# Mockup task 014: The grain tile and the glow of a page header in Core

- Decision: [ADR 0041](../adr/0041-the-highlight-colors-segments-and-grain-of-musicindex.md) items 10 and 11.
  [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 31 (the glow). musicindex ADR 0021
  R-ART-5 in `~/build/musicindex/docs/adr/`.
- Plan: [mockup build plan](../plans/mockup-build-phase-plan.md), phase 9, first of four task packets. Task 015
  gives the page models, task 016 the page views and task 017 the player screen.
- The main session adds the new files to `Rainbrook.xcodeproj/project.pbxproj` at the commit. Do not change that file.

## Operator choices

Each choice is selected by Rainbrook on 2026-12-05.

- The method that draws the grain: Core computes the tile from the token text `grain.svg`. It reads the attributes
  of `feTurbulence` and `feColorMatrix` from that text and runs the turbulence algorithm of the SVG 1.1
  specification (§15.21 `feTurbulence`, the reference code in C). iOS has no renderer for this filter. A committed
  image can drift from the token and needs a resource step in xtool and in the project file.
- The reference of the tile is the render of `rsvg-convert` 2.63.4 of the token text, as raw RGBA bytes with no
  premultiplication, in `Tests/RainbrookCoreTests/Vectors/grain/grain-rsvg-2.63.4.rgba` (240 × 240 × 4 bytes). The
  main session made it with these commands:
  `rsvg-convert grain.svg -o grain.png` and `magick grain.png -depth 8 rgba:grain-rsvg-2.63.4.rgba`.
- The tolerance of the tile, after the first run of this task on 2026-12-05: 98 % or more of the bytes are within
  2 of the vector, and each byte is within 16. The first run gave 2,812 of 230,400 bytes with a difference of more
  than 2, with a maximum of 13.
- The main session found two causes of these differences. Cairo keeps each filter result as 8-bit
  premultiplied pixels, so the color has large rounding errors where alpha is low. The alpha of the last row and the
  last column differs at the edge of the filter region of rsvg. Each other alpha byte is exact. The browser of
  musicindex.org is a different renderer, so a byte-exact match with rsvg does not give the look of the website.
- The glow follows the method of musicindex.org in `~/build/musicindex/search.html`: `imageSample`,
  `relativeLuminance`, `contrastRatio`, `saturateColor`, `mutedGlowLayer`, `heroGlowOpacity` and `tuneHeroGlow`
  (lines 3684 to 3866), and the values of `.hero-glow` (lines 1286 to 1345) and of the two themes (lines 102 to 107
  and 179 to 184). `tokens.json` has no glow group. Until it has one, Core keeps these values in one Swift type that
  cites `search.html`. The orchestrator asks the website session for the group.
- The background of Rainbrook is the system color (ADR 0041 §Context): `#000000` in the dark theme and `#ffffff`
  in the light theme. This is an inference from the iOS values of `systemBackground`.
- The text on the glow uses `text` and `text-muted` of `tokens.json`, as `--text` and `--muted` of `search.html`:
  dark `#f5f5f7` and `#a1a1a6`, light `#1d1d1f` and `#5c5c62`. `ColorTokens.text` and `ColorTokens.textMuted` hold
  them. Changed by the main session after the second run on 2026-12-05: the muted gray of iOS (`#8a8a8e` as
  `secondaryLabel` gives it on white) has 3.44:1 on white, so the glow opacity was 0 in the light theme. Task 016
  draws the title and the subtitle of the header with these two colors.
- The entity color of the glow with no art is the entity pair of `ColorTokens` for the page kind.

## Goal

Core gives these parts:

- The pixels of the grain tile, from the token text.
- The grain opacity for a theme, and zero with Reduce Transparency.
- The glow of a page header: the art to show, the muted state, and the opacity that keeps the text at 4.5:1.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Token values | extend | Rainbrook/Core/ColorTokens.swift | Add the grain group: `tile-px`, `blend` and the two opacities. `ColorTokensTests` compares them with the token copy. |
| Color parse | reuse | Rainbrook/Core/ColorTokens.swift | `ColorTokens.components` reads `#rrggbb`. |
| Token copy | reuse | Tests/RainbrookCoreTests/Vectors/musicindex-assets/tokens.json | The source of `grain.svg` for the test. |
| Grain tile | new | Rainbrook/Core/GrainTile.swift | Searched Rainbrook/Core and /home/citizen/build/musicindex-lib on 2026-12-05. No code draws noise. musicindex.org uses the SVG filter of the browser. |
| Glow | new | Rainbrook/Core/HeaderGlow.swift | Searched Rainbrook/Core and /home/citizen/build/musicindex-lib on 2026-12-05. No code measures an image or computes a contrast ratio. |

## Files to read

- ADR 0041 items 10 and 11. ADR 0040 item 31. musicindex ADR 0021 R-ART-5.
- `~/build/musicindex/search.html` at the lines of §Operator choices.
- The SVG 1.1 specification §15.21 for `feTurbulence` and §15.10 for `feColorMatrix`, and the default
  `color-interpolation-filters: linearRGB`. The reference code of §15.21 is the source of the algorithm.
- `Rainbrook/Core/ColorTokens.swift` and `Tests/RainbrookCoreTests/ColorTokensTests.swift`.

## Files to change

- New: `Rainbrook/Core/GrainTile.swift`, `Rainbrook/Core/HeaderGlow.swift`, `Tests/RainbrookCoreTests/GrainTileTests.swift`,
  `Tests/RainbrookCoreTests/HeaderGlowTests.swift`
- Changed: `Rainbrook/Core/ColorTokens.swift`, `Tests/RainbrookCoreTests/ColorTokensTests.swift`

## Do not touch

- All documents, `project.pbxproj`, each file outside `Rainbrook/Core/` and `Tests/RainbrookCoreTests/`.
- The vector file `grain-rsvg-2.63.4.rgba` and `tokens.json`.

## Constraints

### The grain tile (ADR 0041 item 10)

- `GrainTile.pixels(svg:)` gives the width, the height and the RGBA bytes with no premultiplication. It reads
  `width` and `height` of `svg`, and `type`, `baseFrequency`, `numOctaves`, `seed` (default 0) and `stitchTiles` of
  `feTurbulence`. It applies `feColorMatrix type='saturate'` with its `values`. It gives `nil` for a text that it
  cannot read.
- The filter works in linearRGB. The result converts to sRGB, as the specification gives, before the bytes.
- The algorithm is the reference code of the specification, with its random number generator and its lattice. Do
  not use another noise function.

### The grain values (ADR 0041 items 10 and 11)

- `ColorTokens` gets `grainTile` (240), `grainBlend` ("overlay") and `grainOpacity` as a pair of numbers.
- `ColorTokens.grainOpacity(dark:reduceTransparency:)` gives the opacity of the theme, and 0 with Reduce
  Transparency.

### The glow (ADR 0040 item 31, musicindex ADR 0021 R-ART-5)

- `HeaderGlow.sample(rgba:)` takes 24 × 24 RGBA bytes and gives the colorfulness score and the 16 block colors, as
  `imageSample` does.
- `HeaderGlow.layer(samples:candidates:)` follows `tuneHeroGlow`. The candidates are the art URLs of the page, at
  most 8. A sample can be missing. It gives one of these values:
  - `art(urls, blocks)`: at most two of the most colorful art with a score of 18 or more.
  - `muted(blocks)`: no art has that score, and each candidate has a sample.
  - `tint`: the page has no art.
  - `nil`: no candidate has a sample, or some art has no sample and the others are black and white. The view then
    keeps the first art with the safe opacity.
- `HeaderGlow.opacity(layer:entity:dark:)` follows `heroGlowOpacity`, with the surfaces of §Operator choices and the
  `veil-top` of the theme. `HeaderGlow.safeOpacity(dark:)` gives `glow-safe`.
- `HeaderGlow` holds the values of `.hero-glow` and of the themes in one place, with a comment that cites
  `search.html` and the line numbers.

### All code

- `Rainbrook/Core/` imports only `Foundation` and `MusicIndexFFI`. Swift 6 language mode with strict concurrency.
- Write code comments in Simplified Technical English. Read `~/.agents/skills/asd-ste100/SKILL.md` first. A comment
  that states a rule names the ADR and the item.
- Do not commit. Do not stage files. Leave the changes in the working tree. The main session reviews and commits.

## Acceptance criteria

### Mechanical

1. `GrainTileTests`: `GrainTile.pixels(svg:)` of the `grain.svg` of the token copy gives 240 × 240 pixels. 98 % or
   more of the bytes are within 2 of the bytes of `grain-rsvg-2.63.4.rgba`, and each byte is within 16. The failure
   message gives the count, the largest difference and the first pixel.
2. `GrainTileTests`: a text with no `feTurbulence` gives `nil`.
3. `ColorTokensTests`: the grain values are equal to the `grain` group of the token copy. The opacity is 0 with
   Reduce Transparency (ADR 0041 §Acceptance Criteria).
4. `HeaderGlowTests`: a 24 × 24 image of one gray gives the score 0 and 16 equal blocks. A red and blue image gives a
   score of 18 or more.
5. `HeaderGlowTests`: `layer` gives `art` with the two most colorful URLs in the sequence of the score, `muted` for
   gray art, `tint` with no art, and `nil` when no sample loads.
6. `HeaderGlowTests`: `opacity` gives a value from 0 to 0.85 in steps of 0.01. For the result, each block color
   keeps the text and the muted text at 4.5:1 or more on the glow. For the result plus 0.01, one color does not,
   unless the result is 0.85.
7. `HeaderGlowTests`: for a white block in the light theme and a black block in the dark theme, the test gives
   the values of `heroGlowOpacity`. The test states each value and how it was computed.
8. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

### Visual

Task 016 has the visual criteria of the glow and the grain.

## Escalation

Stop and report, with no further change, in these conditions:

- The tile does not pass the tolerance of §Operator choices. Report the count of the bytes with a difference of more
  than 2, the largest difference and the first pixel. Do not change the tolerance or the algorithm to fit the vector.
- The method of `search.html` needs a value that §Operator choices does not give.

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
