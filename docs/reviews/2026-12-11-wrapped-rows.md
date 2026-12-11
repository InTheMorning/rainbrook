# Wrapped Rows At The Accessibility Text Sizes

Date: 2026-12-11. Owner of the rule: ADR 0044 item 51.

The shared label `LibraryItemLabel` shows its complete text at an accessibility text size. Each wrapper of the label
gets the change. The simulator `p3` ran the build with recorded answers of the index.

## Agent Checks

"First" is the size `accessibility-medium`. "Largest" is `accessibility-extra-extra-extra-large`.

| Screen | First, Light | First, Dark | Largest, Light | Largest, Dark |
| --- | --- | --- | --- | --- |
| **Tracks** tab | passed | [passed](2026-12-11-wrapped-rows/tracks-first-dark.png) | [passed](2026-12-11-wrapped-rows/tracks-largest-light.png) | passed |
| **Releases** tab | [passed](2026-12-11-wrapped-rows/releases-first-light.png) | passed | passed | passed |
| **Artists** tab | passed | not examined | passed | [passed](2026-12-11-wrapped-rows/artists-largest-dark.png) |
| Search, tracks | not examined | [passed](2026-12-11-wrapped-rows/search-first-dark.png) | [passed](2026-12-11-wrapped-rows/search-largest-light.png) | [passed](2026-12-11-wrapped-rows/search-largest-dark.png) |
| Search, releases | [passed](2026-12-11-wrapped-rows/search-releases-first-light.png) | not examined | not examined | [passed](2026-12-11-wrapped-rows/search-releases-largest-dark.png) |
| Library, **Tracks** | not examined | passed | [passed](2026-12-11-wrapped-rows/library-tracks-largest-light.png) | [passed](2026-12-11-wrapped-rows/library-tracks-largest-dark.png) |
| Release page | not examined | [passed](2026-12-11-wrapped-rows/release-first-dark.png) | [passed](2026-12-11-wrapped-rows/release-largest-light.png) | passed |

- The Library also passed with **Artists**, with **Releases** as rows and with the selection mode, at the largest size
  in Light.
- At the usual size, no row of the **Tracks** tab changed. Below the status bar, 11 pixels of the tab bar differ by 1
  of 255 color levels
  ([before](2026-12-11-wrapped-rows/usual-before.png), [after](2026-12-11-wrapped-rows/usual-after.png)).
- The letter rail of **Artists** passed at the largest size. A tap on M, K, Q and Z put the heading at the top. A
  scroll up after the jump to M showed the earlier artists in the correct sequence.
- The release page had a test answer with 12 copies of one track, to show numbers with two digits.

## Independent Review

ChatGPT (`gpt-6-astra`) found no defect in the app. It found two points, and this change corrects them:

- The guard in `ItemRowTests` did not examine the duration. It does now.
- The first text of this review said that no pixel changed at the usual size. The text above gives the exact count.

## Open Points

- The artist row of Search with the button **Follow** does not fit. At the largest size, the name breaks into
  "An/ge/ls/Ju/nk", and the button text also breaks ([screenshot](2026-12-11-wrapped-rows/search-artist-largest-light.png)).
  At the first size, the button text breaks into "Fol-/low". ADR 0044 item 51 gives no layout for this button. The
  operator selects one.
- At an accessibility text size, VoiceOver reads the duration before the Library state. The visual sequence is the
  same. At a usual size, the sequence did not change.
- These defects were there before this change:
  - The labels of the five result tabs of Search are cut ("Relea…").
  - The icons of the Library selection bar overlap at the largest size.
  - **Select** breaks into "Se-/lect" on a release page at the largest size.
- Not examined: the **Queue** and the playlist pages. They use the same label.
- The visual checks on an iPhone are open (ADR 0044 §Visual).
