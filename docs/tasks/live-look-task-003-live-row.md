# Live look task 003: The live row of the release page and the show page

- Decision: musicindex ADR 0140 R-LIVEROW-1 (`../../musicindex/docs/adr/`). The operator accepted the frames on
  2026-12-28.
- Mockup: `../../musicindex-research/research_notes/ui-design/mockups/show-page-live/iphone.png`. Where the frame and the
  rule differ, the rule applies.
- The bell of the release page: musicindex ADR 0172 R-PUSH-11 item 11.
- The crate: musicindex-lib `docs/tasks/feed-live-row-task-001.md` and `docs/tasks/feed-live-row-task-002.md`, commit
  `67df5f5`. The pin is now `b6af870` (musicindex-lib `docs/tasks/bell-off-pill-task-001.md`).

## Goal

A release page and a show page show the live item of the feed, and the person can start and stop its stream there.

## Requirements

1. The row follows R-LIVEROW-1 items 1 to 8. The state, the title and `playItem` come from `liveRow` of the page view.
2. **Playing** comes from `RadioPlayer.playingStream`. The row matches a live item with the live item GUID and the feed
   GUID. It matches a station with the address that plays. Thus a play from **My Stations** also gives **Playing**, also
   for a later start. The other addresses of a station do not count, because two feeds can have an equal alternate
   address.
3. A row with no `playItem` has no button, unless its stream plays. The app keeps no rule of its own for **Play**.
4. The runner gives the current Unix time with each answer, each clock event and each resume. The page sends no request
   while the app is not active, and it sends `closed` when it closes.
5. The release page has the bell when `hasLiveItem` is true, as the show page has.
6. The Library page of a saved show is a show page, so it has the row and the bell. The Library page of a private feed has
   neither, because the index has no page of that feed.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Page | extend | Rainbrook/BrowserPages.swift | It has the header, the runner and the bell. |
| Library page | extend | Rainbrook/PrivateReleasePage.swift | It has the header and the menu of a saved show. |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It gives the Unix time with each answer. |
| App state of a list | extend | Rainbrook/Core/SceneActivity.swift | The feed page gets the pause and the resume. |
| Player | extend | Rainbrook/RadioPlayer.swift | It gives the stream that plays, and it plays the live item. |
| Main control | extend | Rainbrook/Core/MainControlSymbol.swift | It gives the symbol and the spoken name of the button. |
| Live dot | extend | Rainbrook/LiveDot.swift | It takes its words from the crate. |
| Playing mark | reuse | Rainbrook/ListControls.swift | `NowPlayingBars` is the mark of a station row. |
| Start time | reuse | Rainbrook/Core/LiveStartTime.swift | It gives the input of `stationNextText`. |
| Bell | reuse | Rainbrook/LiveBell.swift | It has the action, the pill and the spoken name. |
| Live row | new | Rainbrook/FeedLiveRowView.swift | Searched Rainbrook/LiveView.swift and Rainbrook/StationsSection.swift. Their rows have a cover, and a tap on them plays. The round **Play** of LiveView.swift moved here. |
| Stream match | new | Rainbrook/Core/FeedLiveRow.swift | Searched Rainbrook/RadioPlayer.swift and Rainbrook/Core/LiveTab.swift. No code compares a stream with a live item. |

## Session choices

R-LIVEROW-1 items 2 and 5 own these choices.

- While the stream plays, the button has the symbol and the action of the player for that stream: Pause for HLS and Stop
  for Icecast (ADR 0035 §Pause and Stop). The frame shows the pause symbol, and the rule says that the button stops the
  stream.
- The row shows **Live now** while the stream connects or is on pause.
- The button has the size of the round **Play** in the Live tab. The frame shows a larger button.

## Mechanical acceptance criteria

1. `FeedLiveRowTests`: the fixture gives **Live now** for a show and a release, **Next** with no
   `playItem`, and no row. A start in the past gives no row.
2. `FeedLiveRowTests`: a play of the live item and a play of a station with the address of the row give **Playing**.
   A station that plays a different address does not.
3. `FeedLiveRowTests`: the page sends no request while the app is not active. This includes the read of the node options.
4. `LiveRemindersUITests` finds the row below the action row, its button, the row **Next** with no button, and the page
   with no row. It also finds the row and the bell on the Library page of a saved show.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Visual acceptance criteria

These checks are open for the operator on an iPhone.

1. The row agrees with the mockup in the light and dark themes.
2. At an accessibility text size, no text is cut.
3. A tap on the button starts the stream, and the row then shows **Playing**. A second tap stops the stream.
4. A stream that starts in **My Stations** gives **Playing** on the page of its feed.
5. The release page has the bell at the left of the information button.
