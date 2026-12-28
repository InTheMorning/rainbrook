# Live look task 002: The rows of My Stations and the bell of the show page

- Decision: musicindex ADR 0140 R-STATION-1 items 4 and 6 and R-STATION-5 (`../../musicindex/docs/adr/`). The operator
  accepted the frames on 2026-12-28.
- Mockup: `../../musicindex-research/research_notes/ui-design/mockups/my-stations/iphone-a.png`. Where the frame and the
  rule differ, the rule applies.
- The bell: musicindex ADR 0172 R-PUSH-11 item 11.
- The crate: musicindex-lib `docs/tasks/station-row-task-001.md`, commit `d86e8b9`.

## Goal

A row of **My Stations** shows the cover, the name and the state of the station. The more button is its only control. The show page has a bell when its feed
has a live item.

## Requirements

1. The row follows R-STATION-5 items 1, 2 and 5 to 7. The plus button of the section header follows R-STATION-1 item 4.
2. `RadioPlayer.playingStation` gives the ID of the station that plays. It gives no value for a live item, for an
   on-demand track and for a station that connects.
3. The second line shows **Playing** from the player, or else `rowState` of the crate. With no value, there is no line.
4. **Report This Content** uses `liveItemGuid` of the row.
5. The app sends `Open` when the list shows, and `Close` when it does not show and no play waits. A cancel of a play sends
   no `Close` while the list shows.
6. The bell of the show page shows only when `hasLiveItem` is true.
7. The fixture `-RainbrookUITestLiveReminders` has a station for each state of the crate.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Station section | extend | Rainbrook/StationsSection.swift | It gets the new row and the plus button. |
| Artwork | reuse | Rainbrook/Artwork.swift | It takes the size of 56 points. |
| Live dot | reuse | Rainbrook/LiveDot.swift | It has the dot and the words. |
| Player | extend | Rainbrook/RadioPlayer.swift | It gives the station that plays. |
| Start time | reuse | Rainbrook/Core/LiveStartTime.swift | It gives the input of `stationNextText`. |
| Play wait | extend | Rainbrook/Core/StationPlayRequest.swift | It gives each time to send `Close`. |
| Bell | reuse | Rainbrook/LiveBell.swift | It has the action, the pill and the spoken name. |
| Show route | reuse | Rainbrook/Core/BrowserRoute.swift | `BrowserRoute.feed` gives the show page. |
| UI test data | extend | Rainbrook/Core/UITestLaunchData.swift | It gets four stations from a feed. |

## Session choices

Each choice is open for the operator.

- **Live now** has the red live dot, as in the other segments. The frame has no example of this state.
- The entries of the menu have icons, as in the other menus of the app. **Go to Show** has its chevron at the left.
- The menu of a station of the group `music` has only **Delete Station** and **Report This Content**. The label of its
  first entry is an open point of musicindex ADR 0140.
- A swipe to the left still deletes a station.
- The reads of the list also stop while the app is not active, as in the other lists of the app.
- The release page has no bell.

## Mechanical acceptance criteria

1. The fixture gives five stations and each state of the crate (`UITestLaunchDataTests`).
2. `StationPlayRequestTests` and `StationAdapterTests` check the times of `Close` and the end of the 60 s wait.
3. `ContentReportTests` checks the GUID of the live item during a read and after a failure.
4. `LiveRemindersUITests` finds each state, the plus button and no bell in **My Stations**. It finds the bell on the page of
   a show with a live item, and no bell on the page of a show with none.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual acceptance criteria

These checks are open for the operator on an iPhone.

1. The rows and the menu agree with the mockup in the light and dark themes.
2. At an accessibility text size, no text is cut.
3. The station that plays has the playing mark, the accent name and **Playing**. The simulator data has no stream that
   plays, so no agent check shows this state.
4. A tap on **Go to Show** opens the show page.
5. The bell of the show page is at the left of the information button.
