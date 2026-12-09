# Operator Items: Header Labels And The Heart Bolt (2026-12-09)

This review records the agent visual checks of two operator items. The
screenshots are in `docs/reviews/2026-12-09-operator-header-heart/`.

- Item 1 is a defect correction. Its operator choice line is in
  `docs/tasks/mockup-task-016-page-views.md`.
- Item 2 is an operator change. Its operator choice line is in
  `docs/tasks/design-b-task-004-auto-boost-heart.md`.

## Builds

- The header screenshots come from build 18866b4. The heart screenshots come
  from build c312c9c. Each build had a clean stamp with no "-dirty" text.
- c312c9c changes only the fill style of the heart. The header code is the same
  in the two builds.
- The two stamps are earlier versions of the commit of this review. That commit
  adds only the documents and the screenshots to c312c9c.
- The phone was p3 with the "Digital Dust" release by Angels Junk.

## Contrast

The script measured each value from the screenshot pixels with the WCAG 2
formula. It uses the most frequent color of a region as the background. It
uses the frequent color with the largest luminance difference as the label.

| Control | Light | Dark |
| --- | --- | --- |
| Release Play label, white on accent | 6.03:1 | 3.90:1 |
| Playlist Play label, white on accent | 6.03:1 | 3.90:1 |
| In Library, accent on tonal fill | 4.57:1 | 4.20:1 |
| Auto-boost, accent on tonal fill | 4.57:1 | 4.20:1 |
| More, accent on tonal fill | 4.57:1 | 4.20:1 |
| Artist Follow, accent on tonal fill over the artist tint | 4.16:1 | 3.18:1 |
| Heart bolt on the filled part | 6.03:1 | 4.37:1 |
| Heart bolt on the empty part | 6.03:1 | 4.37:1 |

Before the correction, the light Play label had 2.8:1. After the correction, the label gets the
label color of the button style.

Four dark values and the light Follow value are less than 4.5:1. These values
come from the shared accent token, not from this change. The values of the
shared tokens are in `tokens/tokens.json` of musicindex-assets, and a
musicindex ADR owns them. This change does not change a token.

## Dark Play Label

A second correction (musicindex ADR 0042 R-ACT-4) gives the Play label the
on-accent color of musicindex ADR 0063 R-CHECK-5. The stamp in Settings shows
7c8bf70 with no "-dirty" text. That commit had the same code as the commit
that adds these screenshots. The phone is in dark mode.

| Screenshot | Label | Fill | Contrast |
| --- | --- | --- | --- |
| [Release header](2026-12-09-operator-header-heart/dark-play-release-header.png) | `#0b0d13` | `#2d7bff` | 4.98:1 |
| [Personal playlist header](2026-12-09-operator-header-heart/dark-play-playlist-header.png) | `#0b0d13` | `#2d7bff` | 4.98:1 |

The light label stays white at 6.03:1. The public playlist page uses the same
code as the release page, but the phone has no network route, so this check
did not open it.

## Header Results

- Play, In Library, Auto-boost and More on the release page: the labels show
  in their button colors in light and dark. Pass.
- Follow on the artist page: the label shows in the accent color. Pass.
- The personal playlist header uses the same header view. Play and More show
  the same colors as on the release page. Pass.
- Support links: not checked. The phone has no network route, so the artist
  page shows "musicindex is not available" and no support links. This check
  stays open.

## Heart Results

- Fill 0: the outline and the bolt show in the accent color. Pass.
- Fill 0.5, at 10 of 20 seconds: the bolt is accent above the fill line and
  background color below it. Pass in light and dark.
- Fill 1: the filled heart shows the bolt in the background color. Pass in
  light and dark.
- The fill 0 crops show the red mark. The previous play got an auto-boost with
  no wallet. ADR 0047 §The signals item 5 keeps the mark on the first play
  after it. This result is correct.
- The first build drew the filled part in the primary text color (black in
  light). Build c312c9c uses the tint style for the filled part, and the
  screenshots show the accent color.

## Open

- The support links check on a page with links.
- The human checks of the two items.
- The dark accent token values less than 4.5:1 go to the operator.
