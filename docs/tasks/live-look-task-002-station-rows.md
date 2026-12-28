# Live look task 002: The rows of My Stations

- Decision: musicindex ADR 0140 R-STATION-1 items 4 and 6 and R-STATION-5 (`../../musicindex/docs/adr/`). The operator
  accepted the frames on 2026-12-28.
- Mockup: `../../musicindex-research/research_notes/ui-design/mockups/my-stations/iphone-a.png`. Where the frame and the
  rule differ, the rule applies.

## Goal

A row of **My Stations** shows the cover, the name and the state of the station. The more button is its only control.

## Requirements

1. The row follows R-STATION-5 items 1, 2 and 5 to 7. The plus button of the section header follows R-STATION-1 item 4.
2. `RadioPlayer.playingStation` gives the ID of the station that plays. It gives no value for a live item, for an
   on-demand track and for a station that connects.
3. The second line shows **Playing**, **Live now** or **Off air**.
4. The fixture `-RainbrookUITestLiveReminders` has a live station and an off air station of the group `podcast`.

## Work that waits

- **Next:** with the start time, **Stream** and the read after 60 s need the station state of musicindex-lib. Until
  then, a typed station has no second line while it does not play.
- The bell of the show page (musicindex ADR 0172 R-PUSH-11 item 11) needs a value in the page view of the crate. The
  value says if the feed has a live item.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Station section | extend | Rainbrook/StationsSection.swift | It gets the new row and the plus button. |
| Artwork | reuse | Rainbrook/Artwork.swift | It takes the size of 56 points. |
| Live dot | reuse | Rainbrook/LiveDot.swift | It has the dot and the words. |
| Player | extend | Rainbrook/RadioPlayer.swift | It gives the station that plays. |
| Show route | reuse | Rainbrook/Core/BrowserRoute.swift | `BrowserRoute.feed` gives the show page. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | It gets two stations from a feed. |

## Session choices

Each choice is open for the operator.

- **Live now** has the red live dot, as in the other segments. The frame has no example of this state.
- The entries of the menu have icons, as in the other menus of the app. **Go to Show** has its chevron at the left.
- The menu of a station of the group `music` has only **Delete Station** and **Report This Content**. The label of its
  first entry is an open point of musicindex ADR 0140.
- A swipe to the left still deletes a station.

## Mechanical acceptance criteria

1. The fixture gives four stations (`UITestLaunchDataTests`).
2. `LiveRemindersUITests` finds the live station as a button, finds the plus button and finds no bell in **My Stations**.
3. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual acceptance criteria

These checks are open for the operator on an iPhone.

1. The rows and the menu agree with the mockup in the light and dark themes.
2. At an accessibility text size, no text is cut.
3. The station that plays has the playing mark, the accent name and **Playing**. The simulator data has no stream that
   plays, so no agent check shows this state.
4. A tap on **Go to Show** opens the show page.
