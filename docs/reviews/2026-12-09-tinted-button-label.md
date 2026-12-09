# Review: Tinted Button Label (musicindex ADR 0130)

- Date: 2026-12-09
- Owner: musicindex ADR 0130 R-ACT-13
- Build stamp: 0ab6256, clean. The code of the ADR 0130 commit is the same.
- Device: x86sim phone p3, iPhone, 402 x 874 points, screenshots at 3x.

## Scope

This review does the agent checks of R-ACT-13:

- Item 5: the contrast of the tinted label on the veil of a glow header.
- The screenshots of the Action row and of Follow, in dark and light.

The visual items 1 and 2 need the operator. Their gate is open.

## Method

1. A network mock replaces the cover of the release Digital Dust with a light
   image (beige #f2e4c4 with a lighter circle). This gives the worst
   glow for the light theme.
2. The script `measure.py` reads a region of each screenshot. It uses the most frequent
   pixel as the fill and the pixel with the highest contrast as the
   label. It gives the WCAG ratio.
3. The artist page uses the artist image, not the release cover.

## Result

The minimum is 4.5:1. Each label is at or above the minimum.

| Screen | Theme | Button | Fill | Label | Ratio |
|---|---|---|---|---|---|
| Release, light cover | Light | In Library | #dee6f0 | #0a57cd | 5.12:1 |
| Release, light cover | Light | Auto-boost | #dde5ef | #0a57cd | 5.07:1 |
| Release, light cover | Light | More | #dfe7f2 | #0a57cd | 5.17:1 |
| Release, light cover | Dark | In Library | #212a3a | #669fff | 5.47:1 |
| Release, light cover | Dark | Auto-boost | #212a3a | #669fff | 5.47:1 |
| Release, light cover | Dark | More | #1c2639 | #669fff | 5.75:1 |
| Artist Angels Junk | Light | Follow | #dbe0f3 | #0a57cd | 4.90:1 |
| Artist Angels Junk | Dark | Follow | #2a2a4c | #669fff | 5.19:1 |

The unit test `testAccentOnTintHasTextContrastOnEachTintBackground` also
checks the tint on each background token in the dark and the light theme.

## Finding: The System Bordered Fill

The first build used the system bordered button style. Its fill is darker than
accent-tint. In light, the Follow fill was #cdd6f1, and the label had 4.45:1.
That is less than the minimum.

Correction: `TintedButtonStyle` draws a capsule with the accent-tint fill. The
measurements above come from this style.

## Observation: The More Button Is Clipped

At the end of the scroll, the right edge of the Action row clips the More
button. This change did not cause it. It is not in the scope of ADR 0130.

## Screenshots

In `2026-12-09-tinted-button-label/`:

- `light-release-actions.png`
- `light-release-actions-more.png`
- `dark-release-actions-more.png`
- `light-artist-follow.png`
- `dark-artist-follow.png`

## Recheck For musicindex ADR 0131

- Owner: musicindex ADR 0131 R-ACT-14
- Build stamp: cbb1590, clean.
- Cover: a mock red cover (#e61e28 with an orange circle #ff5a3c). The
  musicindex responses come from `docs/tasks/design-b-task-003-recorded/`.

Each tinted button in the page header has a tint plate of `background`. The
label color is the new `accent-on-tint`.

| Theme | Button | Fill | Label | Ratio | ADR 0131 table, `background`, rest |
|---|---|---|---|---|---|
| Light | In Library, Auto-boost, More | #e1ebfa | #0954c6 | 5.64:1 | 5.66:1 |
| Dark | In Library, Auto-boost, More | #111f39 | #6ba2ff | 6.44:1 | 6.44:1 |

The fill is the same for each cover, because the plate is opaque. The light
value is .02 less than the table because of the rounding of the blend.

The pressed state is not in a screenshot. The test
`testAccentOnTintHasTextContrastInEachStateOnEachTintBackground` checks it on
the four surfaces.

Screenshots in `2026-12-09-tinted-button-label/`:

- `light-red-cover-actions.png`
- `dark-red-cover-actions.png`
