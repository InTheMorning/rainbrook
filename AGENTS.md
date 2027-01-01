# rainbrook Agent Guidelines

## The Project

Rainbrook is an iPhone app in Swift. It plays an Icecast or HLS radio station. It shows the track from a
MusicIndex relay or from the ICY title. It pays boosts through a Nostr Wallet Connect wallet. Only the operator uses
the app.

The app is also the base and the example for a client app of the suite. Write code for reuse in
`Rainbrook/Core/`. The `project-baseline` skill, section "Rainbrook Is The Example Client App", owns this rule.

The app name is Rainbrook, with the bundle ID `org.musicindex.rainbrook` (ADR 0029, ADR 0052). Records with a date before
2026-11-25 use the name CitizenRadio. ADR 0029 Decision 7 gives the meaning of that name in them.

`README.md` gives the install steps. `docs/architecture/overview.md` gives the data flow and the components.

## The Present Work

- `docs/adr/README.md` is the index of the current decisions of this app. `docs/archive/adr/` holds the superseded
  decisions.
- The app reads relay events, curiohoster Socket.IO events and ICY titles (`Rainbrook/Core/RelayClientRunner.swift`,
  `Rainbrook/IcyMetadataReader.swift`). The crate `musicindex-relay-client` decodes the relay events, the display
  states and the live value, and gives the display delay. The crate `musicindex-stream` parses the ICY text and the
  segment frame, selects the display state and the lines (`IcySync`), gives the station identity, and reads the HLS
  playlists and the HLS window. The app calls the two crates through `MusicIndexFFI` (musicindex ADR 0117). The
  date text of the lines (`Rainbrook/Core/TrackDateText.swift`) and the stream quality stay in the app. The app
  reads a private feed through the parse function of the crate (ADR 0045). It reads no file tags.
- ADR 0007 and ADR 0058 §The player screen have open visual acceptance criteria.
- ADR 0041 to ADR 0044, ADR 0058 and the [mockup build plan](docs/plans/mockup-build-phase-plan.md) give the screens of the
  mockups that the operator accepted on 2026-12-05. Each phase of the plan is done:
  - The keyboard of ADR 0043, Settings in four screens and the stations in the Live tab.
  - The Library and Playlists tabs, the selection with **More**, the downloads, the personal playlists and Search.
  - The page header, the player with the info menu, and the boost sheet.
  - **Curators you follow** shows the role label, the count and the date of each followed curator
    ([mockup task 022](docs/tasks/mockup-task-022-curator-rows.md)). **Public playlists** shows the public playlists
    of the index, also when the listener follows nothing (ADR 0044 item 36).
  - Each release row and track row uses `LibraryItemLabel`, 56 points high (`ItemRow.height`). A track row shows the
    artwork, the one state icon of musicindex ADR 0179 and the lines of musicindex-lib (musicindex ADR 0180) on each
    screen. At an accessibility text size, the text wraps and the row is taller (ADR 0044 items 15 and 50 to 53).
  - The Library button of a release page or a show page can add or remove the release (musicindex ADR 0179 R-LIBRARY-7).
    It can also remove the downloads. Each removal has **Undo**.
  - **Artists** of the Library shows one list with no group. Each row has the artist dot, and a release shows
    under each of its artist pages (ADR 0044 items 5 and 13).
  - The visual checks of the plan are open ([device checks](docs/runbooks/iphone-setup.md#device-checks)).
- ADR 0045 (a private feed in the Library) is accepted. It applies musicindex ADR 0124 to the Library. Its code is
  complete. Its visual checks are open.
- ADR 0046 (design B) is accepted. It gives the tabs **Live**, **Library**, **Settings** and **Search**, the
  six Library segments of musicindex ADR 0151 and ADR 0155 (**New**, **Artists**, **Releases**, **Tracks**,
  **Playlists**, **Podcasts**, [task](docs/tasks/library-podcasts-task-001-podcast-segment.md),
  [New task](docs/tasks/new-segment-task-001-library-new.md)), one list menu, the row
  **Add Private Feed…** and the Library matches first in Search. Its code comes in packets. Packet 1 gives the four tabs, the
  Library segments, the three sections of **Playlists** and the personal playlist marks
  ([task](docs/tasks/design-b-task-001-tabs-and-library-segments.md)). Packet 2 gives the menu, the **Show**
  filter of **Releases** and the row ([task](docs/tasks/design-b-task-002-sort-and-view-menu.md)). The agent checks
  of packets 1 and 2 are done, and their human visual checks are open
  ([review 1](docs/reviews/2026-12-09-design-b-packet-1.md), [review 2](docs/reviews/2026-12-09-design-b-packet-2.md)). Packet 3 gives the Library matches of Search from musicindex-lib
  ([task](docs/tasks/design-b-task-003-library-matches-in-search.md)). Its agent checks used recorded Index
  answers, which give the same result each time. The check with a live network and the human visual checks
  are open ([review 3](docs/reviews/2026-12-09-design-b-packet-3.md)).
- ADR 0050 (the browse tabs of Search) is accepted. It also applies to Rainbrook for Android. The iPhone
  has the browse tabs **Releases**, **Artists**, **Tracks**, **Podcasts** and **Backstage**, in the sequence of
  `browse_tabs()` of musicindex-lib (musicindex ADR 0158 R-AGREED-3 item 7). **Tracks** shows only when the node
  states the capability `recent_tracks`. **Backstage** and the search scope **Backstage** hold each publisher feed
  with an agreed role that is not artist. The crate gives the list, the scopes and their words (R-AGREED-3 items 1
  and 6). **Podcasts** lists the shows, and a node with no group `podcast`
  gives a note (musicindex ADR 0149 R-PODSEARCH-4). A queue item and a Library record keep the medium group of
  their feed, and a podcast record opens its page in the group podcast (musicindex ADR 0149 R-PODSEARCH-5). Each
  Library add target has its group, and the binding gives the page opens of the add (musicindex ADR 0117
  R-CORE-1). The checks of the operator are open
  ([review 1](docs/reviews/2026-12-10-browse-tabs.md), [review 2](docs/reviews/2026-12-11-tracks-tab.md),
  [review 3](docs/reviews/2026-12-11-shared-browse-logic.md)).
- Each list has one list menu from musicindex-lib, and `CrateListMenu` draws it (musicindex ADR 0181,
  [task](docs/tasks/list-menu-task-001-one-list-menu.md)): the Library, Search, the sections of an artist page and a
  Backstage page, a group of singles, a show page and **Queue**. A dot shows an active filter. The phone keeps one
  selection for each kind of list. The visual checks of the operator are open.
- The browse tab **Releases** has the kind row, and with **Newest** it shows the singles of one artist as one group with its own page.
  Artist pages and Backstage pages have the sections **Albums and EPs** and **Singles** (musicindex ADR 0169 R-SINGLES-4
  to R-SINGLES-6, [task](docs/tasks/singles-task-001-kind-row-groups-and-sections.md)). The crate gives the groups, the
  sections and the texts. The visual checks of the operator are open.
- ADR 0058 items 75 to 95 (the Live tab has three segments and stations from a feed) apply musicindex ADR 0140.
  The crate `musicindex-api` holds the segments and the station rules. Swift keeps only the storage, the player and
  the words. The Live tab shows the three segments, **Add** and the stations from a feed. **Music** and **Podcasts**
  use the same row layout with icons and a link to the feed page (musicindex ADR 0140 R-LIVETAB-5,
  [task](docs/tasks/live-look-task-004-music-rows.md)).
  A station row has a cover, a state line and only the more button
  (R-STATION-5, [task](docs/tasks/live-look-task-002-station-rows.md)). While the list shows, the crate reads the feeds
  of the stations each 60 s (R-STATION-2). The show page and the release page have
  a bell when the feed has a live item (musicindex ADR 0172 R-PUSH-11 item 11). They show the live item in a live row
  with its own button (musicindex ADR 0140 R-LIVEROW-1, [task](docs/tasks/live-look-task-003-live-row.md)). The visual
  checks on an iPhone are open. The word **Off air** and the orchestrator choices of musicindex ADR 0140
  are open for the operator.
- The player shows the video of a source with a picture, in the cover square and in full screen (ADR 0058 items 97 to
  100 and item 110, musicindex ADR 0165 R-VIDEO-1 to R-VIDEO-4). A turn to landscape or a tap opens the full screen,
  and a touch shows its controls. The seek row keeps its height for each source (ADR 0035 §The player screen item 4). The
  visual checks on an iPhone are open. The source line below the artist opens the
  menu with the formats, the versions and the quality (ADR 0058 items 111 to 116 and item 124, R-SELECT-1 to
  R-SELECT-7). A typed station keeps the stream and the quality that the listener selected (ADR 0054 items 19 to 24).
  Before a release, a person must check a video stream with a separate audio playlist on an iPhone (ADR 0020 §Visual).
- A release page, an artist page with a publisher feed, a show page and a track page have the Information button. A track
  row has the entry **Information**. The crate gives the sheet with **Links**, **Payments** and **Credits** (ADR 0058
  items 118 to 123, musicindex ADR 0167). The visual checks on an iPhone are open.
- ADR 0047 (Boosts) is accepted. It supersedes ADR 0036 and keeps its section names. It adds the auto-boost heart of
  design B (§The signals). The player screen shows the heart of an on-demand play
  ([task](docs/tasks/design-b-task-004-auto-boost-heart.md)). The heart of a station
  candidate and of a live item candidate also fills and shows the amount. With no candidate, the heart has no fill and
  no amount.
- The boost record of a song names the song feed in `podcast` and the song and the show in `episode` (musicindex
  ADR 0146, ADR 0023 §The boost record). The show comes from the live item, the last show payload, then the station
  that plays, not from a station that is only selected. `BoostShowState` keeps the show payload title, and the
  title and RSS URL of each payload feed. The checks in Alby and Helipad of ADR 0146 §Visual are open.
- With no wallet, the heart of ADR 0047 and the mini player **Boost** button are gray, and a tap opens the wallet
  page ([task](docs/tasks/boost-no-wallet-task-001-open-wallet.md)). The agent visual checks of the heart are done
  ([packet 4 review](docs/reviews/2026-12-09-design-b-packet-4.md)). The pulse and a real send are open, because the
  simulator cannot connect a wallet.
- A `nostr+walletconnect` link connects a wallet after a question (ADR 0007 §Connection link). The check with a real
  sub-wallet on an iPhone is open.
- The visual checks of ADR 0052 are open. The bundle ID `org.musicindex.rainbrook` installs as a new app, and the
  operator enters the wallet connection and the stations again.
- ADR 0053 (a pause limit of 300 s and an offline drop limit of 300 s, with a chime limit of 30 s) is accepted.
  The lib model `PlaybackLimits` gives the limits and the stall budget of ADR 0021. `PlaybackLimitsDriver` connects
  it to `RadioPlayer`. The visual checks are open.
- The visual checks of ADR 0029 are open. The committed App Intents metadata comes from the x86sim xcodebuild and
  has no `AudioStarting` system protocol and no `root.ssu.yaml` (ADR 0003 §Consequences). On an iPhone, "Play
  Rainbrook" and "Stop Rainbrook" work, also from a locked phone and with the Siri phrases. On x86sim, a Shortcuts
  run of the two intents fails ([task](docs/tasks/x86sim-task-001-simulator-build.md)).
- `~/build/musicindex/docs/glossary.md` has each word that the app shows, as a row or in its section "Shown Words
  With No Row". The app shows "track" for each item that plays, because the relay event gives no medium (musicindex ADR 0087 R-WORD-11
  item 5).
- With an ICY text, the app selects a display state by its `songLine` when the state has one (ADR 0024). Thus the
  app shows each chapter song of an episode file. Each chapter song that plays to its end gets its own auto-boost
  candidate (ADR 0024 §The chapter change). ADR 0024 has one open point about the switch back in an episode file.
- An HLS stream has no ICY `StreamTitle`. The app makes the ICY text from the ID3 artist and title of each tag
  (ADR 0025). When that text gives no match, the app tries the ID3 title alone (ADR 0027). The visual check on HLS
  is open.
- On HLS, a `musicindex.hls/2` segment frame with a play ID releases the held display state with the same `playId`
  (ADR 0030). The station does not write the frame on 2026-11-26, because the publisher and the relay must deploy
  their changes first. The visual checks of ADR 0030 are open.
- The dead block title is a station setting, and a payable payload has the title "artist - title" (publisher
  ADR 0029). The reserved `.invalid` host excludes the dead block. The title pairing compares only the key of the
  relay track, never its title alone (ADR 0026).
- The dead block payload gives the station title and image. The default lines, and the lines of a track whose value
  block ended, take the station identity. With no identity title, the title is the station name (ADR 0058 item 39).
  **Boost** is gray while the value block ended. After the first ICY text, a value end waits for the display delay,
  because the stream title does not change at a jingle. The screen shows the track
  image or else the station image (ADR 0028). The playback log records the size and the times of each
  artwork download. The visual checks of ADR 0028 are open.
- ADR 0031 puts the publication date of an episode below the title of its show. It adds a **Support links** button between
  AirPlay and a larger **Boost** button. `TrackActions` gives the states of the two buttons from one display state.
  The operator completed the visual checks of ADR 0031 on an iPhone on 2026-11-26.
- An address of the form `/event?event_id=ID` can name a musicindex relay or curiohoster. The app reads the relay
  display route first, and an answer that is not JSON selects Socket.IO (ADR 0032). The visual checks of ADR 0032
  are open.
- The crate gives the live values of an item in order, and `LiveValueRotation` changes to the next value after three
  failed connections in a row. A document with no event and a relay stop with 404 or 409 change it at once, and the
  crate gives the wait before the next read. An address of the form `Server` uses the Socket.IO client (musicindex
  ADR 0150 R-LIVEORDER-1 and R-LIVEORDER-2).
- A track, a station and a live item try each source of the record candidates in the sequence of the crate with
  `SourceTrial` (musicindex ADR 0150 R-SOURCEORDER-2, ADR 0054 §The source sequence). Each source has 15 seconds
  for the first audio. When the stall budget or the drop limit ends after the first audio, the next source plays.
  `TrackSources.playableTypes` is the list of types that the app plays, and `filter_candidates` of the crate
  removes the other candidates. A download gets each next source from the download queue of the crate.
- A Socket.IO state shows when it arrives, with no ICY hold, because curiohoster sends each payload after a delay
  (ADR 0038). Each state gives a song key to the auto-boost trigger. The listener selects the block types that get
  an auto-boost. musicindex commit `2a69043` gives the glossary rows of these switches. The visual checks of ADR 0038 are open.
- The app downloads the artwork of each relay display state when the state arrives, because the relay can remove
  the image before the audio gets to the state (ADR 0033). The loader runs one download for each image. The visual
  checks of ADR 0033 are open.
- `ArtworkLoader` gives each cover of the lists, the pages, the glow and the player (ADR 0049). Each item gives a
  `Cover` with its source: index, private feed or relay. `CoverStore` keeps the downloaded covers in a disk cache of
  200 MB, but not the relay images. A cover with the source index loads as a small copy from the image cache of the
  node, else as the original (musicindex ADR 0161 R-COVER-11, ADR 0049 §The copies). A list or a grid loads the copies
  of its next 10 rows early (ADR 0049 §The early load). The human visual checks of ADR 0049 are open.
- A view shows a cover from the memory cache in its first frame. An animated cover moves in the player, the page
  header and the visible rows, but not with Reduce Motion or Low Power Mode. A heavy animated cover with a still
  copy moves only in the player (ADR 0055 item 15). The human visual checks of ADR 0055 are open.
- The index base comes from the node address of Settings (musicindex ADR 0157, ADR 0056). No source file in
  `Rainbrook/` holds a fixed service host; `scripts/check.sh` has the guard. The default node comes from
  `default_node()` of musicindex-lib. The human visual checks of ADR 0056 are open.
- ADR 0034 (the playback queue) and ADR 0035 (transport, seek and the HLS window) are accepted. Core has the models of the browser and
  queue plan: `MusicIndexClient`, the follows (`Follows.swift`), the context of an album and a
  playlist (`BrowserContext`), the Live tab runner (`LiveTab`), the overrides (`BoostOverrides`) and the auto-boost
  line (`AutoBoostLine`).
- The app opens on the tabs **Live**, **Library**, **Settings** and **Search** (`RootView`, ADR 0058 item 1). **Search** finds
  artists, releases, tracks, playlists and curators, and opens their pages. A page has **Follow**, and a release page
  or a playlist page starts the queue (app task 003). The player opens the queue screen, and the Playback screen of Settings has
  **At end of queue** (ADR 0034 §The end of the queue). **Live** shows the live items of the follows, and a tap
  plays a live item on the station path. A `musicindex` live value gives the URLs of its document (ADR 0032 items 13
  to 15). **Live** also has the **Stations** section (ADR 0058 items 5 to 10). **Library** has the segments **Artists**, **Releases** and **Tracks**, with the sort
  and the view of each list (ADR 0044). The list menu of a Library list and ⋯ of a page have **Select**, which shows the
  selection bar. A release page, a playlist page and each track row have **More**. A removal, and an addition of more
  than one item, show one pill with **Undo**. **Play Next** and **Add to Queue** for one track show a short pill (ADR
  0058 items 59 to 65, musicindex ADR 0174). The visual checks of musicindex ADR 0174 are open. **Download** keeps the
  audio files on the phone, and a track with a file plays from it
  ([mockup task 009](docs/tasks/mockup-task-009-download-views.md) §Operator choices). **Playlists** shows the followed
  curators and playlists. A track row has **Play Next** and **Add to Queue**, Search has the type **Live**, and the
  page of a followed artist shows its live items (app task 008). The visual checks of app task 003, app task 004, app
  task 005 and app task 008 are open. While a station is selected, a live item plays or the queue has a current item,
  a mini player shows above the tab bar and opens the player in a sheet. The visual checks of app task 001 are open.
- `RadioPlayer` plays a queue of on-demand tracks with one `AVQueuePlayer` and keeps the queue in `queue.json`. Near the
  end of a track, it preloads the next track (ADR 0034 §The preload of the next item). The check of the preload on a
  phone is open. A track
  has Previous, Next and a seek bar on the player screen and on the lock screen (app task 002). A pull up from the bar
  of the player screen opens a lens of 30 s (musicindex ADR 0176 R-SEEKZOOM-1). The bar and the lens show the
  colors of a downloaded track and of the loaded parts of a streamed track. `MoodbarCalculation` calls the crate
  function, and `MoodbarRecords` keeps the records. A streamed track plays from `AudioCache` through a local HTTP server
  (ADR 0034 §The audio cache). A download uses the cached parts. The human visual checks of items 3 and 4 of that record
  are open. The setting **Seek bar** selects **Plain**, the default, or **Colors** (ADR 0035 §The seek of an on-demand
  item). **Plain** calculates no colors. `LiveDot` shows the live dot of `tokens.json`, and
  `scripts/check.sh` compares the copy of that file with musicindex-assets (app task 006). The visual checks of the
  two tasks are open.
- The Play button of a page has the actions **Play**, **Play Next** and **Add to Queue**, and a setting selects the
  action of the tap (ADR 0034 §The Play button of a page). **Shuffle** is on each page with a Play button and on the
  queue screen (ADR 0034 §Shuffle on a page and §Shuffle on the queue screen). A bar on the queue screen has **Random
  Album**, **More from…** and **History**, which opens a sheet. A gray tool accepts a tap and shows its reason (ADR 0034
  §The tool bar of the queue screen). The human visual checks of these sections are open.
- A tap on a row of the queue screen plays that row, and a row of **Next from: TITLE** and **History** has the actions
  of a track row (musicindex ADR 0170). A row shows no state icon and no duration, and **Select** in the list menu of
  **Queue** starts a Select mode with batch actions (musicindex ADR 0171). The human visual checks of the two records
  are open.
- The title of the top bar and each text line of the player open their pages, and an episode has a third line with the
  title of its show (musicindex ADR 0173 and ADR 0019). `QueueContextPage` names a page of a queue context that only the
  app can open. The human visual checks are open.
- Each episode row of a show page, of **Library** and of Search has the three lines of musicindex ADR 0178
  R-EPISODEROW-2. The store of plays does not exist, so no row shows a listening state. The human visual check is open.
- The AppIcon `icon.png` is a copy of `brand/rainbrook-icon-square-1024.png` of musicindex-assets. `scripts/check.sh`
  runs `check.py compare` on `Rainbrook/` and on the tokens copy (musicindex ADR 0147 R-ASSETS-4). A new icon meaning
  in the app goes into `icons/map.json` of musicindex-assets in the same change (R-ASSETS-3 item 6). Send the meaning
  and its SF Symbol name to the orchestrator session, because the website session keeps the map.
- The Auto-boost screen has the station switches of ADR 0047 §Where auto-boost applies, **Episodes without songs**,
  **Once per song each day** and the section **Overrides**. The crate function `boostOnDemandPermitted` gives the
  permission of an on-demand item. Each known song of a public episode gets its own auto-boost and is the target of a
  manual boost (ADR 0047 §The value of an on-demand item). An episode with an unknown songs state gets no auto-boost
  of the episode. A queue track gets an auto-boost at its boost moment with the value of the track (ADR 0047 §Auto-boost
  of an on-demand item). The player heart shows the auto-boost (ADR 0047 §The signals), and a release page has
  **Auto-boost** for an override (app task 007). The visual checks are open.
- [The browser and queue plan](docs/plans/browser-and-queue-phase-plan.md) is implemented. Its visual checks are open
  ([device checks](docs/runbooks/iphone-setup.md#device-checks)).
- An episode with songs has **Previous** and **Next** for its songs, and the player, the mini player and Now Playing show
  the song that plays (ADR 0035 §The songs of an episode). An episode with no known songs has **Back 15 s** and
  **Forward 30 s** (§The sources). A button below the seek bar opens the song list, and
  the seek bar has a mark at each song ([task](docs/tasks/episode-songs-task-003-song-list.md)). The visual checks are
  open.
- An HLS station has **Pause**, **Back 15 s**, the seek bar, **Go live** and the distance line (ADR 0035 §The HLS
  window). Its lock screen commands follow ADR 0035 §The lock screen. The visual checks are open
  ([device checks](docs/runbooks/iphone-setup.md#device-checks)). ADR 0057 (the musicindex browser) is accepted. It
  has code for the tabs, Search, the pages and the follows. Stophammer ADR 0120 gives the stream of a live item. musicindex commits `78d20a0` and `1ff7d96` give a glossary decision for each of their shown
  words (musicindex ADR 0087 R-WORD-13).
- `BoostSplit` gets each boost part in millisats from `musicindex-value` through the binding `MusicIndexFFI`
  (musicindex ADR 0114, ADR 0117 R-CORE-8). A keysend part pays millisats, and a lightning address part pays full
  sats (ADR 0047 §The split). The wallet pays each routing fee on top of the parts,
  and the boost sheet shows an estimate (ADR 0047 §The routing fee). Its visual checks are open.
- The manual **Boost** button follows the audio that the listener hears. A dead block payload from the relay stops it
  only after the display delay (ADR 0047 §Manual boost). The phone check of that delay on HLS is open
  ([device checks](docs/runbooks/iphone-setup.md#device-checks)).
- The last row of Settings shows the version line of musicindex ADR 0083 R-VERSION-4. The SwiftPM plugin
  `BuildValuesPlugin` gives the git revision and the build time in the xtool build and in the Xcode build. The
  visual check is open
  ([task](docs/tasks/musicindex-adr-0083-task-001-version-line.md)).
- The Settings root has ten rows in five groups, and each row has an icon tile (ADR 0058 item 12). The visual check
  is open.
- The Settings root starts with the row **Library**, which holds **Auto-download** and **Wi-Fi only** for Music
  and for Podcasts (ADR 0058 items 12 and 22, musicindex ADR 0177, [task](docs/tasks/settings-task-001-library-row.md)). The visual check is open.
- The Settings root has the row **Saved filter** below **Playback**. The row opens the page with the field of
  the saved filter of musicindex ADR 0128 and the toggle **Apply to public playlists** (ADR 0058 §The saved filter,
  [task](docs/tasks/saved-filter-task-002-settings-adr.md)). The human visual checks are open.
- The Settings root has the toggle **Show explicit content** below **Saved filter**. It starts with off, and the crate
  hides the explicit items of the lists and pages (musicindex ADR 0164, ADR 0058 §The explicit items,
  [task](docs/tasks/explicit-task-001-setting-and-pages.md)). With the toggle off, a saved explicit track stays in the
  Library as a gray row. It does not play or download, and a tap gives the reason (R-EXPLICIT-3, `PlayBlocks.swift`).
  An explicit item that shows has a mark, and the ⋯ menus
  have **Report This Content**. A statement for live shows is below the toggle ([task](docs/tasks/explicit-task-002-marks-and-report.md)). The human visual checks are
  open. The lists of Search and Live hide or mark an item only when the node gives its flag, and the live node does not
  give it yet.
- A listener can turn on the "live now" push of a show with a bell in the Live tab, or with the two switches of the
  Settings page **Notifications** (musicindex ADR 0172 R-PUSH-9 and R-PUSH-11,
  [task](docs/tasks/live-push-task-002-bells-and-settings-page.md)). The crate `musicindex-api` holds the choices and the
  registration. `PushModel` runs their effects, and `PushDriver` connects them to iOS. The TestFlight
  build has the `aps-environment` entitlement (ADR 0059 item 5). An `xtool` build has no such entitlement, so iOS gives
  it no device token and it sends no registration. Do the steps of R-PUSH-8 before a build with the entitlement ships.
  The first push on an iPhone, the text for the feeds above the limit of the node, the text after a refused permission,
  and the visual checks are open.
- The Settings root ends with the row **About** after **Diagnostics** (musicindex ADR 0145 R-ABOUT-1). It opens
  **Privacy Policy**, **Support**, **Report a Content Concern** (musicindex ADR 0164 R-EXPLICIT-8), **Source Code**
  and **Licenses**. `scripts/build-musicindex-ffi.sh` writes the
  Licenses list from the notices file of the pinned musicindex-lib and from `cargo tree` of the iOS targets. No boost
  has an **App name** field. Each boost sends "Rainbrook" (R-ABOUT-5). The two web pages are not published, and the
  visual checks are open.

## The Design Rules

- `Rainbrook/Core/` has no SwiftUI, AVFoundation or UIKit import. The host tests run it on Linux. The app files
  that use Apple frameworks are in `Rainbrook/`. ADR 0005 owns the Swift 6 language mode and the check script.
- Client logic that more than one app uses is in the Rust crates of musicindex-lib (musicindex ADR 0117 R-CORE-1).
  New client logic that Rainbrook and Rainbrook for Android will both need starts in musicindex-lib. This applies also
  when one app gets the feature first (R-CORE-1 item 4). The Swift logic that the parity plan names
  (`research_notes/client-apps/android-parity-plan.md` of `~/build/musicindex-research`) moves at its step in that plan.
  Until that step, a defect correction in that logic stays in Swift (R-CORE-9).
  The app calls the crates through the UniFFI binding `musicindex-ffi` (R-CORE-2, R-CORE-3). A subject moves one at a
  time, and the change that moves it deletes the Swift copy (R-CORE-6). The value subject has moved (R-CORE-8).
  The relay events have moved. The crate `musicindex-relay-client` makes no network call and gives a step function.
  `RelayClientRunner` does the requests and the timers (musicindex ADR 0121).
  The queue, the end action, the play count, the playback log, the player screen, the transport and the time text
  have moved (parity step 2). `RadioPlayer` keeps each crate model and publishes its view. The relay display
  session has not moved yet.
- musicindex-lib parses the NWC URI, and it makes and reads each NWC event (musicindex ADR 0123).
  `NWCClient` keeps the relay connection and the time limits (ADR 0007 §Module boundaries).
- The data rules and the text rules of a row of the three apps apply here (musicindex ADR 0180 R-CLIENT-1).
- The search list, the Live tab, the recent feeds, the names of the field list and the node options come from the crate
  `musicindex-api` (musicindex ADR 0125). The crate gives the rows, the sort, the pages, the timers and the load
  state. One generic `ListRunner` runs the effects of each list, and the screens show its view. The other lists of
  `MusicIndexClient` move in the order of ADR 0125 R-VIEW-4.
  A release page header and a Library release get their type word from `releaseTypeWord` of R-CLIENT-2.
  Missing art shows the logo shape in the entity color (R-CLIENT-5).
- `UITests/` has one XCUITest target in its own Xcode project. It runs on Linux through x86sim, and the gate does
  not run it ([runbook](docs/runbooks/ui-tests.md)). The UI test runs `performAccessibilityAudit` on each screen
  that it opens (musicindex ADR 0148 R-UICHECK-5). The gate is a ratchet (R-UICHECK-4): an issue that is not in
  `UITests/RainbrookUITests/AccessibilityAuditBaseline.swift` fails the test, and a fix removes its line
  ([task](docs/tasks/ui-check-task-002-audit-ratchet.md)). The UI test starts the app with fixed test data: one test
  station on a `.invalid` host and an `.invalid` index address ([task](docs/tasks/ui-check-task-003-fixed-test-data.md)).
  It also has releases with a wide cover, a tall cover and no cover. The test examines that each tile of **Releases** keeps
  its column and a square cover ([tile task 001](docs/tasks/tile-task-001-square-cover-box.md)). It also examines
  that the tiles of one row start at the same top in **Releases** and in the browse tab **Podcasts**. Each of the two
  grids has a row with two tile heights for that check. `UITestIndexHTTP`
  gives fixed answers for the search, the two newest shows and the page of one test show and one test episode. Each other
  index read fails. With `-RainbrookUITestNoPodcasts`, each podcast path gives 404 and the live items come late. The
  test examines the scope **Podcasts**, its pages, the scope row, the browse tab **Podcasts**, the first view of the
  Live tab and the note of a node with no podcasts (musicindex ADR 0149, musicindex ADR 0140 R-LIVETAB-1).
- `scripts/build-musicindex-ffi.sh` builds the binding and writes `Vendor/musicindex-ffi/`, which git ignores. It
  sets the musicindex-lib revision in one line. SwiftPM links the static library through a binary target with an
  artifact bundle of the type `staticLibrary` and its own module map (musicindex ADR 0117 R-CORE-7). On macOS
  the script makes an XCFramework, and `Package.swift` selects it (ADR 0059). `Rainbrook.xcodeproj` links the binding
  through the package.
- Write no event, effect, device address or message of the push functions in a log (musicindex ADR 0172 R-PUSH-9 item 7).
  The generated Swift types can print their values. The last review of a diff makes this check.
- When the lib pin moves, examine the cryptography. A new, removed or changed encryption algorithm or key length is a
  stop before the release ([runbook](docs/runbooks/app-store/encryption.md), §Stop: A Change Of The Cryptography).
- `.github/workflows/testflight.yml` makes the TestFlight build with Xcode on a runner of GitHub Actions (ADR 0059).
  Only the operator starts it ([runbook](docs/runbooks/app-store/release-signing.md)). `xtool` makes each other build.
- musicindex ADR 0101 R-FEED-5 applies to this app and to each client app that starts from it:
  - Items 2 to 4 do not apply yet, because the crate reads each private feed (ADR 0045) and the app reads no suite
    frames. The app reads only the standard ID3 artist and title of an HLS stream (ADR 0025).
  - When the app starts to read a feed with its own code, it accepts the two namespace URIs of musicindex ADR 0101
    R-FEED-3. It reads `fee` as musicindex ADR 0101 R-FEED-4 item 5 gives.
  - When the app starts to read tags, it reads only the frame names of musicindex ADR 0101 R-TAG-2.
  - The change that adds the read code adds a Swift test for each of these rules that the app uses.
- musicindex ADR 0087 R-WORD-12 item 2 applies to this app and to each client app that starts from it. The app cites
  `~/build/musicindex/docs/glossary.md` for each word that it shows for feed data or value data. The app keeps no word
  list of its own. A new shown word gets a glossary row before it ships (musicindex ADR 0087 R-WORD-13). Ask the
  website session for the row.

## The Working Rules

- Load the `project-baseline` skill before a change. It gives the commit rules and the documentation rules.
- Write prose in Simplified Technical English (`~/.agents/skills/asd-ste100/SKILL.md`).
- The gate is `scripts/check.sh` (ADR 0005). It must pass before a commit. It needs `python3`, `swift`, `xtool` and
  `llvm-nm` on the `PATH`. It runs `scripts/build-musicindex-ffi.sh` first. Thus it also needs a musicindex-lib
  checkout at `../../musicindex-lib` (or in `MUSICINDEX_LIB`) and the iPhone SDK of xtool. It also needs the Rust
  toolchain 1.99.1 with the targets `aarch64-apple-ios` and `aarch64-apple-ios-sim`.
- The gate runs `check_adr_links.py` of the `project-baseline` skill with `--bar-from 0024`. Each new ADR has a
  `- Bar:` line. A new ADR also gets a row in `docs/adr/README.md`.
- Each app text comes from `Rainbrook/Localizable.xcstrings`, in English, in French and in Quebec French
  (`fr-CA`, musicindex ADR 0162). A SwiftUI literal is a key. Each other app text uses `appText` (`Rainbrook/Core/AppText.swift`). After a new or changed
  text, do these steps. The gate fails without them.
  1. Run `scripts/check-strings.py --update` and add the `fr` text, with the words of
     `../../musicindex/docs/glossary.md`. If the `fr-CA` text is different, add it to `Configuration/fr-CA.json`.
     Then run `--update` again. It makes `fr-CA` in the catalogs, and a person does not edit that part.
  2. Run `scripts/build-strings.sh` and commit `Configuration/Localization/`. A person does not edit that folder.
- After a change to `Rainbrook/RadioIntents.swift`, run `scripts/generate-app-intents-metadata.sh` and commit the
  result (ADR 0003). On Linux, set `XCODEBUILD` to a command that runs `/etc/aiwrap-x86sim tool xcodebuild`, and
  set `APP_SHORTCUTS_ENABLE_FLEXIBLE_MATCHING=NO`.
- Rainbrook uses AGPL-3.0-only with the app store permission in `LICENSE-EXCEPTION` (musicindex ADR 0116
  R-APPLICENSE-1). `LICENSE-EXCEPTION` keeps the same bytes as the file of musicindex-lib (musicindex ADR 0115
  R-LICENSE-2). Code of a second author comes in only after that author agrees in writing to the permission
  (musicindex ADR 0116 R-APPLICENSE-4).
- The operator does each push.
