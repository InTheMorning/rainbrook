# ADR 0041: The highlight colors, the segmented control and the grain of musicindex.org

- Status: accepted. Commit `624b80a` has the code of items 1 to 3. Phase 4 of the mockup build plan gives the code of items 7 to 9 and 12, and phase 9 gives items 10 and 11.
- Date: 2026-12-05
- Bar: crosses repositories. Rainbrook uses rules of musicindex ADR 0051 and ADR 0021, and values of
  `tokens.json` in musicindex-assets.
- Operator choice, 2026-12-05: Rainbrook uses the highlight colors, the segmented control, the selected
  look and the grain of musicindex.org. Rainbrook keeps its higher contrast for the base surfaces and the
  primary text. The orchestrator session relayed this request.
- Uses: musicindex ADR 0051 R-SEG-1 and R-SELECT-1, musicindex ADR 0021 R-ART-5, musicindex ADR 0068
  R-A11Y-1 item 3, musicindex ADR 0032 R-DOT-2.
- Operator choice, 2026-12-05: "i accept the rainbrook mockups". The orchestrator session relayed the acceptance.
  The mockups show the segmented control, the selected look and the grain of this record.
- Revised: 2026-12-18. Item 7 has the scope row of Search, which scrolls sideways (musicindex ADR 0149 R-PODSEARCH-1
  item 7).
- Revised: 2026-12-30. Operator choice, after a comparison of screenshots: all secondary text uses
  `color.*.text-muted`, in the dark and the light theme (items 6 and 7). The orchestrator session relayed the choice.
- Related: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) adds the page header,
  [ADR 0042](0042-search-reads-the-shared-query-text.md) the search scopes and
  [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md) the Library and Playlists segments
  that this record styles.

## Context

- Rainbrook used the iOS system blue as its tint, and `.red` for each error text. musicindex.org,
  Studio and HitIt use the accent and the status colors of `tokens.json`.
- musicindex ADR 0051 owns the segmented control and the selected look. Its scope line names
  musicindex.org, Studio and v4vmm, not Rainbrook.
- musicindex ADR 0021 R-ART-5 gives a page header a glow with film grain. musicindex.org draws the grain
  with `.hero-grain` in `search.html`.
- On 2026-12-05 musicindex-assets `9b146c0` added `color.*.fill-soft` and the `grain` group to
  `tokens.json`. Before that commit, `tokens.json` did not hold the tray color or the grain.
- Commit `624b80a` adds the accent, the accent tint and the danger color to Rainbrook, from the same
  operator choice. Item 1 restates that change.

## Decision

### The highlight colors

1. The tint of the app is `color.dark.accent` and `color.light.accent` of `tokens.json`. The app root
   sets it. `Rainbrook/Core/ColorTokens.swift` holds the values.
2. A selected chip has the fill `color.dark.accent-tint` and `color.light.accent-tint`.
3. An error text uses `status.dark.danger` and `status.light-icon-and-text.danger`. It does not use a
   system red.
4. A success or a warning text uses `status.dark.success` or `status.dark.warning`, and the values of
   `status.light-icon-and-text` in the light theme. On 2026-12-05 no view shows such a text.
5. The live dot keeps `entity.*.live` (ADR 0035 and musicindex ADR 0032 R-DOT-2). Red is only for an
   item that is live now.

### The base surfaces and the text

6. The screens keep the iOS system backgrounds, the grouped backgrounds and the primary label color. In the dark
   theme the background is black. This gives a higher contrast than musicindex.org.
   - All secondary text uses `color.*.text-muted`, and so does a gray icon beside it. Examples are a subtitle, a
     duration, a value, a section title and a footer. It does not use the iOS secondary label color. On a white
     background, that color has a contrast of 4.0:1, and musicindex ADR 0148 examines for 4.5:1.
   - The title of a page header on the glow uses `color.*.text` (ADR 0058 item 31).

### The segmented control

7. A segmented control follows musicindex ADR 0051 R-SEG-1:
   - The tray has the fill `color.*.fill-soft`.
   - The tray radius is `shape.segmented.track-radius`, and the space around the segments is
     `shape.segmented.track-space`.
   - A segment has the radius `shape.segmented.segment-radius`. Each segment has the same width. The scope row of
     Search is different: see the last part of this item.
   - A segment is 44 points high.
   - A segment that is not selected has no fill, the color `color.*.text-muted` and the medium weight.
   - A control has a maximum of 5 segments.
   - The scope row of Search follows musicindex ADR 0149 R-PODSEARCH-1 item 7. On a phone, that item replaces
     R-SEG-1 items 4, 5 and 8 for the search scopes. The row scrolls sideways, and each segment has the width of its label with
     `shape.segmented.label-space` at each side. The other parts of this item and items 8 and 9 apply.
8. The app uses one segmented control view for each segmented control. It does not use
   `Picker` with `.segmented`, because that style cannot show the selected look of item 9.

### The selected look

9. A selected segment follows musicindex ADR 0051 R-SELECT-1:
   - A gradient goes from `color.*.selected-top` to `color.*.selected-bottom`.
   - A 1 point inner edge has `color.*.selected-edge`.
   - A 1 point inner line at the top has `color.*.selected-highlight`.
   - The label keeps the label color and has the semibold weight.
   - The look has no other fill and no outer shadow.

### The grain

10. A page header with a glow has the grain of musicindex ADR 0021 R-ART-5:
    - The app draws the SVG text of the token `grain.svg` as a tile of `grain.tile-px` points. musicindex-assets
      has no file `grain.svg`. The token holds the SVG text.
    - The blend mode is `grain.blend`.
    - The opacity is `grain.opacity.dark` or `grain.opacity.light`.
11. With Reduce Transparency, the app draws no grain (musicindex ADR 0068 R-A11Y-1 item 3).

### Where the values live

12. `Rainbrook/Core/ColorTokens.swift` holds each value of this record. A test compares each value with
    the checked copy of `tokens.json`. `scripts/check.sh` compares that copy with musicindex-assets.
13. A change to a rule of musicindex ADR 0051 or ADR 0021 needs a superseding musicindex record. This
    record then follows it.

## How This Decision Is Checked

Mechanical:

- `ColorTokensTests` compares items 1 to 3 with the copy of `tokens.json`. Commit `624b80a` adds it.
- The task of items 7 to 11 extends `ColorTokensTests` for `fill-soft`, the `selected-*` colors,
  `shape.segmented` and the `grain` group.
- `ColorTokensTests` compares `text-muted` with the copy of `tokens.json`. It also fails when a file in
  `Rainbrook/` names the iOS secondary label color (items 6 and 7). The accessibility audit of the UI tests examines
  the contrast on the screens (`docs/runbooks/ui-tests.md`).
- A Core test gives the grain opacity as zero when Reduce Transparency is on.

Visual, for the operator:

- On an iPhone, in the dark and the light theme, compare these items with musicindex.org at a width of
  390 px: the tint, an error text, a segmented control with a selected segment, and a page header with
  grain.
- This check needs a Mac and an iPhone or a simulator. Until that run, the gate is open.

## Open Points

- The segmented control and the grain have no view until the code of ADR 0040, ADR 0042 and ADR 0044.
- No glossary entry is necessary. This record adds no shown word.

## Alternatives Considered

### The iOS system tint and the system red

This was the condition before commit `624b80a`. The operator asked for the colors of musicindex.org.

### All colors of musicindex.org, also the base surfaces

The operator asked for the higher contrast of the Rainbrook surfaces and primary text.

### Picker with the segmented style

It is less code. It cannot show the tray color, the gradient and the inner edges of R-SELECT-1.
