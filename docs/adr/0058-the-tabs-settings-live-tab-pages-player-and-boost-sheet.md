# ADR 0058: The tabs, Settings, the Live tab, the pages, the player and the boost sheet

- Status: accepted. The code exists. The visual acceptance criteria are open.
- Date: 2026-12-21
- Revised: 2026-12-24, items 12 and 13. The Settings root has four groups and an icon tile in each row. The setting
  of the row **Library** has the name **Auto-download** (operator choices, 2026-12-24, relayed by the orchestrator
  session).
- Revised: 2026-12-22, item 79. The empty text shows only after a read ended with no item.
- Revised: 2026-12-24, item 96. The page **Saved filter** has the toggle **Apply to public playlists** (musicindex
  ADR 0128 R-QUERY-25 item 8).
- Revised: 2026-12-24, items 39 and 51. In each state, the state icon of the player opens a menu (musicindex
  ADR 0126 R-LIBRARY-6).
- Revised: 2026-12-24, item 39 and the new items 97 to 100. The player screen shows the video of a source with a
  picture (musicindex ADR 0165 R-VIDEO-1 to R-VIDEO-3).
- Revised: 2026-12-24, item 12 and the new items 101 to 105. The Settings root has the toggle **Show explicit content**,
  and the lists and pages hide explicit items (musicindex ADR 0164 R-EXPLICIT-2 to R-EXPLICIT-4).
- Revised: 2026-12-24, the new items 106 to 109. An explicit item that shows has a mark, and the ⋯ menus have
  **Report This Content** (musicindex ADR 0164 R-EXPLICIT-5 and R-EXPLICIT-6).
- Revised: 2026-12-24, item 99 and the new item 110. A touch shows the playback controls of the full screen video
  (musicindex ADR 0165 R-VIDEO-2 items 5 to 7).
- Revised: 2026-12-24, the new items 111 to 116. The player screen has the source line and its menu (musicindex ADR 0165
  R-SELECT-1 to R-SELECT-5).
- Revised: 2026-12-24, the new item 117 and item 114. The Settings root has the statement for live shows (musicindex ADR
  0164 R-EXPLICIT-7), and musicindex ADR 0165 R-SELECT-3 item 2 now owns the position after a version.
- Revised: 2026-12-24, item 39. The main control of the player screen and of the mini player is a filled circle again
  (musicindex ADR 0154 R-GLYPH-1 item 8).
- Revised: 2026-12-24, items 111 and 113. A typed station with two streams has the source line, and its selection stays
  for the next play (musicindex ADR 0165 R-SELECT-6).
- Revised: 2026-12-24, items 32, 36 and 37 and the new items 118 to 123. The top bar of a page has the Information
  button. Its sheet has the support links of the page (musicindex ADR 0166 R-PAGEHEADER-1 and ADR 0167).
- Revised: 2026-12-24, items 111 and 113 and the new item 124. The menu of the source line has the group **Quality**
  (musicindex ADR 0165 R-SELECT-7).
- Revised: 2026-12-25, item 34. An artist page and a Backstage page have the sections **Albums and EPs** and
  **Singles** (musicindex ADR 0169 R-SINGLES-5).
- Revised: 2026-12-25, items 97 to 99 and 110. A blurred cover replaces the black bars, a turn of the phone opens and
  closes the full screen, and the cover square uses the full content width (musicindex ADR 0165 R-VIDEO-1 item 2,
  R-VIDEO-2 item 8, and R-VIDEO-4 items 3 and 4).
- Revised: 2026-12-26, items 39, 59 and 62. The button of the player and the sheet have the name **Queue**
  (musicindex ADR 0171 R-QUEUELOOK-2).
- Revised: 2026-12-26, items 27 and 53. The sender name has its own section on the Boosts screen, and the boost sheet has
  the row **Your name** (musicindex ADR 0145 R-ABOUT-5).
- Revised: 2026-12-27, items 12, 82 and 85 and the new items 125 to 127. The rows of the Live tab have a bell, and the
  Settings root has the row **Notifications** (musicindex ADR 0172 R-PUSH-11).
- Revised: 2026-12-28, items 6 to 8, 85, 87, 88, 90 and 125. The show page has a bell. A station row has a cover, a state
  line and only the more button, and the plus is in the section header (musicindex ADR 0140 R-STATION-5, operator choice
  of 2026-12-28).
- Revised: 2026-12-28, item 125 and the new item 128. The release page has a bell, and the release page and the show page
  have a live row (musicindex ADR 0172 R-PUSH-11 item 11 and ADR 0140 R-LIVEROW-1).
- Revised: 2026-12-28, items 59 to 61, 63, 65 and 125. An addition of more than one item shows a pill with **Undo**, and
  a bell shows no pill (musicindex ADR 0174 R-NOTICE-6 and ADR 0172 R-PUSH-11 item 4).
- Revised: 2026-12-30, the new item 129. The error line of a page has **Try Again**.
- Supersedes: [ADR 0048](../archive/adr/0048-the-tabs-settings-pages-player-and-boost-sheet.md) and
  [ADR 0051](../archive/adr/0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md).
  - ADR 0048, The tabs, Settings, the pages, the player and the boost sheet, had three "Changed by" lines (ADR 0051,
    musicindex ADR 0145 and musicindex ADR 0154) and six "Revised" lines. The row **Node** of ADR 0056 is a fourth
    change of item 12. ADR 0048 restated
    [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md).
  - ADR 0051, The Live tab has three segments and stations from a feed, changed ADR 0048 §The Live tab. Its items 1
    to 21 are items 75 to 95 of this record. [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md) changed
    its item 17, and item 91 includes that change.
- This record restates each live rule of ADR 0048 and ADR 0051 with their changes. It keeps the section names and
  the item numbers 1 to 74 of ADR 0048. Item N of ADR 0051 is item N + 74 of this record.
- Bar: crosses repositories. The rules apply musicindex ADR 0140, ADR 0145, ADR 0154, ADR 0155 and ADR 0157.
  The crate `musicindex-api` of musicindex-lib holds the Live tab and station logic.
- Uses:
  - musicindex ADR 0140 (the Live tab segments and the stations from a feed). It owns each rule of items 75 to 95
    that this record restates. This record owns only the items that name Rainbrook in their text.
  - musicindex ADR 0145 (`docs/adr/0145-the-about-screen-and-the-boost-text-notice-of-the-phone-apps.md` in
    musicindex), items 12, 27 and 53: the row **About**, no **App name** field, and the two boost text footers.
  - musicindex ADR 0154 (`docs/adr/0154-the-phone-apps-use-plain-glyphs-and-icon-only-slide-buttons.md` in
    musicindex), R-GLYPH-1: the edit button of a station row shows three dots with no circle (`ellipsis`). Item 8 of
    that rule gives the main control of item 39.
  - musicindex ADR 0155 R-NEW-9: the Live tab has no section **New from your artists**.
  - [ADR 0056](0056-the-node-address-setting.md) and musicindex ADR 0157: the row **Node** and its page.
  - musicindex ADR 0117 R-CORE-1 (the crates own the client logic), musicindex ADR 0121 R-IO-1 and R-IO-2, and
    musicindex ADR 0125 R-VIEW-1 (the step function and the time event).
  - musicindex ADR 0174 R-NOTICE-2, R-NOTICE-4 and R-NOTICE-6 (the pills of a removal and of an addition).
  - musicindex ADR 0165 (`docs/adr/0165-the-phone-apps-show-video-and-let-the-listener-select-a-source.md` in
    musicindex), R-VIDEO-1 to R-VIDEO-4: items 97 to 100 and item 110. R-SELECT-1 to R-SELECT-6: items 111
    to 116.
  - musicindex ADR 0164 (`docs/adr/0164-the-phone-apps-hide-explicit-items-by-default.md` in musicindex),
    R-EXPLICIT-2 to R-EXPLICIT-7: items 101 to 109 and item 117.
  - musicindex ADR 0167 (`docs/adr/0167-the-information-sheet-of-the-phone-apps.md` in musicindex), R-INFOSHEET-1 to
    R-INFOSHEET-7, and musicindex ADR 0166 R-PAGEHEADER-1 items 3 and 4: items 118 to 123.
  - musicindex ADR 0172 (`docs/adr/0172-a-node-service-sends-the-live-now-push.md` in musicindex), R-PUSH-7 and R-PUSH-11: items 125 to 127.
  - [ADR 0032](0032-curiohoster-socket-io-live-value.md) items 13 to 15 (the live value of a live item and of a
    station from a feed).
- Changes: [ADR 0007](0007-nwc-wallet-configuration.md) §Settings. The wallet items are on the **Wallet** screen.
  The daily limit is only on the Auto-boost screen.
- Changes: [ADR 0022](0022-playback-log-and-artwork-retry.md) §The playback log, the path "Settings › Playback log".
  The path is **Settings › Diagnostics › Playback log**.
- Changes: [ADR 0031](0031-episode-date-and-support-links.md) §The Support links button items 10 to 13. The
  player has no **Support links** button. The links are the group **Support links** of the info menu (item 49).
  The button row has the info button and the Library state icon of the song that plays (item 51). Items 14 to 16
  stay for the **Support links** button of a page (item 37).
- Changes: [ADR 0039](0039-a-custom-daily-limit-and-no-limit.md) §Decision item 6. The daily limit is only on the
  Auto-boost screen.
- Operator choice, 2026-12-05: "i accept the rainbrook mockups". The orchestrator session relayed the acceptance.
  The mockups are version 20 of the private artifact "Rainbrook settings and pages prototype"
  (`https://claude.ai/artifact/QdoMTg3qoR1UqJqYtXtFJU`). This record gives their screens in words.
- Operator choice, 2026-12-05: each setting applies at once. Settings has no **Save** and no **Cancel**. The page
  **Node** is the one exception (item 14).
- Operator choice, 2026-12-21, relayed by the orchestrator session: the page **Node** keeps **Save**, because
  musicindex ADR 0157 R-NODE-6 does not let an address that the app did not check apply (ADR 0056 item 3).
  Rainbrook for Android has the same button.
- Operator choice, 2026-12-05: the artist page has no **Auto-boost**.
- Operator choice, selected by the orchestrator session, 2026-12-05: an override has no artist target, and the app
  deletes the stored artist overrides. No screen sets an artist override, and a rule that no screen reaches is
  deleted (global rule "Delete dead things").
- Operator choice, 2026-12-05: the info menu of the player has no API JSON and no GUID.
- Operator choice, 2026-12-05: the boost sheet names the split of a target **Payments**, the word of musicindex.org
  (musicindex ADR 0085 R-WORD-2). The field name `split` of `podcast:valueRecipient` stays in the code.
- Operator choice, 2026-12-05: no build of Rainbrook went to a person other than the operator. Item 29 deletes the
  stored artist overrides with no message.
- Operator choice, 2026-12-05: Rainbrook copies the layout of musicindex.org where the app has the same screen.
- Operator choice, 2026-12-06: the edit button of a station row shows three dots (`ellipsis`, with no circle
  since musicindex ADR 0154 R-GLYPH-1), not the info symbol. The operator rejected the wrench and the pencil. The
  cause: the player uses the info button for a menu, and the gear is the Settings button of the tab.
- Revised: 2026-12-29, items 22, 32 and 59. The Play button of a page has a menu and a setting. The Play button, "Play N
  Singles" and **Shuffle** can remove the items of **Queue** (ADR 0034 §The Play button of a page and §Shuffle on a
  page). Item 22 has the row **Seek bar** (ADR 0035 §The seek of an on-demand item item 6).
- Operator choice, 2026-12-06: the mini player shows the track title and the artist of item 39, not the name of
  the source. Item 2 points to item 39, and item 40 names only the navigation bar.
- Operator choice, 2026-12-06: the Boosts screen keeps a **Boost history** row (item 28).
- Operator choice, 2026-12-07, relayed by the orchestrator session: "Boost history should be a collapsed row.
  Opening it should show color-coded items instead of all-flat color successes, partial and failure icons." The
  source is finding 7 of the operator findings of 2026-12-07 in musicindex-research. Items 57 and 58 give the rules.
- Operator choice, 2026-12-07: the row **At end of queue**, and one line below each row name in place of the footer
  (items 22 and 23). The source is Findings 1 and 2 of the
  [findings of 2026-12-07](../reviews/2026-12-07-manual-check-findings.md).
- Operator choice, 2026-12-09, relayed by the orchestrator session: the saved filter field is in the Settings root,
  in the same place as Rainbrook for Android ADR 0005 (option A). A row **Saved filter** opens a page with the field
  and its help text. The operator can change this choice at the human check.
- Operator choice, selected by Rainbrook, 2026-12-09: the saved filter field stores its text when the listener
  closes the keyboard and when the page closes, not at each change (item 70). Each part of a query is
  a different filter. A store at each change sends a new catalog request at each key.
- Operator choice, selected by Rainbrook, 2026-12-09: a warning shows in the `warning` color token, and an error in
  the `danger` color token of musicindex-assets.
- Operator choice, 2026-12-10, relayed by the orchestrator session: on the boost sheet, **Auto-boost** is above
  **Payments**. Item 52 gives the sequence.
- Operator choice, 2026-12-11, relayed by the orchestrator session: option A of the drawings of musicindex ADR 0139,
  the small pill. For one track, **Play Next** and **Add to Queue** show the same pill with a short text for
  approximately 3 seconds and with no **Undo**. A removal shows the undo pill (items 59 to 65).
- Operator choice, 2026-12-11, relayed by the orchestrator session: in Search, the mini player must not move up
  above the keyboard. It stays above the tabs, and the keyboard covers it, as in the system music apps. Item 2
  gives the rule.
- Operator choice, 2026-12-11: the operator accepted musicindex ADR 0140. Items 75 to 95 apply it.
- Orchestrator reading, 2026-12-11, of musicindex ADR 0140 R-STATION-2 items 4 and 5: when the selected live item has
  no stream, the row shows **Off air**. This is also true when a different live item of the feed has a stream.
- Operator choice, 2026-12-12, relayed by the orchestrator session, with no mockup: the **Support links** button
  leaves the player button row, and its links become the group **Support links** of the info menu. Its place in the
  row gets the Library state icon of the song that plays, with the states of a track row. The info
  menu gets the first group **Song: TITLE** with **Open Release**. Items 39, 49, 50 and 51 give the rules.
- Operator choice, 2026-12-20: the Settings root starts with the row **Library**, and its screen holds **Download
  what you add** (items 12 and 22). The cause: the listener did not find the download setting in the row
  **Playback** (operator finding of 2026-12-20, "Open Findings" of
  `research_notes/client-apps/rainbrook-port-status.md` in musicindex-research).
- Orchestrator choice, 2026-12-30: each page of the index has **Try Again** below its error line (item 129). The
  reasons: Rainbrook for Android has the control, nothing on the page tells the listener about the pull down, and
  the pull down is difficult with VoiceOver. The choice is open for the operator.
- Closes: musicindex ADR 0128 "What This Record Leaves Open" item 2, for the iPhone app.
- Class: situational. Supersede this record when the app gets a different tab set, a different save method for
  settings, a different Live tab design or a different primary screen.
- Related:
  - [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md): the colors, the segmented control and
    the grain of the screens of this record.
  - [ADR 0042](0042-search-reads-the-shared-query-text.md): the Search tab.
  - [ADR 0043](0043-the-on-screen-keyboard-closes-as-in-system-apps.md): the keyboard of each field.
  - [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md): the Library tab, the selection, the
    downloads, the Playlists tab and the **More** sheet.
  - [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md): the station data and the source sequence.
  - [ADR 0057](0057-the-musicindex-browser.md): the rows of the followed sections and the data source.
  - Rainbrook for Android ADR 0005: `~/build/rainbrook-android/docs/adr/0005-the-saved-filter-setting.md`.
  - musicindex ADR 0128: the saved catalog filter.
- Source of items 75 to 95: musicindex-lib `docs/tasks/api-task-027.md` at commit `1f83f81`, and the section
  "Handoff: rainbrook" of `research_notes/client-apps/live-tab-stations-plan.md` in `../musicindex-research` at
  commit `bbc1ec3`.

## Terms

- A **segment** is one part of a segmented control. It is an established term.
- A **station from a feed** and a **typed station** have the meanings of musicindex ADR 0140 §Terms. They are
  project terms.
- The **crate station list** is `StationList` of the module `station` of `musicindex-api`. It is a project term.

## Context

On 2026-12-05 Settings is one sheet with four sections: **Stations**, an unnamed playback section, **Wallet** and
the version line. A survey of HitIt, Studio and musicindex.org on the same day found these problems:

- The **Wallet** section has a maximum of 14 rows. It mixes the wallet connection, the boost identity, Auto-boost,
  the boost history and **Disconnect** (`WalletSettingsView.swift`).
- The sheet saves in two ways. The wallet connection is saved at once, and the other rows wait for **Save**.
- **Boost amount** and the daily limit each show in two places.
- The Library plays a station, but only Settings adds or edits a station.
- A browser page has no header. **Follow** and **Auto-boost** are plain rows, and **Play** comes after the **Live**
  section. musicindex.org starts each page with a header (musicindex ADR 0021 R-ART-5).
- The player screen opens Settings as a second sheet on top of the player sheet.
- The boost sheet shows the split as a plain list. **Boost history** is a record of payments, not a setting.

musicindex ADR 0128 gives one saved filter text that the app sends with each catalog request. The crate makes the
check of the text, and the app stores the text. Before this record, the iPhone app stored the text in
`UserDefaults` (`SavedCatalogFilter`) and had no field to change it. A launch argument set the text.

Before 2026-12-11, the Live tab showed one list: the followed sections, with **Stations** between them. The app kept
the stations in `Rainbrook/Core/StationStore.swift`, and Swift checked each typed station. musicindex ADR 0140 gives
the Live tab the segments **My Stations**, **Music** and **Podcasts**, and gives a station that reads its stream from
a feed. musicindex-lib `1f83f81` gives `LiveTabList` with `LiveSegment` and `LiveSegmentView`, and the crate station
list.

On 2026-12-21, musicindex ADR 0157 gives each phone app one node address. ADR 0056 adds the row **Node** to the
Settings root.

## Decision

### The tabs

1. The app has four tabs, in this sequence: **Live**, **Library**, **Settings** and **Search**. **Live** is the
   start tab. ADR 0044 gives **Library**. ADR 0042 gives **Search**.
2. The mini player is above the tabs while a source is loaded. It shows the artwork, the title and the artist of
   §The player screen item 39, a **Boost** button and the main control. A tap on the text opens the player screen.
   **Boost** opens the boost sheet. With no wallet, **Boost** is gray but active, and a tap opens the wallet page
   of Settings in a sheet. With a wallet and no payable target, **Boost** is not active (operator choice,
   2026-12-20, ADR 0047 §The signals item 6).
   The mini player does not move up with the keyboard. The keyboard covers its position, as in the system music
   apps. While the keyboard shows, the list of the tab ends directly above the keyboard. The modifier
   `miniPlayerInset` in `Rainbrook/RootView.swift` applies this rule.
3. No tab root has a **Settings** button. A page that the listener opened from a tab has a back button at the top
   left.
4. Each tab has its own navigation stack (ADR 0057 §The tabs item 4).

### The Live tab

5. The Live tab has the segments of items 75 to 77. The segment **My Stations** shows **Stations**, then **Live
   now**, **Starting soon** and **Recently live** of the followed feeds (item 84). ADR 0057 §The Live tab gives the
   rows of each section except **Stations**. A section with no row does not show, except **Stations**. The Live tab
   has no section **New from your artists** (musicindex ADR 0155 R-NEW-9).
6. **Stations** has the rows of item 85 and of ADR 0054 §The station list. A tap on a row with `canPlay` selects the
   station and plays it (item 86). The more button of a row has the actions of item 88. A swipe to the left on a row
   deletes the station.
7. The plus button of the section header opens an empty editor, and its spoken name is **Add Station** (item 87). The
   footer shows the relay status text of `RelayStatusText`, if there is one.
8. With no station, the section shows "Add a station to play." and the plus button (musicindex ADR 0026 R-EMPTY-1).
9. The station editor has **Cancel**, the title and **Save**. Its fields are **Name**, **Stream**, **Alternate
   stream** and **Live value address**, in that sequence. **Save** is not active while the stream field is empty
   (ADR 0054). A station is an item that the listener makes, not a setting, so the editor keeps **Save**.
10. The editor of a station that exists has **Delete Station** at the end. A delete from the editor, from the swipe
    or from the player shows the undo pill of item 59. The row leaves the list immediately. A delete of the selected station stops the
    playback (ADR 0054). **Undo** gives back the station and its selection (item 89). It does not start the
    playback.
11. When the editor saves, and when the selected station changes, the app reads the relay event address of the
    selected station again. If the address changed, `TrackInfoModel` starts the relay client again.

### The Settings root

12. The Settings tab has a list with ten rows in five groups, in this sequence:
    - **Library**, **Playback**, **Saved filter** and **Show explicit content**
    - **Notifications**
    - **Wallet** and **Boosts**
    - **Node** and **Diagnostics**
    - **About**

    Each row starts with an **icon tile**, a white plain glyph on a rounded square with a color. It is a project term.
    `SettingsRoot.swift` gives the glyph and the color. Each color has 3:1 or more with the white glyph in the two
    themes. VoiceOver does not read the tile, because it is decoration.

    The row **Show explicit content** is a toggle with no page (item 101). Each other row opens its screen in the
    navigation stack and shows a short value at its end:
    - **Library**: the types with **Auto-download** on (musicindex ADR 0177 R-DLSET-1 item 5).
    - **Playback**: the stream quality.
    - **Wallet**: "Connected" or "Not connected".
    - **Boosts**: "Auto-boost on" or "Auto-boost off".
    - In French, the value of **Boosts** is only "Activé" or "Désactivé" (open for the operator).
    - **Saved filter**: the saved text, or "Off" (item 66).
    - **Node**: the host of the node address. ADR 0056 gives the page **Node** (musicindex ADR 0157 R-NODE-7).
    - **Notifications**: no value (item 127).
    - **Diagnostics**: no value.
    - **About**: no value. musicindex ADR 0145 R-ABOUT-1 to R-ABOUT-3 give its screen and the Licenses screen.
13. The footer below the last group is "Each change applies at once." Below it is the version line of musicindex ADR 0083
    R-VERSION-4, with **Copy**. The listener can select the text of the line.
14. The Settings tab has no **Done**, **Cancel** or **Save**, with one exception: the page **Node** has **Save**
    and **Reset to musicindex.org** (ADR 0056 items 2 and 3). musicindex ADR 0157 R-NODE-6 does not let an address
    apply before the app checks it, and the check reads the network. The **Auto-boost settings** row of the boost sheet
    opens the Auto-boost screen in a sheet. That sheet has **Done**, and **Done** goes back to the boost sheet.
15. Each setting is on one screen only. A screen can show a link to the screen of a setting. It does not show a
    second control for that setting.

### The save method

16. A change of a switch or a picker is stored at once.
17. A text field or a number field stores its value at each change while the text is valid. While the text is not
    valid, the field shows the error below it, and the stored value stays the last valid value. When the screen
    opens again, the field shows the stored value. The saved filter field is not such a field. Items 70 and 71 give
    its save moment.
18. Core gives, for each text field and each number field, the result of an edit: the value to store, or the error
    text and no value. The view stores only the value of that result.
19. An action is not a setting (the same rule as musicindex ADR 0059 R-SET-5). **Paste**, **Scan QR Code**,
    **Test Connection**, **Disconnect** and **Clear** run when the listener taps them.
20. **Disconnect** keeps its confirmation, because it deletes the stored wallet secret.
21. The rules of each setting still give the moment that a change applies, for example "at the next Play" for
    **Stream quality** (ADR 0020).

### The Library and Playback screens

22. The **Library** screen has the groups **Music** and **Podcasts**. Each group has **Auto-download** and **Wi-Fi
    only** (musicindex ADR 0177 R-DLSET-1). The **Playback** screen has these
    rows, in this sequence: **Chime while connecting**, **At end of queue** and **Play button** (ADR 0034),
    **Seek bar** (ADR 0035), **Stream quality** and **HLS buffer** (ADR 0020).
23. Each row has one short line below its name, but **Wi-Fi only** has none. The line tells what the row does and, if it is not at once, when a
    change applies. The screen has no footer.

### The Wallet screen

24. The screen has the wallet items of ADR 0007 §Settings, with no daily limit:
    - With no wallet: **Paste** and **Scan QR Code**, the footer that tells how to connect, and the error text of
      the last attempt.
    - With a wallet: the relay host, the wallet key prefix, the `lud16` address if the URI has one, **Test
      Connection** and the result of the test. **Disconnect** is in a group of its own.
25. The footer with a wallet is "The boost settings are on the Boosts screen." The screen has no boost item.

### The Boosts screen

26. With no wallet, the screen starts with "Boosts need a wallet." and **Connect a Wallet**, which opens the
    **Wallet** screen (musicindex ADR 0026 R-EMPTY-1). The other rows are not active.
27. The screen has these rows, in this sequence:
    1. The field **Your name** in its own section, with a label that stays visible. The section has no heading. Its
       footer is item P7 of musicindex ADR 0145 (R-ABOUT-5 items 6 to 8).
    2. **Auto-boost**: a row that opens the Auto-boost screen. It shows "On" or "Off".
    3. The group **Each boost**: **Boost amount** and **Boost message**, with the ranges, the limits and the
       defaults of ADR 0047 §Settings. An invalid **Boost amount** shows "Enter 1 to 100,000 sats.
       The amount stays N sats." The footer of the group is item P4 of musicindex ADR 0145 (R-ABOUT-5 item 2).
    4. The group **Last boost**: the result of the last boost, if there is one.
28. The screen has the row **Boost history** last. It opens the same history as the boost sheet (items 57 and 58),
    as a screen in the navigation stack. Operator choice, 2026-12-06: **Boost** is not active without a payable
    target (item 2). Thus the boost sheet cannot always show the history, for example to retry a failed boost.

### The Auto-boost screen

29. The screen keeps the groups of ADR 0047 §Where auto-boost applies, with these changes:
    - The first group has **Auto-boost**, **Minimum play time** and **Once per song each day**. It has no **Boost
      amount** row. Its footer gives the amount: "Auto-boost pays your boost amount of 100 sats, unless an override
      applies."
    - The group **Limit** has **Daily limit** and **Sats sent today**. It is the only place of the daily limit
      (ADR 0039). Its footer is "The daily limit stops auto-boost, not a manual boost."
    - The group **Overrides** lists each override, with its value.
    - An override has no artist target. The targets are a release, an episode, a show and a station. The most
      specific override is the release or the episode, then the show, then the station, then the boost amount.
      ADR 0036 §Overrides items 2, 3, 5, 10 and 11 change to this list.
    - The episode and the show targets wait for the code of the episode song route (ADR 0047, Status). The code
      and the `BoostOverrideTarget` of musicindex-lib have only the release and the station targets.
    - At the first start of this version, the app deletes each stored artist override from `UserDefaults`. It
      shows no message.

### The Diagnostics screen

30. The screen has **Playback log** (ADR 0022).

### The page header

31. An artist page, a release page, a playlist page, a curator page and a personal playlist page start with a
    header, as on musicindex.org:
    - The glow and the grain of ADR 0041 item 10, from the artwork color.
    - The artwork of 160 points, round for an artist and a curator. With no artwork, the placeholder.
    - The title.
    - A subtitle link: the artist of a release, or the curator of a playlist. A tap opens that page.
    - The type word of musicindex ADR 0067, for example **Album** or **Artist**.
32. Below the header is one row of actions, in this sequence. Each action shows only on the pages that this list
    names:
    1. **Play**, the main action, with the prominent style. On a release page, a playlist page and a personal playlist
       page, when the page has a track that can play (ADR 0057 §The sources of a context item 3). ADR 0034 §The Play
       button of a page gives its actions, its menu and its text. **Shuffle** is at its left (ADR 0034 §Shuffle on a
       page).
    2. The state icon of ADR 0044 item 16, on a release page.
    3. **Follow**, or **Following** when the listener follows the page, on an artist page, a playlist page and a
       curator page (ADR 0057 §Follows).
    4. **Auto-boost**, on a release page. It shows the override, for example "Auto-boost: 200 sats" or "Auto-boost:
       Off". A tap opens the override sheet (ADR 0047 §Overrides).
    5. **Support links**, on a public playlist page and a curator page, when the feed has one funding link or more. A
       page with the Information button has these links in its sheet (item 119).
    6. **More**, on a release page, a playlist page and a personal playlist page. It opens the **More** sheet of
       ADR 0044.
33. Each action has a touch target of 44 points (musicindex ADR 0068 R-TARGET-1). Each action has an icon and a
    word. The row scrolls to the side when it is wider than the screen.
34. After the actions, the page shows the error line or the progress. Then it shows the **Live** section of an
    artist. Then it shows the tracks, or the linked pages: **Albums and EPs**, then **Singles**, on an artist page and
    on a Backstage page (musicindex ADR 0169 R-SINGLES-5), and **Playlists** on a curator page. The page of a followed
    artist reads the items of **My Stations** for its **Live** section, also when the Live tab did not show that segment.
35. The **Tracks** section of a page:
    - The heading row has **Tracks**. ⋯ has **Select** (ADR 0044 item 17). From 2 tracks, ⋯ has
      **Reverse order** (musicindex ADR 0180 R-CLIENT-6 item 3).
    - A row shows the artwork, the number, the title, the lines of musicindex ADR 0180 R-ROWTEXT-4, the Library state of
      ADR 0044 and **More**. An episode row of a show page has no number (musicindex ADR 0178 R-EPISODEROW-2 item 8).
    - The section shows the first 25 rows, then "Show all N" (musicindex ADR 0110 R-ROWS-1).
    - A gray track cannot play. With a gray track, the footer is "A gray track cannot play."
36. The page reads its funding links with `include=source_links` in its read of `GET /v1/feeds/{guid}`. It keeps the
    rows with the `link_type` `funding`, at most three, in the sequence of `position` (stophammer ADR 0082). An
    artist with a `name` row has no feed, so its page has no **Support links**.
37. **Support links** on a public playlist page or a curator page opens the sheet of ADR 0031 items 14 to 16. The page and the player use the same
    sheet. The sheet names the page: "Links of TITLE".
38. ADR 0031 item 20 still applies to the player button. The player reads its links only from the display state.
129. When a read of the index fails, the page shows the reason and **Try Again** below it, as a browse list of Search
    does. **Try Again** and the pull down have the same action: a failed feed page sends its failed request again and
    keeps its loaded rows. The page does not read again without an action of the listener.

### The information sheet

118. A page has the button `info.circle` at the left of ⋯, with the accessibility label "Information", when the crate
     gives a sheet for it. The page makes no second read for the sheet (musicindex ADR 0167 R-INFOSHEET-1). A page with
     no sheet has no empty space for the button.
119. The button opens a sheet with the title "Information" and the title of the release, the artist or the track. The
     crate gives the sections **Links**, **Payments** and **Credits**, their rows and their words (R-INFOSHEET-3 to
     R-INFOSHEET-7). The app draws them.
120. **Payments** uses the bar, the names line, the groups and the open row of the boost sheet, with no sats. The sheet
     has no control that pays. A long address breaks at a character with no hyphen, here and in the boost sheet.
121. A tap on a link opens it outside the app. A tap on a credit or on a song of a value time split closes the sheet and
     opens the page or the search that the crate gives.
122. The ⋯ menu and the context menu of a track row have **Information**. The app reads the track when the listener opens
     the entry (R-INFOSHEET-2). A close of the sheet stops the read. No slide action opens the sheet.
     A track row of Search also has the ⋯ menu and the slide actions (musicindex ADR 0152, Terms). It has **Play Next**,
     **Add to Queue** and **Add to Playlist** only when the track is in the Library, because a search row has no audio.
123. These places have no button and no entry: a private feed, a personal playlist, a public playlist page, a curator
     page, an artist with only a name, and the menu of the player state icon.

### The player screen

This section restates the live rules of ADR 0014, with the changes of ADR 0028, ADR 0031 and ADR 0035.

39. The player screen shows only these items:
    - The artwork: the track image, else the station image, else the placeholder (ADR 0028 item 5).
      The video of items 97 to 100 shows in its position.
    - The title: the track title, else the title of the station identity (ADR 0028 item 3), else the station name.
      It is "Rainbrook" only when no name is known, as in item 40. The station name tells the listener what plays
      (operator choice, 2026-12-23). A live item with no track, or with a value that ended, shows its title, its feed
      title and its cover. A track of a live item with no title gets the title of the live item (orchestrator choice,
      2026-12-23).
    - The artist, if there is one.
    - The album and the date line of ADR 0031 §The date line.
    - The live line of ADR 0035 §The HLS window and the auto-boost heart of ADR 0047 §The signals.
    - One status text. It uses the lines that it needs, and then the cover becomes smaller (musicindex ADR 0165
      R-VIDEO-4 item 4). It shows while the app waits for the network, is interrupted or fails, and when no station
      is selected. It does not show while the stream plays, because the main control shows that state. It does not
      show while the app is stopped with a selected station, because **Play** shows that state.
    - The controls of ADR 0035 §The sources and §The player screen. The main control is a filled circle with the
      symbol cut out, for example `play.circle.fill`. It has 80 points here. In the mini player, it has a font size of
      36 points in a frame of 52 points. On the full screen video, it keeps the plain symbol (item 110,
      musicindex ADR 0154 open point 3).
    - The button row: the AirPlay route button, the info button, the Library state icon of the song that plays
      with its menu (item 51) and **Boost**. **Boost** opens the boost sheet.
    - In the navigation bar: the button that closes the player, the name of the source, and **Queue** of ADR 0034
      while a queue track plays.
40. The name of the source in the navigation bar is the station name, the show name with the episode name below
    it, or the name of the release or the playlist. It is "Rainbrook" only when no name is known.
41. While the app connects with a network path, no status line shows. The opacity of the **Stop** button pulses. The
    pulse moves no item on the screen. VoiceOver reads "Connecting" as the value of the button.
42. The player screen has no **Settings** button and contains no settings.
43. AVPlayer controls the buffer. The app sets `automaticallyWaitsToMinimizeStalling` and does not hold playback
    for a buffer of its own. After a stall, the playback state is `connecting`, and the app calls `play()` again.
    ADR 0021 owns the stall budget and the connection time limit.
44. When **Chime while connecting** is on, `chime.wav` plays in a loop while the playback state is `connecting`.
    The default is on.
45. `TrackInfoModel` in the app target connects the track data to the player screen and Now Playing:
    - It runs the relay client while the playback state is `connecting` or `playing`.
    - It applies each streamed display state after the audio that AVPlayer holds ahead of the play position, and a
      snapshot at once.
    - It selects the relay track or the ICY title, and loads the artwork.
    - It gives the title, the artist and the artwork to `RadioPlayer` for Now Playing.
46. Without a track, Now Playing shows the title of item 39. The artist is "Live radio" for a station. For a live
    item, it is the feed title, else "Live radio".
47. `RadioPlayer` makes the `MPMediaItemArtwork` in a `nonisolated static` function. MediaPlayer calls the artwork
    handler on a thread that is not the main thread. A handler from a `@MainActor` context stops the app with a
    Swift 6 runtime check.
48. `RainbrookCore` holds the display and chime logic: `PlayerScreenModel` (the status text and the main control),
    `ChimeSetting`, `LoadedAudio`, `TrackLines` and `RelayStatusText`. The SwiftUI views and `RadioPlayer` read these
    values and contain no other display or chime rules.

### The video

97. When the player item gives a picture size (`presentationSize`), the video shows in the square of the artwork. The
    app does not use the media type for this. The full picture shows in the center, with its own round corners. A still,
    blurred copy of the cover fills the square behind it. An animated cover gives its first image. With no cover, the
    neutral fill of an empty cover shows (musicindex ADR 0165 R-VIDEO-1 item 2). The square uses the full content width
    with a margin of 16 points on each side. Only the height can make it smaller (R-VIDEO-4 items 3 and 4).
98. The artwork shows until the first picture is ready, and for a source with no picture. The mini player and Now
    Playing always show the artwork. A tap on the artwork has no action.
99. A tap on the video opens the full screen, with the spoken name **Full Screen** (R-VIDEO-2). The full screen has
    the picture and the controls of item 110. It turns with the phone, and the playback continues. It closes when the
    playback stops or when the next source has no picture. During a drop it stays open.
    A turn to landscape while a picture shows on the player screen also opens it, and a turn to portrait closes it
    (R-VIDEO-2 item 8). A turn below a sheet does not open it. A player screen that opens in landscape shows no full
    screen before the next turn. These two points are choices of this session, open for the operator.
100. In the background, the picture layer has no player, and `audiovisualBackgroundPlaybackPolicy` is
     `continuesIfPossible`. Thus the sound continues. The layer gets the player again when the app opens (R-VIDEO-3).
110. The controls of the full screen are **Close**, the main control and the seek row of the player screen. They show
     when the full screen opens, and a tap on the picture hides or shows them. They hide 3 seconds after the last use,
     but only while the item plays. They stay during a drag of the seek bar, and while VoiceOver or Switch Control is
     on. After **Close** in landscape, the full screen opens again only after a turn to portrait and a new turn to
     landscape, or after a tap (R-VIDEO-2 item 8). Apple gives no public value for the time, so the 3 seconds are a
     choice of this app, open for the operator.

### The source line

111. Below the artist, the player screen shows the source line when the crate gives two or more sources, or the group
     **Quality** (item 124). The line has the label of the entry that plays and the symbol `chevron.up.chevron.down`.
     A tap opens the menu with **Formats** and **Versions** (musicindex ADR 0165 R-SELECT-1 and R-SELECT-5). The menu
     keeps this order when it opens upward.
     A typed station with two streams has the entries "Stream" and "Alternate stream" (R-SELECT-6 item 1).
112. The list comes from the queue item. For a track of the index, the track read of the boost value gives it again with
     all alternates. The app sends no second request, and the playback does not wait. The line can thus show a moment
     after the sound starts.
113. A selection in **Formats** or **Versions** starts a new trial with the selected entry first and then the other
     formats. The play ID stays. The selection also stays after a pause. It ends with a different item, a Stop or an
     interruption, for example a phone call. Then the usual sequence starts.
     Only a typed station keeps its selection for the next play (ADR 0054 items 19 and 20).
114. A version starts at zero, and the app does not store its position. After a version, a format starts at the position
     of the main recording (musicindex ADR 0165 R-SELECT-3 item 2). The crate gives the two positions.
115. While a downloaded file plays, the line shows **Downloaded** and no entry has a check mark. A selection plays from
     the network, and the file stays.
116. When the track read does not contain the address that plays, the line does not show.
124. For a station and a live item, the menu has the group **Quality** below the other groups. It shows the variants of
     the HLS source that plays, after **Usual quality**. A track and an episode have no such group. The crate gives the
     title, the labels and the check mark (R-SELECT-7). A selection starts the same source again at the live position.
     While the app reads the playlist of a different source, the menu has no group **Quality**.

Items 112, 113, 115 and 116 are choices of this session, open for the operator (musicindex ADR 0165 open point 7 for item 115).

### The info menu

49. The info button opens a menu with these groups, in this sequence:
    - **Song: TITLE**, when the song that plays has a song identity (item 51): **Open Release**. It opens the
      release page (`BrowserRoute.release`) of the feed GUID of the song.
    - **Now playing: TITLE**: **Listing on musicindex.org** (`https://musicindex.org/#feed=GUID`, musicindex
      ADR 0085 R-LINK-1 item 2), **Website: HOST**, **Nostr** (`https://njump.me/NPUB`, musicindex ADR 0067
      item 115), **RSS feed** and **Copy RSS URL**. An item shows only the links that its feed has.
    - **Support links**, when ADR 0031 items 17 and 18 make the links active: one entry for each link, in the
      sequence of `funding`. An entry shows the label of the link, else its host name. A tap opens the URL in the
      default browser.
    - **Station: NAME**, while a station plays: **Copy Stream URL** and **Edit Station**.
50. The menu has no API JSON and no GUID. A link opens in the browser. A copy shows its result at the menu
    (musicindex ADR 0026 R-NOTICE-1 item 1). The info button is not active when no group has an entry.
51. The Library state icon of the button row shows the song that plays. The song identity is the feed GUID and
    the item GUID of the live song (the payload that pairs with the relay track, or the Socket.IO payload), or of
    the queue track. The icon has the image and the states of a track row (`LibraryItemState`, musicindex
    ADR 0179). In each state, a tap opens a menu, and the tap alone changes nothing (musicindex ADR 0179
    R-LIBRARY-6). The crate gives the items of the menu. For a song that the phone does not keep, **Add to
    Playlist…** reads the song from the node first. A failure shows below the text of the player. With no song
    identity, for example with an ICY text only, the icon is not active.

### The boost sheet

52. The boost sheet has **Cancel** and the title **Boost**. Below them are the title and the artist of the target.
    Then the sheet has four sections, in this sequence: the send group, **Auto-boost**, **Payments** and **Boost
    history**.
53. The send group has **Amount** (from **Boost amount**), **Message** (empty) and **Your name** (from the stored
    name), with the line P5 of musicindex ADR 0145 below them (R-ABOUT-5 items 3, 9 and 10). Then it has the routing
    fee estimate of ADR 0047 §The routing fee, and the main button "Send N sats". The estimate text is "Routing fees
    are extra: about N sats for N payments."
54. After **Send**, the sheet stays open. The send group shows the result of ADR 0047 §Manual boost. **Boost
    history** opens, and the new entry is at the top, open. This replaces **Payment details**.
55. **Payments** shows the split of the target for the amount of the sheet. It uses the look of the value routes of
    musicindex.org (musicindex ADR 0082 R-ROUTES-1 to R-ROUTES-5), with these values:
    - A bar with one segment for each recipient, in the width of each part. A fee segment has stripes.
    - A line with the three largest names, then ", N more".
    - The groups **Recipients** and **Fees**, each with the largest part first.
    - A row shows the name, the tag **fee** for a fee, the short form of the address (musicindex ADR 0076
      R-ADDRESS-1), a bar of the part, the percentage with one decimal (R-ROUTES-4 item 4) and the sats.
    - The percentage comes from the shares method. The sats are what the app pays after ADR 0047 §The split, with 0
      to 3 decimals.
    - A tap on a row opens it in place: the full address with **Copy**, and "Type: TYPE · Shares: N of TOTAL". A fee
      row shows "N % of the total".
    - The footer names the feed of the split and the amount.
56. **Auto-boost** has these rows:
    - The auto-boost line of ADR 0047 §The signals.
    - "For this release", "For this station" or "For this show", with the override or "Default". A tap opens the
      override sheet of that target.
    - **Auto-boost settings**, with "On, N sats" or "Off". A tap opens Settings at the Auto-boost screen (item 14).
    - The footer "The amount, the daily limit and the minimum play time are in Auto-boost settings."
57. **Boost history** lists the entries of ADR 0047 §The history, newest first. On the boost sheet, **Boost
    history** is one closed row, and a tap opens the list. Each entry has one result, and a row shows the title, the
    artist, the time, **Auto** or **Manual**, the amount and one result line:
    - Confirmed: "✓ All N payments confirmed" or "✓ Payment confirmed".
    - Partly failed, with one or more failed parts and one or more other parts: "✕ N of M payments failed".
    - Failed, with only failed parts: "✕ N of M payments failed".
    - Not known yet, with no failed part and one or more parts with no known result: "? N of M payments not known
      yet".
58. A tap on an entry opens it in place: each part with its name, its sats and its result, **Confirmed**,
    **Failed** or **Not known yet**, and the message. Each result has a mark and a word (musicindex ADR 0068
    R-STATUS-1). The footer is "The app keeps the last 200 boosts. A tap on a boost shows each payment." Each result
    mark of items 57 and 58 has its own color, as an added sign. musicindex-assets has no token for three of them:
    - Confirmed: the system green.
    - Partly failed: the system orange.
    - Failed: the `danger` token of musicindex-assets.
    - Not known yet: the system gray.

### The pill of an action

musicindex ADR 0174 R-NOTICE-2, R-NOTICE-4 and R-NOTICE-6 give the pills, their position, their time and their texts.
These items give the parts of Rainbrook.

59. These removals show the undo pill:
    - **Remove from Library**, **Remove Download**, **Remove from Playlist** and **Delete Playlist**.
    - A deleted station (item 10).
    - **Clear** of **Queue**, and the swipe delete of an item of **Queue** (ADR 0034 §Start, add and remove
      item 4).
    - The items of **Queue** that the Play button, "Play N Singles" or **Shuffle** of a page removes (ADR 0034 §The Play
      button of a page items 5 and 10, and §Shuffle on a page item 3).

    An addition of more than one item shows the addition pill. **Play Next** and **Add to Queue** for one track show
    the short pill.
60. Each other addition of one item, a move and a bell show no message. The state icon or the row shows the result. A failure
    shows its text at the row of the action, or in the line below the header buttons, until the next tap.
61. musicindex-lib keeps the pending undo of a removal and of an addition, and gives the text of each pill (`PillModel`, musicindex ADR 0117
    R-CORE-1 item 4). One undo center of the app keeps the data that **Undo** puts back, the timer and the change to
    the background.
62. The root screen, the player and the **Queue** sheet each show the pill. On the player and in the sheet, the pill
    floats above the lower edge of the screen.
63. The shake undo of iPhone does the undo of the addition pill while that pill shows. Else it does the pending undo of
    a removal, also after the pill left (R-NOTICE-2 item 8, R-NOTICE-6 item 10). Its menu names the
    text of the pill.
64. When the scene phase becomes the background, the undo ends. The app then deletes the files of a removed download
    (ADR 0044 item 33).
65. VoiceOver announces a pill one time for each pill number. With VoiceOver, the undo pill and the addition pill stay until the next
    action: a tab change, or an action of a **More** sheet or of the selection bar. **Undo** is a button with the
    name "Undo".

### The saved filter

66. The **Saved filter** row of the Settings root (item 12) shows the saved text at its end on one line. When the
    text is long, the row cuts it at the end and shows an ellipsis. When no text is saved, the row shows "Off". The
    row opens the page **Saved filter** in the navigation stack of Settings.
67. The page has the title **Saved filter** and a back button. It has one text field on one line, with no automatic
    correction and no automatic capital letter. The empty field shows the example `-host:wavlake.com`.
68. The text below the field is: "Search and Live hide each result that this filter removes. Library shows each saved
    item. Use a minus sign before each term. Example: -host:wavlake.com hides the releases from wavlake.com. Clear the
    field to show all results." The filter does not apply to the saved items (musicindex ADR 0128 R-QUERY-25 item 7).
69. The page has no **Save** button and no **Done** button.
70. The app checks and stores the text when the keyboard closes, for example with **Done** (ADR 0043), and when
    the page closes. Before the check, the app removes the spaces at the start and at the end. The check is
    `savedFilterCheck` of musicindex-lib (musicindex ADR 0128 R-QUERY-24 items 3 to 5).
71. When the check gives an error, the app keeps the saved text that it had before (musicindex ADR 0128 R-QUERY-24 item 4).
    The page shows each error below the field in the `danger` color. When the listener closes the page with an
    error, the row shows the saved text from before the error.
72. When the check gives a warning, the app stores the text. The page shows each warning below the field in the
    `warning` color (musicindex ADR 0128 R-QUERY-24 item 5).
73. A change of the text in the field removes the errors and the warnings that the page shows.
74. The app keeps the saved text in `UserDefaults.standard` with the key `rainbrook.catalogFilter.text`. A launch
    argument `-rainbrook.catalogFilter.text TEXT` sets it for a simulator check. The key does not change without a
    new record.
96. Below the text of item 68, the page has the toggle **Apply to public playlists**. It shows only when a filter is
    saved, and it starts with on (musicindex ADR 0128 R-QUERY-25 item 8). The app keeps the value in the key
    `rainbrook.catalogFilter.publicPlaylists`, and gives it to the crate before each read of the public playlists. The
    value stays when the listener clears the filter.

### The explicit items

101. The toggle **Show explicit content** of the Settings root starts with off (musicindex ADR 0164 R-EXPLICIT-2).
     The app keeps the value in the key `rainbrook.showExplicit`.
117. Below this toggle, the footer of its group shows the statement of the crate for live shows, with each value of the
     toggle (R-EXPLICIT-7).
102. `SavedCatalogFilter` holds one `ListFilter` with the saved text and the value of the toggle. The crate hides the
     items (R-EXPLICIT-4). A change of the toggle starts each open list and page again.
103. When the crate hides a track or a release of a page, the page shows the text of the crate, "Explicit content is
     hidden.", below its rows (R-EXPLICIT-3 item 4).
104. A page that the crate withholds shows only its title and the text of item 103. It shows no cover and no rows. When
     the item is in the Library, the full page shows (R-EXPLICIT-3 item 5).
105. The add of one track that shows, and a read for a saved or followed item, ask the crate for all items. The add of a
     full release uses the value of the toggle.
106. The mark is the letter "E" in a box with rounded corners, after the title of a row, a tile and a page header
     (R-EXPLICIT-5). A long title gets shorter, and the mark stays in view. VoiceOver reads "Explicit". The crate gives
     the state, and a row with an unknown state has no mark.
107. **Report This Content** is the last item of a ⋯ menu (R-EXPLICIT-6). In a dialog, it is before **Cancel**. Its
     symbol is `exclamationmark.bubble`. The crate gives the label and the message.
108. The report opens a message in the email app of the phone. When no app opens it, a sheet shows the address and the
     message with the button **Copy**.
109. These menus have no report: the menu of the player state icon, a private feed, a station with a typed address, a
     personal playlist, a curator page and a menu for more than one item. The address of a private feed is never in a
     message.

### The Live tab segments

75. The Live tab has the segmented control of ADR 0041 with the segments of `LiveTabView.segments`, in that sequence:
    **My Stations**, **Music** and **Podcasts** (musicindex ADR 0140 R-LIVETAB-1 item 1). The control shows
    **Podcasts** only when the crate gives it (R-LIVETAB-1 item 3).
76. The app stores the segment that the person selected last, in the key `rainbrook.live.segment`. When the Live tab
    opens, the app sends `Segment` with the stored segment before `Open`. With no stored segment, the app sends no
    `Segment`, and the crate shows **Music** (R-LIVETAB-1 item 2). The app shows `LiveTabView.segment`, because the
    crate moves a selected **Podcasts** to **Music** (R-LIVETAB-1 item 3).
77. The app gives the time to the crate in each event, and the crate starts each read (R-LIVETAB-2 item 2).

### Music and Podcasts

78. **Music** shows `LiveTabView.music`, and **Podcasts** shows `LiveTabView.podcasts`. Each shows **Live now**, then
    **Starting soon**, in the order of the crate (R-LIVETAB-2 items 1 and 3). A section with no row does not show.
79. After a read ended with no row in the two sections, the segment shows "Nothing is live or starting soon."
    (R-LIVETAB-2 item 4). The text does not show before the first read ends or after a failed read. This text is a
    Rainbrook choice, open for the operator. It has no glossary row.
80. The segment shows the filter line of `LiveSegmentView.filter`, and the failure text of its `state`, as the
    followed sections do (R-LIVETAB-2 items 5 and 6).
81. A row has **Play** when `canPlay` is true (R-LIVETAB-3 item 1). A row shows the live dot and **Live now** only when
    `showsLiveDot` is true (R-LIVETAB-3 item 4).
82. **Music** and **Podcasts** use the same row layout (R-LIVETAB-5). The third line has icons for **Play**, the bell
    of item 125, and **Add** or **Added**. **Add** is a plus when `added == false`. **Added** is a check mark in
    the accent color when `added == true`. A tap on the check mark has no effect (R-LIVETAB-3 items 2 and 3).

    **Add** sends `AddFeed` to the crate station list. It includes the feed GUID, the group, the live item GUID, the
    feed title and the image of the row. With no feed title, it sends the title of the live item.

    The release name opens the release page. The show name opens the show page.
83. After each change of the station list, the app sends `Stations` with `StationListView.feedGuids` to `LiveTabList`
    (api task 027, §The Live tab item 8).

### My Stations

84. **My Stations** shows the station list first. Under it, it shows **Live now**, **Starting soon** and **Recently
    live** of the followed feeds (R-STATION-1 items 1 and 3, musicindex ADR 0155 R-NEW-9). ADR 0057 §The Live tab
    gives the rows of these sections. A section with no row does not show, except the station list.
    A row that is live now and has a stream shows the round **Play** button of musicindex ADR 0140 R-LIVETAB-5 item 10.
    A live row of an artist page shows the same button.
85. The station list shows the rows of `StationListView` in its order, with the two kinds in one list (R-STATION-1
    item 1). A row has the look of R-STATION-5. The cover is 56 points wide, and a typed station has the symbol
    `dot.radiowaves.left.and.right` as its placeholder. The player gives the state **Playing**. The crate
    gives the other states in `rowState`, and a row with no value has no second line. In the second line, **Live now**
    has the live dot. This is a Rainbrook choice, open for the operator.
86. A tap on a row with `canPlay` selects the station and sends `Play`. The app plays the sources of the play result
    (§Playback of a station). A row with the state `OffAir` has no **Play**, and its tap does nothing (R-STATION-2
    item 5).
87. The plus button of the section header opens an empty editor for a typed station (R-STATION-1 item 4, item 7). The
    editor keeps its fields and its **Save** (item 9). The crate checks the fields, and `stationErrorText` gives
    the error text.
88. The more button of a typed station opens its editor. The more button of a station from a feed opens the menu of
    R-STATION-5 item 7. A station of the group `music` has no **Go to Show** in it. The label for that group is an open
    point of musicindex ADR 0140.
89. A delete of a station of each kind shows the undo pill of item 10 (R-STATION-1 item 5). **Undo** sends
    `Restore` with the `StationDeletion` of the crate.
90. When **My Stations** opens, the app sends `Open` to the crate station list, so each station from a feed reads its
    feed (R-STATION-2 item 2). The crate reads them again each 60 s until the app sends `Close`. The app sends `Close`
    when the list does not show, also when the app is not active. When a play waits at that time, the app sends `Close`
    at the end of the wait (`StationPlayRequest`). The crate refuses a 21st station of any kind
    (R-STATION-1 item 2). The app shows the error text of the crate.

### The bells

125. A row of **Music** and **Podcasts** has a bell (musicindex ADR 0172 R-PUSH-7 and R-PUSH-11 items 1 and 4). A
    station row has no bell (musicindex ADR 0140 R-STATION-1 item 6). The show page and the release page
    have a bell at the left of the information button when `hasLiveItem` of the page view is true (R-PUSH-11 item 11).
    A bell shows no pill (R-PUSH-11 item 4).
    No bell shows when `PushModel.bell` gives no value. The spoken name of the bell uses the feed title. This
    is a Rainbrook choice, open for the operator.
126. The start time of an upcoming row comes from `startTimeText` of the crate (R-PUSH-11 item 2). The app formats the
    clock and the date in the language of the labels.
127. The page **Notifications** has the parts of R-PUSH-11 items 8 and 9.

### The live row

128. The release page and the show page have the live row of musicindex ADR 0140 R-LIVEROW-1. The Library page of a
    saved show is a show page. While the stream plays, the button has the main control of the player for that stream:
    Pause for HLS and Stop for Icecast (ADR 0035 §Pause and Stop).

### Playback of a station

91. The play result of the crate gives the candidates, the live values and the `trackInfo` of the station. The
    candidates go to `SourceTrial` in their sequence (ADR 0054 §The source sequence). The words "primary stream" and
    "alternate stream" mean the first source and each source after it.
92. For a typed station, `trackInfo` gives the relay event, as before. For a station from a feed, the live values
    give the event by ADR 0032 items 13 to 15, as for a live item (R-STATION-2 item 3).
93. The App Intents and the play URL play the selected station. A station from a feed then sends `Play`, and it plays
    when the answer of the feed route gives a stream. With no connection to the index, it does not play
    (musicindex ADR 0140 §Consequences).

### Station storage

94. The app keeps the stored text of the crate station list (`toJson`) in the key `rainbrook.stations`, and the
    selected id in the key `rainbrook.selectedStationID`. The app writes them when a result has `changed` true. Swift
    keeps no station rule (musicindex ADR 0117 R-CORE-1, R-STATION-4 item 2).
95. The crate reads the stations that an earlier version of the app saved, with no loss (R-STATION-3 item 2). The app
    does no separate move step.

## Alternatives Considered

### The settings layout of musicindex ADR 0059: a tab row and one Save bar

That layout is for a desktop window. An iPhone settings screen applies each change at once.

### Keep the stations in Settings or in the Library

The listener plays a station in one place and edits it in a different place. The mockup puts the stations with the
other live sources.

### Boost history only in the Library

It is a record of payments, not an item of the Library. The boost sheet shows the split before a boost and the
result after it, in one place. The Boosts screen also opens it (item 28).

### The version line in Diagnostics

The mockup shows it there. musicindex ADR 0083 R-VERSION-4 puts it at the end of Settings, and Rainbrook already
follows that rule.

### Keep the Swift station store, and add the stations from a feed in Swift

The app then needs no change of the stored value. But musicindex ADR 0140 R-STATION-4 puts the station rules in the
crate, and Rainbrook for Android uses the same rules.

### No Save on the page Node

The page then follows item 14 with no exception. But a typed address applies only after the app reads its service
list, and that read can fail (musicindex ADR 0157 R-NODE-6). A store at each key sends a read at each key.

### The saved filter field in Search

The field can be in the Search tab, adjacent to the search field. The listener then sees the filter where it
applies. But two fields with query text on one screen are easy to mix up, and Rainbrook for Android has the field in
Settings. The two apps keep one place.

## Consequences

- `StreamSettingsDraft` and the **Save** of the Settings sheet go away. The tests that assert **Save** go away with
  them. The field checks move to the Core result of item 18.
- A change cannot be canceled as a group. A listener who changes a value by mistake changes it back.
- The page read of a release, a playlist and a curator gets one more include. It adds no request.
- The boost sheet and the **Boost history** screen show one history view.
- The Settings root has ten rows. The launch argument of the saved filter stays for the simulator checks.
- The Live tab opens on **Music** the first time. A person who follows artists selects **My Stations** to see the
  followed sections.
- Each play of a station from a feed needs a read of the index.
- The Swift files `Station.swift`, `StreamAddress.swift` and `StationList.swift` and their rules are not in the app.

## Open Points

- The shown words of this record have an entry in "Shown Words With No Row" of musicindex `docs/glossary.md`
  (musicindex ADR 0087 R-WORD-13). musicindex `547181c` adds **Playback**, **Wallet**, **Diagnostics**,
  "Connected", "Not connected", the Auto-boost words, **Edit Station**, **Delete Station** and **Listing on
  musicindex.org**. musicindex `30fd6e8` adds **Confirmed**, **Failed** and **Not known yet**. They are entries,
  not rows, because no feed field holds them.
- musicindex-lib commit `c6ef74a` exports `short_address` of musicindex ADR 0076 R-ADDRESS-2 from musicindex-ffi.
  The split rows of item 55 use it. ADR 0042 §Open Points gives the minimum commit.
- Operator choice, selected by Rainbrook, 2026-12-05: items 61 to 63. The operator answer gives a row that the
  change removes. These items apply the same rule to a selection, to a closed screen and to an add, from
  R-NOTICE-1 item 1.
- The curator page and the publisher artist page may not read the publisher feed with `GET /v1/feeds/{guid}`. The
  task packet finds out. If they do not, those pages show no **Support links** in this phase.
- Operator choice, selected by Rainbrook, 2026-12-05: **Recently live** stays in the Live tab, after **Stations**.
  The mockup has no sample row for it, and ADR 0057 §The Live tab item 3 gives it.
- Operator choice, selected by Rainbrook, 2026-12-05: after **Send**, the boost sheet stays open with the result
  (item 54). The mockup closes the sheet, but it has no result state. ADR 0047 §Manual boost shows the result in the
  sheet.
- Operator choice, selected by Rainbrook, 2026-12-05: the version line stays at the end of the Settings root
  (item 13), because Rainbrook follows musicindex ADR 0083 R-VERSION-4.
- Operator choice, selected by Rainbrook, 2026-12-05: the station editor marks no field as required. musicindex
  ADR 0111 and ADR 0120 do not name Rainbrook in their scope. **Save** is not active without a stream (ADR 0054).
- The glossary row for **Saved filter** and "Off" (musicindex ADR 0087 R-WORD-13). The glossary is in the
  musicindex repository.
- **Try Again** on each page of the index (item 129) is an orchestrator choice and is open for the operator.
- The words **Added** and **Off air**, and the eight orchestrator choices of musicindex ADR 0140, are open for the
  operator.
- The empty text of item 79 and the more button of item 88 are open for the operator.
- Android ADR 0005 shows the error state on the field. The iPhone page shows the error text only, because a SwiftUI
  `TextField` in a `Form` has no error state. A musicindex ADR can give one layout to the two apps.

## Acceptance Criteria

### Mechanical

- A Core test: the tab model gives **Live**, **Library**, **Settings** and **Search**, in that sequence.
- A Core test: the Live tab model gives the sections of item 5 in that sequence, and hides each empty section except
  **Stations**.
- `MainControlSymbolTests`: the main control of the player and the mini player has the filled circle symbols (item 39).
- `SettingsRootTests`: the Settings root model gives the five groups of item 12, in that sequence. Each row has a plain
  glyph and a tile color with 3:1 or more. The **Saved filter** value is "Off" for an empty text and for a text with only
  spaces, and the trimmed text for other text (items 12 and 66).
- `SavedFilterEditorTests`: the editor model stores a text with no error, keeps the previous text for a text with
  an error and shows the error, stores a text with a warning and shows the warning, removes the spaces at the ends,
  and removes the shown errors and warnings after a change of the text (items 70 to 73).
- `SavedCatalogFilterTests`: the toggle of item 96 starts with on, shows only with a saved filter, and keeps its value.
  The toggle of item 101 starts with off, keeps its value, and gives one update to each list.
- `FeedPageTests`: a withheld page, its full page when the item is saved or the toggle is on, and a release with one
  explicit track (items 103 and 104).
- `LibraryAddTargetTests`: the add of one explicit track with the toggle off gives the track (item 105).
- `VideoControlsTests`: the times and the states of item 110.
- `VideoFullScreenTests`: the tap, the turns and **Close** of items 99 and 110.
- `ArtworkSquareTests`: the side of the cover square for a given width and height, and the size of the picture in it
  (item 97).
- `ContentReportTests`: the address of a message gives the same subject and text after the decode. Each kind of item gives
  its GUIDs, and the local items and a curator page give no report (items 107 to 109).
- A Core test: for **Boost amount**, the text "250" gives the value 250. The text "0" and the text "abc" give the
  error and no value. The same edit results for **Minimum play time** and the custom daily limit (ADR 0039 item 2).
- A Core test: the override resolver gives no artist target. For a track with a release override and no other
  override, it gives the release amount. After the delete of item 29, the stored settings hold no artist override.
- A Core test: the page header model gives the actions of item 32 in that sequence for each page kind. The test
  includes a page with and without a track that can play, and with and without funding links. The artist page has
  no **Auto-boost**.
- `BatchTrackReadTests`: a failed page gives the text of the error row, and its refresh sends only the failed request.
  Each other state gives no error row (item 129).
- A Core test: the funding link read of item 36 keeps only `funding` rows, at most three, in the sequence of
  `position`.
- A Core test: the info menu model gives the groups and the entries of item 49 for a release track, a live item and
  a station, with no API JSON and no GUID.
- A Core test: the split model gives the rows of item 55 for a split with a fee: the groups, the sequence, the
  percentage text with one decimal and the sats for 1,000 sats.
- A Core test: the history model gives the result lines of item 57 for an entry with all parts confirmed, one part
  failed and one part unknown.
- `BoostHistoryTests`: the history model gives each of the four results of item 57, with its mark.
- A Core test: a delete of a station and its **Undo** give back the station list and the selection.
- `FeedLiveRowTests`: the states of the live row, the match with the stream that plays, and no request while the app is
  not active (item 128).
- `UndoPillsTests`: a removal stores the data of its undo, and **Undo** gives the same data back. A new removal and the
  background give the data of the old undo for the deletion of its files. A pill is announced one time for each number
  (items 59, 61, 64 and 65).
- A Core test: the stored value of `rainbrook.stations` that the earlier `StationStore` wrote reads into the crate
  station list with each station, in the same order, with the same name, stream, alternate stream and live value
  address, and with the same selected id (item 95).
- A Core test: `Segment` with **My Stations** before `Open` gives the followed sections (item 84).
- A Core test: the stored segment gives a `Segment` event before `Open`, and no stored segment gives no `Segment`
  event (item 76).
- A Core test: **Add** on a row gives a station from a feed in the station list, and the row then has `added` true
  (items 82 and 83).
- Core tests in `PlayerSourcesTests` and `MusicIndexAPITests`: the list, the entry that plays, the selection, the start
  position and the sequence after a failure (items 111 to 115).
- A search for the Swift station rules gives no line: `git grep -nE "struct StreamAddress|maximumCount = 20" Rainbrook`
  (item 94).
- The case files of `musicindex-api` check the 15 mechanical checks of musicindex ADR 0140.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- The tab bar shows **Live**, **Library**, **Settings** and **Search**.
- **My Stations** shows **Stations** first, with the plus in the header, the more button and the swipe delete, and the
  followed sections under the stations.
- The station that plays has the playing mark, the accent name and **Playing**. After a stop, they go away.
- The segmented control with three segments on a small phone, and with two segments on a node with no group
  `podcast`.
- A row with **Add**, and the same row with **Added** after the tap.
- A station from a feed that is off air.
- A typed station and a station from a feed in **My Stations**.
- Settings shows the five groups of item 12, each row with its icon tile and its value, and the version line. It has
  no **Done**. Examine the tiles in the two themes.
- A change of **Stream quality** stays after the screen closes and after a restart of the app.
- An invalid **Boost amount** shows the error. After the screen closes and opens again, the field shows the last
  valid amount.
- A release page shows the header with grain, then **Play**, the state icon, **Auto-boost** and **More**. An artist page has no **Auto-boost**.
- With no network, open a release page and an artist page. Each page shows "musicindex is not available" and
  **Try Again**. Connect the network and tap **Try Again**. The page loads.
- Delete a station from the player. The pill `Deleted "NAME"` with **Undo** floats above the lower edge of the
  player. After **Undo**, the station is back and selected, and it does not play.
- Remove a track from a personal playlist. The row leaves, and the pill floats above the mini player. The list does
  not move for it. The pill leaves after approximately 10 seconds. A shake then offers the same undo.
- **Play Next** on a track. The short pill `Plays next` shows for approximately 3 seconds, with no **Undo**.
- Play an item with a 16:9 video. The full picture shows in the square of the artwork, with the blurred cover above it
  and below it. Turn the phone to landscape. The full screen opens. Turn it back. The full screen closes, and the sound
  continues. Do the same check while the video is paused.
- Turn the phone to landscape again and tap **Close**. The player screen shows until you turn the phone to portrait and
  to landscape again.
- Look at the cover square on a small phone and on a large phone. It has one screen margin on each side, or only the
  height makes it smaller.
- On the full screen, wait until the controls hide. Touch the picture. The controls show, and pause, play and the seek
  bar operate. They hide again after 3 seconds. With VoiceOver on, they stay.
- Play an item with an audio file, a video file and an instrumental. The source line names the entry that plays. Select
  the video. It starts at the same position. Select the instrumental. It starts at zero. Play the item again from its
  row. It starts with the first source. An item with one source has no line.
- Play a downloaded item with two sources. The line shows **Downloaded**.
- Lock the phone while a video plays. The sound continues, and the lock screen shows the artwork. Open the app again.
  The picture shows at the play position.
- Open a release with support links, payments and credits. Tap the Information button. The three sections show, and ⋯ has
  no **Support links**.
- Open an artist with a publisher feed that has payments. The note is above the payments. An artist with only a name has
  no button.
- Tap ⋯ on a track row, then **Information**. The sheet shows the data of the track.
- The player screen has no **Settings** button. The info button opens the menu of item 49.
- The boost sheet shows the four sections. A tap on a split row shows the full address. After **Send**, the result
  shows and the new entry is open in **Boost history**.
- On the boost sheet, **Boost history** is closed until a tap. In the open list, each of the four results of item 57
  shows a different color, and each mark keeps its word.
- The **Saved filter** row shows "Off" with no saved text, and `-host:wavlake.com` after a save.
- The page shows the field, the example and the help text.
- The toggle of item 96 shows after a save, and does not show after the listener clears the field. With the toggle
  off, **Public playlists** shows no filter note.
- With the toggle of item 101 off, a release with an explicit track shows the text of item 103 below its rows. With the
  toggle on, the track shows and the text does not.
- The mark of item 106 is easy to see and does not cut the title, also with a large text size.
- The statement of item 117 shows below the toggle. In **About**, **Report a Content Concern** shows the address and
  opens an empty message to it.
- The report of item 107 opens a message with the correct item in the email app.
- The page shows an error for the text `rain`, and a warning for the text `-host:wavlake`.
- After a save of `-host:wavlake.com` on a node that cannot apply the field, Search shows the note of
  musicindex ADR 0128 R-QUERY-26 item 5. A node with no `list_filters` is such a node (R-QUERY-26 item 6). A node
  with `list_filters` applies `not_host`, and then no note shows.
