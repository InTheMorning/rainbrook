# Saved Filter Field: Three Places (2026-12-09)

musicindex ADR 0128 "What This Record Leaves Open" item 2 gives the place, the label and the help text of the
saved filter field to an app ADR. This review shows three places for the operator to compare. The app has no field
at this time. Each image is a mockup on a screenshot of the app, not app code.

The field holds one text, for example `-host:wavlake.com`. The text changes each catalog request: Search, the
recent releases, the artist pages, the public playlists and Live. It also changes the Library rows
(R-QUERY-27).

## Place A: A Row In Settings

![Place A](2026-12-09-saved-filter-field-places/place-a-settings.png)

A fifth row "Catalog filter" shows the saved text. The row opens a page with the field, its errors and the help
text.

- Good: the filter changes each tab, and Settings is the place for a value that changes each tab.
- Good: the page has space for the errors and the warnings of the crate and for the help text.
- Good: the row uses the existing row style of Settings. No new control is necessary.
- Bad: a person who sees fewer results in Search does not see the cause there. A second line on each filtered list
  must show the filter.
- Bad: a change of the filter needs three taps from Search.

## Place B: A Button Adjacent To The Search Field

![Place B](2026-12-09-saved-filter-field-places/place-b-search.png)

A filter button adjacent to the search field opens a sheet with the field. One line below the field shows the saved
text.

- Good: the filter shows where the person searches, and the person can see the cause of fewer results.
- Good: the change is one tap from Search.
- Bad: the filter also changes Live, the Library and the artist pages, but the button shows only in Search. A
  person can think that the filter applies to Search only.
- Bad: the search field gets less width.

## Place C: A Button In The Library Bar

![Place C](2026-12-09-saved-filter-field-places/place-c-library.png)

A filter button in the bar of Library opens the same sheet. One line below the list shows the saved text.

- Good: the Library rows show the filter result immediately.
- Bad: the filter also changes Search and Live, but the button shows only in Library.
- Bad: the bar of Library has Select and Sort and View. A third control makes the bar full.

## Recommendation

Place A, with the one line of the filter on each filtered list. Settings holds the values that apply to each tab,
and the line shows the cause of fewer results where the person sees them. The operator selects the place, and an
app ADR records it.

## Visual Checks Of The Data Path

The stamp in Settings shows edb32f8 with no "-dirty" text. That commit had the same code as the commit that adds
these screenshots. The phone has no network connection. The mock rules of the phone give the node capabilities with no
`list_filters` and the recent releases.

| Check | Result | Screenshot |
| --- | --- | --- |
| Saved text `-host:wavlake.com`, light: Search shows the note of the crate above the recent releases | Pass | [Light](2026-12-09-saved-filter-field-places/check-recent-partial-note.png) |
| The same, dark | Pass | [Dark](2026-12-09-saved-filter-field-places/check-recent-partial-note-dark.png) |
| No saved text: no line above the recent releases | Pass | [No text](2026-12-09-saved-filter-field-places/check-recent-no-text.png) |
| "Unknown artist" in the muted style | Open | The mock data has no row with a placeholder artist. |

The launch argument `-rainbrook.catalogFilter.text -host:wavlake.com` does not set the text, because the system
reads a value that starts with `-` as a second key. Give the value as a plist string:

```text
/etc/aiwrap-x86sim --phone p3 launch --terminate-running-process org.rainbrook.Rainbrook -rainbrook.catalogFilter.text '<string>-host:wavlake.com</string>'
```
