# ADR 0044: The Library holds items, with downloads and personal playlists

- Status: accepted. Phases 4 to 7 of the mockup build plan give the code. The visual criteria are open.
- Date: 2026-12-05
- Operator choice, 2026-12-05: "i accept the rainbrook mockups". The orchestrator session relayed the acceptance.
  The mockups are version 20 of the private artifact "Rainbrook settings and pages prototype". This record gives
  their Library, selection, downloads and Playlists tab in words.
- Revised: 2026-12-06. Item 35 gives the Playlists tab a **Queue** segment. The segments are **Queue**,
  **Personal** and **Public**, in that sequence. The **Up Next** button of the full player (ADR 0058 item 39) stays.
- Operator choice, 2026-12-06, relayed by the orchestrator session: "queue first, then personal then public". The
  label is **Queue**.
- Revised: 2026-12-07. Item 5 shows the **Artists** rows in one list with no group. Each row keeps the dot of
  item 13.
- Operator choice, 2026-12-07, relayed by the orchestrator session: "Rainbrook will have the proper color dots for
  its library items, but artist segregation by stated rel, verified, name only will only happen in search". The
  source is finding 3 of the operator findings of 2026-12-07 in musicindex-research.
- Revised: 2026-12-07. Item 36 also shows the public playlists of the index that the listener does not follow, below
  the follows. **Public** has no text that sends the listener to Search.
- Operator choice, 2026-12-07, relayed by the orchestrator session: "Public playlists should not redirect user to
  Search. It should show public playlists." The source is finding 1 of the operator findings of 2026-12-07 in
  musicindex-research.
- Revised: 2026-12-07. Items 50 to 53 give one row for each release and each track in the app, 56 points high.
  Item 15 applies to each of these rows.
- Operator choices, 2026-12-07, relayed by the orchestrator session, for finding 4 of the operator findings of
  2026-12-07 in musicindex-research: "Each track row shows the artwork, also on the release page." "A Rainbrook row
  is 56 points high." "Each track row shows the Library or download icon and the duration, also in Search and in
  the queue. A row of an item that is not in the Library shows no icon."
- Revised: 2026-12-07. Item 4 keeps the stated kind and the track count of a release. The app computes each type
  word again when it loads the Library.
- Operator choice, 2026-12-07, relayed by the orchestrator session: "fix on load".
- Revised: 2026-12-08. Items 15, 16, 51 and 52 show one state icon of musicindex ADR 0126 in one column, with a
  tap for each state. A row of an item that is not in the Library shows the plus. This replaces the operator choice
  of 2026-12-07 "A row of an item that is not in the Library shows no icon."
- Operator choice, 2026-12-08, relayed by the orchestrator session: icon set A of musicindex ADR 0126 (accepted in
  musicindex `b0ec05b`). The plus shows on each track row and each release row. When a row has no track data, the
  app reads the feed first and then adds.
- Revised: 2026-12-11. Item 51 gives the rows complete text on more than one line at the accessibility text sizes.
- Revised: 2026-12-30, items 16 and 45. The state icon of a public release page only shows the state, and ⋯ has the
  Library actions and **Stop Downloads** (musicindex ADR 0126 R-LIBRARY-7, ADR 0166 R-PAGEHEADER-1 item 3).
- Operator choice, 2026-12-11, relayed by the orchestrator session: at the very large text sizes, the text of a list
  row wraps and is not cut, in the two phone apps. The operator saw a sketch of the track row and said: "yes. i am
  not very concerned with row height when it improves legibility".
- Revised: 2026-12-11. Item 45 gives the **More** sheet to a release row. Before, the tap of item 15 did nothing on
  the release rows of the Library, the artist page and **Live**. It also did nothing on the rows of Search and the
  queue.
- Revised: 2026-12-11. Items 15, 33, 47 and 48: a removal shows the undo pill of ADR 0058 item 59.
  The files of a removed download go when the undo ends. Source: musicindex ADR 0174.
- Revised: 2026-12-12. Item 51: at a default text size, the **Follow** control of a row shows only its symbol, in a
  circle of 44 points. The accessibility text sizes keep the control with its word below the row content.
- Operator choice, 2026-12-12, relayed by the orchestrator session: option B of the two mockups, because the button
  with its word cut the name of a label in Search to "Test Recor…".
- Revised: 2026-12-28. Items 47 to 49: an addition of more than one item shows the addition pill with **Undo**.
  Source: musicindex ADR 0174 R-NOTICE-6.
- Orchestrator choice, 2026-12-30, the new item 54: a Library release with no answer of the index keeps the actions of
  its stored tracks. The stored rows are a choice of this session, because Play, **Select** and **Reverse** need them.
  Open for the operator.
- Bar: difficult to change. The record adds two stores on the phone, the Library and the personal playlists, and a
  folder of downloaded audio. A later change of their format needs a migration of the data of the listener.
- Revised: 2026-12-18. Item 17 cites musicindex ADR 0166 R-PAGEHEADER-4 item 1 for a page: the page has no
  heading row of **Tracks**, and **Select** is an item of ⋯. The orchestrator session relayed the correction. The
  code follows ADR 0166.
- Revised: 2026-12-20. Item 13 gives a track tile no controls that a person can see. A long press opens the menu.
- Revised: 2026-12-20. Item 52 names the Library segment **New** in place of the Live section **New from your
  artists** (musicindex ADR 0155 R-NEW-9).
- Operator choice, 2026-12-20, relayed by the orchestrator session: option C of the track tile mockups
  (`check-apks/tile-mockups/tiles.png` in musicindex-research). Task:
  [track tile task 001](../tasks/track-tile-task-001-no-visible-controls.md).
- Revised: 2026-12-26. Items 17 to 20 and 51 do not apply to the queue screen. It has its own row and its own
  selection bar (musicindex ADR 0171 R-QUEUELOOK-1, R-QUEUESELECT-1 and R-QUEUESELECT-2).
- Revised: 2027-01-01, items 5 to 7, 13 and 51 to 53. musicindex-lib gives the lines of a row, and no list has a duration
  column (musicindex ADR 0180, [task](../tasks/lib-110-task-002-row-lines.md)).
- Revised: 2027-01-01, items 17 and 18. musicindex ADR 0181 gives each list one list menu
  ([task](../tasks/list-menu-task-001-one-list-menu.md)).
- Changed by: [ADR 0045](0045-a-private-feed-in-the-library.md). A Library item has a source, and a private feed
  is an item with its own key, page and actions.
- Changed by: [ADR 0046](0046-design-b-tabs-library-segments-and-one-list-menu.md). **Playlists** is the fourth Library segment, the
  queue is only in the queue sheet, and the Library has one list menu (items 1, 10, 13, 14, 35 to 37, 40
  and 42).
- Changes: [ADR 0034](0034-the-playback-queue.md) §Start, add and remove items 1 and 2. A personal playlist is a
  context. **Play Next** and **Add to Queue** also take a list of tracks.
- Changes: [ADR 0037](../archive/adr/0037-the-musicindex-browser.md) §The data source item 6 and §Follows item 6. The app keeps the
  Library items and the personal playlists on the phone. The Library has **Artists**, **Releases** and **Tracks**.
  The followed playlists and curators are in the Playlists tab.
- Changes: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) item 35. A track row of a page also
  shows the artwork (item 51).
- Uses:
  - musicindex ADR 0053 R-LIST-8, R-LIST-10 and R-LIST-12, ADR 0054 R-LIST-13 and R-LIST-14: the sort, the reverse
    and the view of a list.
  - musicindex ADR 0057 R-ARTIST-1: the rules that give the dot of an artist row (item 13).
  - musicindex ADR 0080 R-LIST-1 and R-LIST-2: the letter row and the drag handle.
  - musicindex ADR 0110 R-ROWS-1: "Show all N".
  - musicindex ADR 0119 R-CURATOR-7 to R-CURATOR-9: the curator rows.
  - HitIt ADR 0116 Decision 14: the download queue.
  - musicindex ADR 0179 R-LIBRARY-1 to R-LIBRARY-5: the state icon of a row and of the release page (items 15
    and 16).
- Class: situational. Supersede this record when the Library or the personal playlists move to an account or to a
  shared store. Also supersede it when the app stops to download audio.
- Related: [ADR 0040](../archive/adr/0040-the-tabs-settings-pages-player-and-boost-sheet.md) gives the tabs, the page header and
  the message of an action. [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md) gives the
  segmented control.

## Context

- On 2026-12-05 the Library lists the follows and the stations (ADR 0037 §Follows item 6). The listener cannot keep
  a release or a track, and cannot play without the network.
- ADR 0037 §The data source item 6 keeps no API data on the phone, except the follows.
- The app has no playlist of the listener. **Play Next** and **Add to Queue** take one track (ADR 0034).
- HitIt has a Library, downloads and playlists (HitIt ADR 0116). musicindex.org has the list controls that this
  record uses, but no Library and no personal playlist.

## Decision

### The Library

1. The title row of the Library tab has the title **Library**, the sort menu and the view icons. Below it is a
   segmented control with **Artists**, **Releases** and **Tracks** (ADR 0041 items 7 to 9).
2. A Library item is a release or a track that the listener added. An added release includes each of its tracks that
   can play.
3. When the listener removes one track of a release in the Library, the release leaves the Library. Its other tracks
   stay as tracks. This item does not apply to a saved show or to a private show. When the listener removes one
   episode, the show stays in the Library with its other episodes (musicindex ADR 0177 R-KEEPSHOW-1).
4. The app keeps the Library in a file in its Application Support folder. The file stays on the phone, as the file
   of the follows (ADR 0057 §Follows item 2). An item keeps the data that the app needs to show it and to play it with
   no network:
   - The feed GUID and the track GUID.
   - The titles, the artist name and the type word.
   - The stated kind and the track count of the release feed. When the app loads the Library, it computes each type
     word again with `releaseTypeWord` of musicindex ADR 0180 R-CLIENT-2. It saves a changed word. An item from
     before 2026-12-07 has no kind and no count. Its "Album", "EP" or "Single" stays. Its "Release" gets the count of
     its stored tracks, and a single track gets no type word.
   - The release date and the duration.
   - The artwork URL and the audio URL.
5. **Artists** shows the artists of the Library items and each followed artist in one list, with no group heading.
   The list follows the sort of item 10, and "Unknown artist" is last. A row shows the dot of the link state, the name and
   the line of musicindex ADR 0180 R-ROWTEXT-4. A tap opens the artist page.
6. **Releases** shows the releases of the Library. A row shows the artwork, the title, the dot, the
   type, the artist and the Library state. A tap opens the release page.
7. **Tracks** shows the tracks of the Library. A row shows the artwork, the title, the artist, the duration and the
   Library state. A tap plays the track. The context is the **Tracks** list in its shown sequence.
8. The footer of each segment tells what it holds:
   - **Artists**: "The artists of the items in your Library and the artists that you follow."
   - **Releases**: "The releases that you added. A release streams. The icon shows a release that you downloaded for
     offline play."
   - **Tracks**: "The tracks that you added, alone or with their release. A tap plays the track. A gray track cannot
     play."
9. With no item, a segment shows "Add a release or a track with More or Select." (musicindex ADR 0026 R-EMPTY-1).

### The list controls

10. Each list of this record has a sort menu, and **Artists**, **Releases**, **Tracks**, **Public** and **Personal**
    also have the view icons **Rows** and **Tiles**:

    | List | Sorts, the first is the default | View |
    | --- | --- | --- |
    | **Artists** | A to Z, Z to A, Newest, Oldest | Rows |
    | **Releases** | Newest, Oldest, A to Z, Z to A | Tiles |
    | **Tracks** | Newest, Oldest, A to Z, Z to A | Rows |
    | **Public** | Newest, Oldest, A to Z, Z to A | Tiles |
    | **Personal** | Newest, Oldest, A to Z, Z to A | Tiles |

11. The sort names follow musicindex ADR 0054 R-LIST-13 item 2. **Newest** of a track uses the release date. Newest
    of an artist uses its newest release. **Newest** of a personal playlist uses the date that the listener made it.
    A row with no date is last in each direction.
12. **A to Z** reads a number in a name as a number (musicindex ADR 0053 R-LIST-12 item 1). In **A to Z** and **Z to
    A**, a letter row starts the list at a letter (musicindex ADR 0080 R-LIST-1 item 2). The sequence is "#", then A
    to Z. **Z to A** gives Z to A, then "#" (musicindex ADR 0054 R-LIST-13 item 6).
13. A tile list has two columns. A tile shows the artwork, the name and the lines of its row (musicindex ADR 0180
    R-ROWTEXT-1 item 5). The state icon is at the end of the first line. A track tile has no ⋯ button and no state
    icon, and its artwork fills the column. It shows the title on a maximum of 2 lines, and a lock for a private track. A
    long press on a track tile opens the menu of ⋯, and VoiceOver gives the same items as custom actions.
    - A tile has no slide action, and its menu has the same actions.
14. The app keeps the sort and the view of each list on the phone.

### The Library state

15. A release row and a track row of items 51 and 52 show one state icon in one column (musicindex ADR 0179
    R-LIBRARY-1). The icon has the SF Symbol, the color, the tap and the VoiceOver word of the seven states of
    musicindex ADR 0179 R-LIBRARY-2 and R-LIBRARY-3. An item in the Library with a downloaded file shows
    **Downloaded**.
    - In a list of the tab **Library**, a row with the state **In Library** has an empty slot with no tap and no word.
      The slot keeps its width. **More** opens the sheet (musicindex ADR 0179 R-LIBRARY-1 item 4).
    - A track gives **Queued** for a waiting download, **Downloading** for a running download, and
      **Download failed** after the last try. With no download, it gives **Downloaded**, **In Library** or
      **Not in Library**.
    - A release gives the first match of this sequence: a track downloads, a track waits, a track failed, each
      track or some tracks are downloaded, the release is in the Library or not. The ring of **Downloading** of a
      release shows the part of all its tracks.
    - The tap of **Not in Library** adds the item. When the row has no track data, the app reads the feed of the
      item first. The plus stays until the add ends. The add shows no message (ADR 0058 item 60). A failure
      shows its text at the row, or the failure text of the release page.
    - The tap of **Queued** and **Downloading** stops the download. A downloaded file of the release stays. The tap
      of **Download failed** starts the download again. Each other tap opens the **More** sheet of the row.
    - In a list of rows, each icon is at the same horizontal position. The icon has one frame of 44 points or more,
      with a tap or with no tap. The count of a partly downloaded release is at the left of the ring. In a list that
      has rows with **More**, the arrow of a link row with a state icon has the width of **More**.
16. The action row of a release page (ADR 0058 item 32) shows the state icon of item 15 for the release. VoiceOver says
    **Not in Library**, **In Library**, **Queued**, **Downloading**, **Partly downloaded**, **Downloaded** or
    **Download failed**.
    - The icon is in a round button that adds or removes the release (musicindex ADR 0179 R-LIBRARY-7). The crate gives
      the action, the hint and the reason of a button that is not available.
    - The button of "In the Library" has the symbol `square.stack.fill`, as in a row (musicindex ADR 0179
      R-LIBRARY-2).
    - In that button, the ring of **Downloading** has no square, because the square looks like a stop control. The row has
      one height in each state, with the count inside that height. Operator choices, 2026-12-30, relayed by the
      orchestrator session.
    - The same button is on a private release page and on a show page.

### Selection

17. **Select** is an entry of the list menu of a Library list (musicindex ADR 0181 R-PHONEMENU-2). On a page,
    **Select** is an item of ⋯ (musicindex ADR 0166 R-PAGEHEADER-4 item 1). It starts the selection. A row then shows a
    check circle, and a tap on a row selects it or clears it. A gray track cannot be selected. A row
    that leaves the list or becomes gray leaves the selection. Items 17 to 20 do not apply to the queue screen
    (musicindex ADR 0171 R-QUEUESELECT-1 and R-QUEUESELECT-2).
18. In the selection, the title row shows **Select all**, or **Clear Selection** when each row is selected. In a Library
    list, it is immediately before the list menu (musicindex ADR 0181 R-PHONEMENU-5).
19. The selection bar shows **Done**, the count ("2 tracks", "1 release") and four icon buttons, in this sequence:
    **Add to Library**, **Download**, **Remove Download** and **Remove from Library**. The last icon is red.
20. Each icon always shows. An icon that does not apply to the selected items is not active, so the bar does not
    change its size. Each icon has its name for VoiceOver and a touch target of 44 points (musicindex ADR 0068
    R-TARGET-1).
21. A Library list has no **Add to Library** icon, because each item is already in the Library.
22. On a personal playlist page, the red icon is **Remove from Playlist**.
23. A selected artist stands for its Library items.
24. After an action, the selection ends.

### Downloads

25. **Download** adds the item to the Library and downloads each of its tracks that can play.
26. The download queue follows HitIt ADR 0116 Decision 14:
    - It runs a maximum of three downloads at the same time, and never two of one release.
    - One failure does not stop the queue.
    - Each download gets three tries. An answer of 429 follows
    ADR 0057 §The data source item 4.
27. The app downloads with a background `URLSession`. A download does not start while Low Data Mode is on
    (`allowsConstrainedNetworkAccess` is false). It uses a cellular network only when **Wi-Fi only** is off for its
    type (musicindex ADR 0177 R-WIFI-1). The crate decides if a download can start (R-WIFI-2).
28. The files are in a folder of Application Support. The app excludes the folder from backup.
29. A track with a file plays from the file. Else it plays from its audio URL.
30. After the third failed try, the track shows **Download failed**. **Download** tries again.
31. **Remove Download** deletes the files of the items. The items stay in the Library. **Remove from Library**
    removes the items and deletes their files.
32. Settings › Library has **Auto-download** and **Wi-Fi only** for Music and for Podcasts. musicindex ADR 0177
    R-DLSET-1 owns their values, texts and defaults. R-AUTODL-1 to R-AUTODL-4 give the items that download.
33. After a **Remove Download** or a **Remove from Library**, the app deletes the files when the undo ends
    (musicindex ADR 0174 R-NOTICE-2 item 7). The end of the pill is not the end of the undo. **Undo** before that
    time keeps the files. If the app stops before that time, it deletes the files at the next start.
34. An auto-boost of a track that plays from a file uses the trigger of ADR 0047. Without the network, the payment
    follows ADR 0047 §The retry and §The failure reason.

### The Playlists tab

35. The Playlists tab has the title **Playlists** and a segmented control with **Queue**, **Personal** and
    **Public**, in that sequence. The tab opens on **Public**. **Personal** and **Public** show the sort menu and the
    view icons. **Queue** shows the list of the queue of ADR 0034: the current item, **Queue**, **Next from: TITLE** and the
    history. The listener can reorder and remove an item of the section **Queue** there, as in the queue sheet. **Queue** shows
    no sort menu and no view icons.
36. **Public** shows the followed curators first, then the heading **Other playlists** with each followed playlist
    that has no confirmed curator (musicindex ADR 0119 R-CURATOR-7 and R-CURATOR-9). A curator row gives the role
    label, the count and the date of its newest playlist (R-CURATOR-8). Below the followed playlists, the heading
    **Other playlists** also has each public playlist of the index that the listener does not follow. The source is
    `GET /v1/feeds/recent?medium=musicL`. A playlist that a followed curator confirms is not in that part. These rows
    use the sort of the list, and show the release artist of the feed. **Public** shows them also when the listener
    follows nothing. The footer is "The curators and the playlists that you follow are at the top. The other public
    playlists are below them."
37. **Personal** shows the playlists of the listener and **New Playlist**. The footer is "Your own playlists. They stay
    on this iPhone. Use More on a track or a list to add tracks."

### Personal playlists

38. The app keeps the personal playlists in a file in its Application Support folder, on the phone only. A playlist
    keeps its name, the date that the listener made it, and its entries in sequence. An entry keeps the feed GUID,
    the track GUID and the data of item 4.
39. **New Playlist** opens a sheet with **Cancel**, the title **New Playlist** and **Create**. The sheet has one field
    **Name**. **Create** is not active while the name is empty.
40. **Add to Playlist…** opens a sheet with **New Playlist**, then each personal playlist. A tap on a playlist adds
    the tracks at its end. **New Playlist** from this sheet makes a playlist that starts with the tracks.
41. A track can be in a playlist more than one time.
42. The page of a personal playlist has the header of ADR 0058 item 31, with the type word **Personal playlist**.
    Its actions are **Play** and **More**.
43. Each row of a personal playlist with two tracks or more has a drag handle at its left side (musicindex ADR 0080
    R-LIST-2). A drag of the handle moves the track. VoiceOver has the actions
    **Move Up** and **Move Down** on each row.
44. **Play** makes the personal playlist the context. An entry that does not resolve shows gray and cannot play.

### The More sheet

45. **More** is on a release page, a playlist page, a personal playlist page and a track row. On a page, it opens the
    system menu of musicindex ADR 0166 R-PAGEHEADER-1 item 3, with one glyph on each row. That item owns the
    sequence. The page of a private release adds **Copy RSS URL** (ADR 0045 item 18) to that menu. The glyph of **Stop
    Downloads** is `stop.fill` (musicindex ADR 0166 open point 7). **Add to Library** and **Follow** have the same plus
    until the operator closes musicindex ADR 0166 open point 8. The two are choices of the Rainbrook session, open for
    the operator. On a track row, **More** opens a sheet with the name of the item. The state icon of a release row or a
    track row opens the same sheet at the row (item 15).
    The sheet has these actions, in this sequence:
    1. **Play Next** and **Add to Queue**. For a list, they take each track that can play, in the list sequence.
    2. **Add to Playlist…**.
    3. On a release, a track of a release and a track of a public playlist: the Library actions that apply, from
       **Add to Library**, **Download**, **Remove Download** and **Remove from Library**. A track of a public
       playlist uses the release track that it names.
    4. On a personal playlist page: **Delete Playlist**. On a track of a personal playlist: **Remove from
       Playlist**.
    5. **Cancel**.
46. A red action is **Remove from Library**, **Delete Playlist** or **Remove from Playlist**.

### The messages

47. **Remove Download**, **Remove from Library**, **Remove from Playlist** and **Delete Playlist** show the undo
    pill of ADR 0058 item 59. **Add to Library**, **Download**, **Add to Playlist…**, **Play Next** and **Add to
    Queue** show the addition pill for more than one item (musicindex ADR 0174 R-NOTICE-6). For one item, **Play Next**
    and **Add to Queue** show the short pill, and the other three show no message. musicindex-lib gives each text.
    **New Playlist** with no tracks and a move show no message.
48. A pill gives the title of one item, or the count for more than one. **Remove from Library** counts the tracks,
    the releases or the artists of the action. **Remove Download** counts its tracks, or names its release.
    **Remove from Playlist** counts the tracks. An addition pill counts the items that the action added.
49. **Undo** gives back the state before the change. **Undo** of **Delete Playlist** also opens the page again.
    **Undo** of an addition takes back only what the action added (musicindex ADR 0174 R-NOTICE-6 items 7 to 9).

### The item rows

50. The content of a release row and a track row is 56 points high, as one constant (`ItemRow.height`). The list
    adds its system margins. A larger text size makes a row taller. Each row is taller than a row of HitIt, because
    a phone row gets a tap. musicindex ADR 0045 R-SYSTEM-1 lets each app keep its own dimensions.
51. A track row shows, in this sequence: the number where the list has one, the artwork, the title, the lines below
    the title, and the state icon of item 15. Each track row has this content: in the Library, on a release page, on a
    public or personal playlist page and in Search. A row of the queue sheet shows no state icon (musicindex ADR 0171
    R-QUEUELOOK-1).
    - musicindex-lib gives the lines and their parts, and the app draws them (musicindex ADR 0180 R-ROWTEXT-1 to
      R-ROWTEXT-4). The duration is a part of a line. No list has a duration column.
    - A line with a duration or a date wraps, so that its last part stays in view. Each other line has one text line.
      musicindex ADR 0141 gives the title and the number of a track row.
    - An episode row of the Library, of a show page and of Search has the layout of musicindex ADR 0178 R-EPISODEROW-2:
      the cover of 54 points, no number, and the title on a maximum of two lines. The crate gives its listening state.
      No store of plays exists, so each episode is Not started (R-LISTEN-4 item 7).

    At a default text size, the **Follow** control of a row is its symbol only, in a circle of 44 points at the right
    of the row. musicindex ADR 0179 R-FOLLOW-1 gives the symbols: a person with a plus, or a filled person. The accessibility label of
    the control is **Follow** or **Following**, and its value is the name.

    At an accessibility text size (`DynamicTypeSize.isAccessibilitySize`), these rules replace the line limits:
    - The title and the lines below it use as much space as they need. A line keeps its dot.
    - The count of a partly downloaded release is below the lines.
    - The artwork stays at the left. The state icon and the controls after it stay at the right.
    - The row is as tall as its text needs.
    - The button **Follow** of a row is below the row content, on its own line, with its text on one line. It starts
      at the left edge of the row text. If it does not fit there, it starts at the left edge of the row. It stays a
      separate control from the link, and its height is 44 points or more. The row separator starts at the row text.

    This exception applies to each row of `LibraryItemLabel`, also a release row and an artist row. It also binds
    Rainbrook for Android, at the text sizes that Android uses for the same purpose. Android cites this item and
    keeps its own dimensions (musicindex ADR 0045 R-SYSTEM-1).
52. A release row has the content of item 51 with no number. It shows the state icon of its
    release. This applies in the Library, in Search, on an artist page, on a curator page and
    in the Library segment **New** (musicindex ADR 0155 R-NEW-4).
    - In the Library, a release in rows has ⋯ at the end and no arrow. ⋯ opens **More**, because the empty slot of
      item 15 has no tap. A release in tiles has no ⋯. A long press on the tile gives **More**.
53. A row has one label view, `LibraryItemLabel`. A wrapper adds the tap action, the selection circle, **More** and
    **Follow**. A screen does not draw the artwork, the icons or the lines of a row itself.

### A release page with no answer of the index

54. While the index gives no answer, the page of a public release or a public show in the Library shows its stored
    tracks as its rows. A tap on a row plays the page from that track.
    - The header and the footer show the stored values of the release: the cover, the title, the explicit mark, the
      artist, the type with the year, the date, and the count with the total time. The crate gives the texts. The
      artist line has no link. A value that the Library does not hold does not show, for example the description.
    - `pageActions` gets `canPlay` from the stored tracks. Thus Play, Shuffle and ⋯ have the actions that the crate
      gives for these tracks (musicindex ADR 0166 R-PAGEHEADER-3), and the app adds no rule.
    - An action on these rows uses the stored tracks and reads no page from the index.
    - The answer of the index replaces the stored rows and ends a selection.

## Alternatives Considered

### The follows stay the Library

The listener could not keep a release or a track, and could not play without the network. The operator accepted the
mockups with a Library of items.

### The Library and the playlists in an account

The app has no account (ADR 0057 §Follows item 2). A store on the phone is the same as the follows.

### A tap on a Library track plays its release

The mockup did this. The listener sees the **Tracks** list, so the next track of that list is what the listener
expects. Apple Music plays its Songs list in the same way.

### The drag handle at the right side

The mockup put it at the right side, as the iOS edit mode does. Item 43 puts the handle at the left side, as musicindex
ADR 0080 R-LIST-2 does. Only the queue screen has it at the right side (musicindex ADR 0171).

## Consequences

- The app keeps API data on the phone for the first time, except the follows. A title or an artwork URL can become
  old. The page of an item reads the API again when it opens.
- Downloaded audio uses storage on the phone. This record has no storage screen.
- **Recently Added** is not a sort. The mockups do not have it.

## Open Points

- The shown words of this record need a glossary row before they ship (musicindex ADR 0087 R-WORD-13). The words
  with no row on 2026-12-05 are **Download**, **Downloaded**, **Downloading**, **Download failed**, **Partly
  downloaded**, **Remove Download**, **Add to Library**, **Remove from Library**, **In Library**, **Download what
  you add**, **Public**, **Personal**, **Personal playlist**, **New Playlist**, **Add to Playlist…**, **Remove from
  Playlist**, **Delete Playlist**, **Select**, **Select all**, **Move Up**, **Move Down** and **Other playlists**. The
  orchestrator session asks the website session.
- Operator choice, selected by Rainbrook, 2026-12-05: **Artists** also shows each followed artist (item 5).
  ADR 0037 §Follows item 6 shows the followed artists in the Library, and without this a followed artist has no list.
- Operator choice, selected by Rainbrook, 2026-12-05: the Library and the personal playlists stay on the phone, as
  the follows (ADR 0057 §Follows item 2).
- Operator choice, selected by Rainbrook, 2026-12-05: the download rules of items 26 to 30 and 33. The mockup has a
  download that never fails.
- Operator choice, selected by Rainbrook, 2026-12-05: the drag handle is at the left side (item 43).
- Operator choice, selected by Rainbrook, 2026-12-05: a tap on a Library track plays the **Tracks** list (item 7).
- Operator choice, selected by Rainbrook, 2026-12-05: a track of a public playlist gets the Library actions in the
  **More** sheet (item 45). The mockup gives them only in the selection bar.
- Operator choice, selected by Rainbrook, 2026-12-05: the message "1 track play next" of the mockup becomes
  "NAME plays next." (item 47).
- Orchestrator choice, 2026-12-06, open for the operator: **Queue** shows no sort menu and no view icons (item 35).
  The queue has its own sequence, so a sort does not apply.
- Orchestrator choice, 2026-12-06, open for the operator: the tab opens on **Public**, as before (item 35). The app
  does not keep the last segment.
- Orchestrator choice, 2026-12-11, open for the operator: at an accessibility text size, **Follow** is below the row
  content (item 51). It applies the operator choice of the same day: legibility comes before row height.

## Acceptance Criteria

### Mechanical

- A Core test: the Library store adds a release and a track, removes one track of a release (item 3), and keeps the
  items after a new start.
- A Core test: the Library model gives the segments of item 1, and the sorts and views of item 10 with the defaults.
- `LibraryArtistsTests`: the Library model gives the one list of item 5, and each row keeps its dot (item 13).
- A Core test: **A to Z** puts "Harbor Session 2" before "Harbor Session 10". **Z to A** gives the letters Z to A,
  then "#".
- A Core test: the selection model gives the four icons of item 19, with the active state for each mix of Library
  states. A Library list has no **Add to Library** icon. A personal playlist gives **Remove from Playlist**.
- The case files `api/cases/download/queue-cases.json`, `model-cases.json` and `playback-cases.json` of
  musicindex-lib: the download queue starts at most three downloads, never two of one release, and tries a failed
  download three times. A fourth failure gives **Download failed**. The player source of a track with a file is the
  file, and else the audio URL.
- `DownloadStoreTests`: the store reads the `queue.json` and `pending-deletions.json` of an iPhone and writes them
  again with no loss.
- A Core test: the personal playlist store makes, renames, moves an entry and deletes a playlist, and each **Undo**
  gives back the state before.
- A Core test: the **More** sheet model gives the actions of item 45 for each item kind.
- `LibraryListsTests`: with no follows, the model of **Public** gives the public playlists. The follows come before
  the public playlists (item 36).
- `ItemRowTests`: the row height is one constant of 56 points, and only `LibraryItemLabel` draws the artwork, the
  state icon and the lines of a row (items 50 and 53). The title and the lines have no line limit at an
  accessibility text size (item 51). The two rows with the button **Follow** use one layout, `FollowableRow`
  (item 51).
- `ItemRowTests`: the state icon has one frame with a tap and with no tap, and the count is at the left of the ring
  (item 15). The arrow of a link row uses the width of **More**. `NumberColumn` gives the track numbers of a list the width of two digits
  or more (musicindex ADR 0141 mechanical check 1). `RowLineTextTests`: each part of a line gives its visible text and
  its spoken text (item 51). The gate runs on Linux with no SwiftUI, so no test measures the layout.
  An agent measures the icon positions in simulator screenshots ([report](../reviews/2026-12-11-icon-column.md)).
- `ItemRowTests`: a row with no **More** sheet of its screen opens its own sheet from the state icon (items 15 and
  45). **Undo** of a removed download keeps its files until the undo ends (items 33 and 49).
- `LibraryItemStateTests`: each of the seven states of item 15 gives its symbol. The case file
  `api/cases/download/item-state-cases.json` of musicindex-lib gives the color role, the tap and the word of each
  state. An item in the Library with a file gives **Downloaded**. A release follows the sequence of item 15.
- `TrackSectionTests`: the stored tracks of a release with no answer of the index give rows that play, and ⋯ has
  **Add to Queue** (item 54). The stored release gives the artist line, the metadata line and the footer.
- `LibraryAddTargetTests`: an add from a row with track data makes no request. An add from a row with no track
  data reads the feed and gives the Library item.
- `PlaylistsSegmentTests`: the segments of item 35 in their sequence, the tab opens on **Public**, and **Queue** has
  no list for the sort menu and the view icons (item 35).
- A search of the app target for `isExcludedFromBackup` finds the download folder.
- `scripts/check.sh` passes.

### Visual

A person must examine these items on an iPhone. Report each item as open until a person completes that check.

- Library shows **Artists**, **Releases** and **Tracks**, with the list menu in the title row.
- **Artists** shows no group heading. Each artist row and tile shows the artist dot, and an inferred artist shows a
  hollow dot.
- On a release page, **Select**, then **Select all**, then **Download**: each row shows **Queued** or **Downloading**, then
  **Downloaded**. In flight mode, a downloaded track plays.
- **Remove Download**, then **Undo**: the tracks stay downloaded.
- Playlists › Personal › **New Playlist** makes a playlist. **Add to Playlist…** on a track adds it. A drag of the
  handle moves a track.
- The selection bar keeps its size when the selection changes.
- With no follows, Playlists › **Public** shows public playlists and no text that sends the listener to Search.
- On each screen of item 51, a track row shows the artwork and the icons in the same position. A
  release row shows the artwork and the state icon in the same position. A row shows one state icon.
- At the first and at the largest accessibility text size, in Light and in Dark, each row of item 51 shows its
  complete title and lines. At a usual text size, no row cuts a duration or a date.
- At the same two sizes, the button **Follow** of a Search row and of a curator row is below the text. **Follow** and
  **Following** each show on one line.
- At the default text size, the **Follow** control of a Search row is the symbol in a circle, and the name of the row
  shows in full when it fits next to the control.
- A list with an item in each state of item 15 shows the icons, the colors and the taps of musicindex ADR 0179
  R-LIBRARY-2. A tap on the plus of a Search row adds the item, and the row then shows the sign of **In Library**. A saved
  row with no download in the tab **Library** shows no icon.
- A tap on a **Downloading** icon stops the download. A tap on a **Download failed** icon starts it again. The ring
  of **Downloading** fills with the progress and does not turn.
- Playlists › **Queue** shows the current item and the section **Queue**, with no sort menu and no view icons. A drag in
  the section **Queue** moves an item.
