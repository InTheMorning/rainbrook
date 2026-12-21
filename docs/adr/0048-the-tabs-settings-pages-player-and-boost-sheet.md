# ADR 0048: The tabs, Settings, the pages, the player and the boost sheet

- Status: accepted. Phases 2, 3, 9 and 10 of the mockup build plan give the code of each item. §The saved filter
  has code from saved filter task 002. Its visual criteria are open.
- Date: 2026-12-09
- Changed by: [ADR 0051](0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md), §The Live tab items 5 to 8
  and 10.
- Changed by: musicindex ADR 0145 (`docs/adr/0145-the-about-screen-and-the-boost-text-notice-of-the-phone-apps.md`
  in musicindex), items 12, 27 and 53: the row **About**, no **App name** field, and the two boost text footers.
- Changed by: musicindex ADR 0154
  (`docs/adr/0154-the-phone-apps-use-plain-glyphs-and-icon-only-slide-buttons.md` in musicindex), R-GLYPH-1: the
  edit button of a station row shows three dots with no circle (`ellipsis`).
- Supersedes: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md), The tabs,
  Settings, the pages, the player and the boost sheet. ADR 0040 had three "Changed by" lines (ADR 0044, ADR 0046
  and ADR 0047). The saved filter row is a fourth change of item 12. This record restates each live rule of ADR
  0040, with the changes of those three records, and keeps its section names and its item numbers.
- Revised: 2026-12-06. Item 28: the Boosts screen keeps a **Boost history** row. The cause: **Boost** is not
  active without a payable target (item 2), so the boost sheet cannot always show the history.
- Revised: 2026-12-07. Items 54, 57 and 58: on the boost sheet, **Boost history** is one closed row. Each entry
  has one of four results, and each result mark has its own color.
- Revised: 2026-12-07. Items 22 and 23: the row **At end of queue**, and one line below each row name in place of
  the footer. Operator choice of 2026-12-07, Findings 1 and 2 of the [findings of 2026-12-07](../reviews/2026-12-07-manual-check-findings.md).
- Revised: 2026-12-11. Items 10 and 59 to 65: a removal shows the undo pill of musicindex ADR 0139, and **Play
  Next** and **Add to Queue** show its short pill. An addition shows no message. This replaces the operator choice of
  2026-12-05 about the row that keeps the message until the next action.
- Revised: 2026-12-20. Items 12 and 22: the Settings root starts with the row **Library**, and its screen holds
  **Download what you add**. The cause: the listener did not find the download setting in the row **Playback**
  (operator finding of 2026-12-20, "Open Findings" of `research_notes/client-apps/rainbrook-port-status.md` in
  musicindex-research). The row is before **Playback**, as the orchestrator session asked.
- Operator choice, 2026-12-11, relayed by the orchestrator session: option A of the drawings of musicindex ADR 0139,
  the small pill. **Play Next** and **Add to Queue** show the same pill with a short text for approximately 3 seconds
  and with no **Undo**.
- Operator choice, 2026-12-07, relayed by the orchestrator session: "Boost history should be a collapsed row.
  Opening it should show color-coded items instead of all-flat color successes, partial and failure icons." The
  source is finding 7 of the operator findings of 2026-12-07 in musicindex-research.
- Operator choice, 2026-12-12, relayed by the orchestrator session, with no mockup: the **Support links** button
  leaves the player button row, and its links become the group **Support links** of the info menu. Its place in the
  row gets the Library state icon of the song that plays, with the states and the taps of a track row. The info
  menu gets the first group **Song: TITLE** with **Open Release**. Items 39, 49, 50 and 51 give the rules.
- Operator choice, 2026-12-06: the edit button of a station row shows three dots (`ellipsis`, with no circle
  since musicindex ADR 0154 R-GLYPH-1), not the info symbol. The operator rejected the wrench and the pencil. The cause: the
  player uses the info button for a menu, and the gear is the Settings button of the tab. Items 6 and 7 give the
  change.
- Operator choice, 2026-12-11, relayed by the orchestrator session: in Search, the mini player must not move up
  above the keyboard. It stays above the tabs, and the keyboard covers it, as in the system music apps. Item 2
  gives the rule.
- Operator choice, 2026-12-06: the mini player shows the track title and the artist of item 39, not the name of
  the source. Item 2 points to item 39, and item 40 names only the navigation bar.
- Operator choice, 2026-12-05: "i accept the rainbrook mockups". The orchestrator session relayed the acceptance.
  The mockups are version 20 of the private artifact "Rainbrook settings and pages prototype"
  (`https://claude.ai/artifact/QdoMTg3qoR1UqJqYtXtFJU`). This record gives their screens in words.
- Operator choice, 2026-12-10, relayed by the orchestrator session: on the boost sheet, **Auto-boost** is above
  **Payments**. Item 52 gives the sequence.
- Changes: [ADR 0007](0007-nwc-wallet-configuration.md) §Settings. The wallet items are on the **Wallet** screen.
  The daily limit is only on the Auto-boost screen.
- Changes: [ADR 0017](../archive/adr/0017-stations-with-alternate-stream.md) §The station list, the items "Settings has a
  **Stations** section" and "**Add** opens an empty station editor". The list is in the Live tab, and the button is
  **Add Station**. The editor has **Delete Station**. The more button of a row opens its editor.
- Changes: [ADR 0022](0022-playback-log-and-artwork-retry.md) §The playback log, the path "Settings › Playback log".
  The path is **Settings › Diagnostics › Playback log**.
- Changes: [ADR 0031](0031-episode-date-and-support-links.md) §The Support links button items 10 to 13. The
  player has no **Support links** button. The links are the group **Support links** of the info menu (item 49).
  The button row has the info button and the Library state icon of the song that plays (item 51). Items 14 to 16
  stay for the **Support links** button of a page (item 37).
- Changes: [ADR 0036](../archive/adr/0036-boosts.md) §Settings, §Overrides items 2, 3, 5, 9, 10 and 11, §Manual boost (the split bullet and the
  **Payment details** bullet), §The split item 5 and §The history. The boost items are
  on the **Boosts** screen. The boost sheet has the splits, the auto-boost rows and the boost history. An override
  has no artist target (item 29).
- Changes: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The tabs items 1 and 2, §The Live tab and §The pages. The app
  has four tabs. **Stations** is a section of the Live tab. Each page has a header.
- Changes: [ADR 0039](0039-a-custom-daily-limit-and-no-limit.md) §Decision item 6. The daily limit is only on the
  Auto-boost screen.
- Operator choice, 2026-12-05: each setting applies at once. Settings has no **Save** and no **Cancel**.
- Operator choice, 2026-12-05: the artist page has no **Auto-boost**.
- Operator choice, selected by the orchestrator session, 2026-12-05: an override has no artist target, and the app
  deletes the stored artist overrides. No screen sets an artist override, and a rule that no screen reaches is
  deleted (global rule "Delete dead things").
- Operator choice, 2026-12-05: the info menu of the player has no API JSON and no GUID.
- Operator choice, 2026-12-05: after a change that the listener can take back, the row stays in its place and shows
  the message with **Undo** until the next action. The app shows no toast and no bar (musicindex ADR 0026
  R-NOTICE-1 items 1 and 3). The orchestrator session relayed the answer.
- Operator choice, 2026-12-05: the boost sheet names the split of a target **Payments**, the word of musicindex.org
  (musicindex ADR 0085 R-WORD-2). The field name `split` of `podcast:valueRecipient` stays in the code.
- Operator choice, 2026-12-05: no build of Rainbrook went to a person other than the operator. Item 29 deletes the
  stored artist overrides with no message.
- Operator choice, 2026-12-05: Rainbrook copies the layout of musicindex.org where the app has the same screen.
- Operator choice, 2026-12-09, relayed by the orchestrator session: the saved filter field is in the Settings root,
  in the same place as Rainbrook for Android ADR 0005 (option A). A row **Saved filter** opens a page with the field
  and its help text. The operator can change this choice at the human check.
- Operator choice, selected by Rainbrook, 2026-12-09: the saved filter field stores its text when the listener
  closes the keyboard and when the page closes, not at each change (item 70). Each part of a query is
  a different filter. A store at each change sends a new catalog request at each key.
- Operator choice, selected by Rainbrook, 2026-12-09: a warning shows in the `warning` color token, and an error in
  the `danger` color token of musicindex-assets.
- Closes: musicindex ADR 0128 "What This Record Leaves Open" item 2, for the iPhone app.
- Class: situational. Supersede this record when the app gets a different tab set, a different save method for
  settings, or a different primary screen.
- Related:
  - [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md): the colors, the segmented control and
    the grain of the screens of this record.
  - [ADR 0042](0042-search-reads-the-shared-query-text.md): the Search tab.
  - [ADR 0043](0043-the-on-screen-keyboard-closes-as-in-system-apps.md): the keyboard of each field.
  - [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md): the Library tab, the selection, the
    downloads, the Playlists tab and the **More** sheet.
  - Rainbrook for Android ADR 0005: `~/build/rainbrook-android/docs/adr/0005-the-saved-filter-setting.md`.
  - musicindex ADR 0128: the saved catalog filter.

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

5. The Live tab has these sections, in this sequence: **Live now**, **Starting soon**, **Stations**, **Recently
   live** and **New from your artists**. ADR 0057 §The Live tab gives the rows of each section except
   **Stations**. A section with no row does not show, except **Stations**.
6. **Stations** has the rows of ADR 0054 §The station list. A row shows the name and the host of the stream. A mark
   shows the selected station. A tap on a row selects the station and plays it. The more button of a row opens
   its editor. A swipe to the left on a row deletes the station.
7. After the rows, **Add Station** opens an empty editor. The footer is "A tap on a station plays it. The more
   button edits it." The footer also shows the relay status text of `RelayStatusText`, if there is one.
8. With no station, the section shows "Add a station to play." and **Add Station** (musicindex ADR 0026 R-EMPTY-1).
9. The station editor has **Cancel**, the title and **Save**. Its fields are **Name**, **Stream**, **Alternate
   stream** and **Live value address**, in that sequence. **Save** is not active while the stream field is empty
   (ADR 0054). A station is an item that the listener makes, not a setting, so the editor keeps **Save**.
10. The editor of a station that exists has **Delete Station** at the end. A delete from the editor, from the swipe
    or from the player shows the undo pill of item 59. The row leaves the list immediately. A delete of the selected station stops the
    playback (ADR 0054). **Undo** gives back the station and its selection. It does not start the playback.
11. When the editor saves, and when the selected station changes, the app reads the relay event address of the
    selected station again. If the address changed, `TrackInfoModel` starts the relay client again.

### The Settings root

12. The Settings tab has a list with seven rows, in this sequence: **Library**, **Playback**, **Wallet**,
    **Boosts**, **Saved filter**, **Diagnostics** and **About**. Each row opens its screen in the navigation stack.
    Each row shows a short value at its end:
    - **Library**: "On" or "Off", the value of **Download what you add**.
    - **Playback**: the stream quality.
    - **Wallet**: "Connected" or "Not connected".
    - **Boosts**: "Auto-boost on" or "Auto-boost off".
    - **Saved filter**: the saved text, or "Off" (item 66).
    - **Diagnostics**: no value.
    - **About**: no value. musicindex ADR 0145 R-ABOUT-1 to R-ABOUT-3 give its screen and the Licenses screen.
13. The footer of the root is "Each change applies at once." Below it is the version line of musicindex ADR 0083
    R-VERSION-4, with **Copy**. The listener can select the text of the line.
14. The Settings tab has no **Done**, **Cancel** or **Save**. The **Auto-boost settings** row of the boost sheet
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

22. The **Library** screen has one row: **Download what you add** (ADR 0044). The **Playback** screen has these
    rows, in this sequence: **Chime while connecting**, **At end of queue** (ADR 0034), **Stream quality** and
    **HLS buffer** (ADR 0020).
23. Each row has one short line below its name. The line tells what the row does and, if it is not at once, when a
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
    1. **Auto-boost**: a row that opens the Auto-boost screen. It shows "On" or "Off".
    2. The group **Each boost**: **Boost amount**, **Boost message** and **Your name**, with the ranges, the
       limits and the defaults of ADR 0047 §Settings. An invalid **Boost amount** shows "Enter 1 to 100,000 sats.
       The amount stays N sats." The footer of the group is item P4 of musicindex ADR 0145 (R-ABOUT-5 item 2).
    3. The group **Last boost**: the result of the last boost, if there is one.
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
    1. **Play**, the main action, with the prominent style. On a release page, a playlist page and a personal
       playlist page, when the page has a track that can play (ADR 0057 §The sources of a context item 3).
    2. The Library action of ADR 0044, on a release page.
    3. **Follow**, or **Following** when the listener follows the page, on an artist page, a playlist page and a
       curator page (ADR 0057 §Follows).
    4. **Auto-boost**, on a release page. It shows the override, for example "Auto-boost: 200 sats" or "Auto-boost:
       Off". A tap opens the override sheet (ADR 0047 §Overrides).
    5. **Support links**, when the feed of the page has one funding link or more.
    6. **More**, on a release page, a playlist page and a personal playlist page. It opens the **More** sheet of
       ADR 0044.
33. Each action has a touch target of 44 points (musicindex ADR 0068 R-TARGET-1). Each action has an icon and a
    word. The row scrolls to the side when it is wider than the screen.
34. After the actions, the page shows the error line or the progress. Then it shows the **Live** section of an
    artist. Then it shows the tracks, or the linked pages: **Releases** on an artist page, **Playlists** on a curator
    page.
35. The **Tracks** section of a page:
    - The heading row has **Tracks**, **Select** (ADR 0044) and, from 8 tracks, the reverse button of musicindex
      ADR 0054 R-LIST-14.
    - A row shows the artwork, the number, the title, the artist on a playlist page, the Library state of ADR 0044, the duration
      and **More**.
    - The section shows the first 25 rows, then "Show all N" (musicindex ADR 0110 R-ROWS-1).
    - A gray track cannot play. With a gray track, the footer is "A gray track cannot play."
36. The page reads its funding links with `include=source_links` in its read of `GET /v1/feeds/{guid}`. It keeps the
    rows with the `link_type` `funding`, at most three, in the sequence of `position` (stophammer ADR 0082). An
    artist with a `name` row has no feed, so its page has no **Support links**.
37. **Support links** on a page opens the sheet of ADR 0031 items 14 to 16. The page and the player use the same
    sheet. The sheet names the page: "Links of TITLE".
38. ADR 0031 item 20 still applies to the player button. The player reads its links only from the display state.

### The player screen

This section restates the live rules of ADR 0014, with the changes of ADR 0028, ADR 0031 and ADR 0035.

39. The player screen shows only these items:
    - The artwork: the track image, else the station image, else the placeholder (ADR 0028 item 5).
    - The title: the track title, else the station title, else "Rainbrook" (ADR 0028 item 4, ADR 0029).
    - The artist, if there is one.
    - The album and the date line of ADR 0031 §The date line.
    - The live line of ADR 0035 §The HLS window and the auto-boost heart of ADR 0047 §The signals.
    - One status line. It shows while the app waits for the network, is interrupted or fails, and when no station
      is selected. It does not show while the stream plays, because the main control shows that state. It does not
      show while the app is stopped with a selected station, because **Play** shows that state.
    - The controls of ADR 0035 §The sources and §The player screen.
    - The button row: the AirPlay route button, the info button, the Library state icon of the song that plays
      (item 51) and **Boost**. **Boost** opens the boost sheet.
    - In the navigation bar: the button that closes the player, the name of the source, and **Up Next** of ADR 0034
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
46. Without a track, Now Playing shows the station title, else "Rainbrook", and "Live radio" (ADR 0028 item 4).
47. `RadioPlayer` makes the `MPMediaItemArtwork` in a `nonisolated static` function. MediaPlayer calls the artwork
    handler on a thread that is not the main thread. A handler from a `@MainActor` context stops the app with a
    Swift 6 runtime check.
48. `RainbrookCore` holds the display and chime logic: `PlayerScreenModel` (the status text and the main control),
    `ChimeSetting`, `LoadedAudio`, `TrackLines` and `RelayStatusText`. The SwiftUI views and `RadioPlayer` read these
    values and contain no other display or chime rules.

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
    the queue track. The icon has the image, the states and the taps of a track row (`LibraryItemState`,
    musicindex ADR 0126). A tap adds the song to the Library, stops or retries a download, or else opens the menu
    with **Remove from Library** and **Download** or **Remove Download**. With no song identity, for example with
    an ICY text only, the icon is not active.

### The boost sheet

52. The boost sheet has **Cancel** and the title **Boost**. Below them are the title and the artist of the target.
    Then the sheet has four sections, in this sequence: the send group, **Auto-boost**, **Payments** and **Boost
    history**.
53. The send group has **Amount** (from **Boost amount**), **Message** (empty) with the line P5 of musicindex
    ADR 0145 below it (R-ABOUT-5 item 3), the routing fee estimate of
    ADR 0047 §The routing fee, and the main button "Send N sats". The estimate text is "Routing fees are extra:
    about N sats for N payments."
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

musicindex ADR 0139 R-NOTICE-2 and R-NOTICE-4 give the pill, its position, its time and its texts. These items give
the parts of Rainbrook.

59. These removals show the undo pill:
    - **Remove from Library**, **Remove Download**, **Remove from Playlist** and **Delete Playlist**.
    - A deleted station (item 10).
    - **Clear** of **Up Next**, and the swipe delete of an item of **Up Next** (ADR 0034 §Start, add and remove
      item 4).

    **Play Next** and **Add to Queue** show the short pill.
60. An addition, a move and **New Playlist** show no message. The state icon or the row shows the result. A failure
    shows its text at the row of the action, or in the line below the header buttons, until the next tap.
61. musicindex-lib keeps the one pending undo and gives the text of each pill (`PillModel`, musicindex ADR 0117
    R-CORE-1 item 4). One undo center of the app keeps the data that **Undo** puts back, the timer and the change to
    the background.
62. The root screen, the player and the **Up Next** sheet each show the pill. On the player and in the sheet, the pill
    floats above the lower edge of the screen.
63. The shake undo of iPhone does the pending undo, also after the pill left (R-NOTICE-2 item 8). Its menu names the
    text of the pill.
64. When the scene phase becomes the background, the undo ends. The app then deletes the files of a removed download
    (ADR 0044 item 33).
65. VoiceOver announces a pill one time for each pill number. With VoiceOver, the undo pill stays until the next
    action: a tab change, or an action of a **More** sheet or of the selection bar. **Undo** is a button with the
    name "Undo".

### The saved filter

66. The **Saved filter** row of the Settings root (item 12) shows the saved text at its end on one line. When the
    text is long, the row cuts it at the end and shows an ellipsis. When no text is saved, the row shows "Off". The
    row opens the page **Saved filter** in the navigation stack of Settings.
67. The page has the title **Saved filter** and a back button. It has one text field on one line, with no automatic
    correction and no automatic capital letter. The empty field shows the example `-host:wavlake.com`.
68. The text below the field is: "Search and Library hide each result that this filter removes. Use a minus sign before
    each term. Example: -host:wavlake.com hides the releases from wavlake.com. Clear the field to show all
    results."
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

- The Settings root has seven rows. The launch argument stays for the simulator checks.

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
- Android ADR 0005 shows the error state on the field. The iPhone page shows the error text only, because a SwiftUI
  `TextField` in a `Form` has no error state. A musicindex ADR can give one layout to the two apps.

## Acceptance Criteria

### Mechanical

- A Core test: the tab model gives **Live**, **Library**, **Settings** and **Search**, in that sequence.
- A Core test: the Live tab model gives the sections of item 5 in that sequence, and hides each empty section except
  **Stations**.
- `SettingsRootTests`: the Settings root model gives **Playback**, **Wallet**, **Boosts**, **Saved filter** and
  **Diagnostics**, in that sequence. The **Saved filter** value is "Off" for an empty text and for a text with only
  spaces, and the trimmed text for other text (items 12 and 66).
- `SavedFilterEditorTests`: the editor model stores a text with no error, keeps the previous text for a text with
  an error and shows the error, stores a text with a warning and shows the warning, removes the spaces at the ends,
  and removes the shown errors and warnings after a change of the text (items 70 to 73).
- A Core test: for **Boost amount**, the text "250" gives the value 250. The text "0" and the text "abc" give the
  error and no value. The same edit results for **Minimum play time** and the custom daily limit (ADR 0039 item 2).
- A Core test: the override resolver gives no artist target. For a track with a release override and no other
  override, it gives the release amount. After the delete of item 29, the stored settings hold no artist override.
- A Core test: the page header model gives the actions of item 32 in that sequence for each page kind. The test
  includes a page with and without a track that can play, and with and without funding links. The artist page has
  no **Auto-boost**.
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
- `UndoPillsTests`: a removal stores the data of its undo, and **Undo** gives the same data back. A new removal and the
  background give the data of the old undo for the deletion of its files. A pill is announced one time for each number
  (items 59, 61, 64 and 65).
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- The tab bar shows **Live**, **Library**, **Settings** and **Search**.
- **Live** shows **Stations** after **Starting soon**, with **Add Station**, the more button and the swipe delete.
- Settings shows the five rows of item 12, each with its value, and the version line. It has no **Done**.
- A change of **Stream quality** stays after the screen closes and after a restart of the app.
- An invalid **Boost amount** shows the error. After the screen closes and opens again, the field shows the last
  valid amount.
- A release page shows the header with grain, then **Play**, the Library action, **Auto-boost**, **Support links**
  and **More** in one row. An artist page has no **Auto-boost**.
- Delete a station from the player. The pill `Deleted "NAME"` with **Undo** floats above the lower edge of the
  player. After **Undo**, the station is back and selected, and it does not play.
- Remove a track from a personal playlist. The row leaves, and the pill floats above the mini player. The list does
  not move for it. The pill leaves after approximately 10 seconds. A shake then offers the same undo.
- **Play Next** on a track. The short pill `Plays next` shows for approximately 3 seconds, with no **Undo**.
- The player screen has no **Settings** button. The info button opens the menu of item 49.
- The boost sheet shows the four sections. A tap on a split row shows the full address. After **Send**, the result
  shows and the new entry is open in **Boost history**.
- On the boost sheet, **Boost history** is closed until a tap. In the open list, each of the four results of item 57
  shows a different color, and each mark keeps its word.

- The **Saved filter** row shows "Off" with no saved text, and `-host:wavlake.com` after a save.
- The page shows the field, the example and the help text.
- The page shows an error for the text `rain`, and a warning for the text `-host:wavlake`.
- After a save of `-host:wavlake.com` on a node that cannot apply the field, Search shows the note of
  musicindex ADR 0128 R-QUERY-26 item 5. A node with no `list_filters` is such a node (R-QUERY-26 item 6). A node
  with `list_filters` applies `not_host`, and then no note shows.
