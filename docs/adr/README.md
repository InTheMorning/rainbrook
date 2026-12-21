# Current Decisions

This file is the index of the current decisions of rainbrook. It answers what binds a change today
(`project-baseline` skill, section "A Binding Rule Lives In A Decision Record"). `docs/archive/adr/` holds the
superseded decisions.

The gate `scripts/check.sh` runs `check_adr_links.py` of the `project-baseline` skill with `--bar-from 0024`. Each
ADR from number 0024 has a `- Bar:` line or a `- Supersedes:` line.

| ADR | Title | Status |
| --- | --- | --- |
| [ADR 0003](0003-committed-app-intents-metadata.md) | Committed App Intents metadata | accepted |
| [ADR 0005](0005-swift-6-and-check-script.md) | Swift 6 and the check script | accepted |
| [ADR 0006](0006-audio-session-off-main-thread.md) | Audio session activation off the main thread | accepted |
| [ADR 0007](0007-nwc-wallet-configuration.md) | NWC wallet configuration | accepted. The visual acceptance criteria are open. |
| [ADR 0008](0008-relay-display-metadata.md) | Track metadata and artwork from the relay | accepted |
| [ADR 0011](0011-icy-sync-of-the-relay-display.md) | ICY sync of the relay display | accepted |
| [ADR 0018](0018-instant-snapshots-and-replay-on-connect.md) | Instant snapshots and replay on connect | accepted |
| [ADR 0019](0019-album-in-the-display.md) | The album in the display | accepted |
| [ADR 0020](0020-stream-quality-and-hls-live-offset.md) | Stream quality and the HLS live offset | accepted |
| [ADR 0021](0021-stalls-on-a-bad-network.md) | Stalls on a bad network | accepted |
| [ADR 0022](0022-playback-log-and-artwork-retry.md) | Playback log and artwork retry | accepted |
| [ADR 0023](0023-boost-metadata-for-each-recipient.md) | Boost metadata for each recipient | accepted |
| [ADR 0024](0024-song-line-is-the-icy-key.md) | The song line is the ICY key of a display state | accepted |
| [ADR 0025](0025-the-icy-text-of-an-hls-stream.md) | The ICY text of an HLS stream | accepted |
| [ADR 0026](0026-dead-block-title-and-artist-title-payload.md) | The dead block title and the "artist - title" payload | accepted |
| [ADR 0027](0027-title-alone-match-on-hls.md) | The match of the ID3 title alone on HLS | accepted |
| [ADR 0028](0028-station-title-and-image-from-the-dead-block.md) | The station title and image from the dead block | accepted |
| [ADR 0029](0029-the-app-name-is-rainbrook.md) | The app name is Rainbrook | accepted. The App Intents metadata and the visual acceptance criteria are open. |
| [ADR 0030](0030-the-hls-segment-frame-releases-the-display-state.md) | The HLS segment frame releases the display state | accepted. The visual acceptance criteria are open. |
| [ADR 0031](0031-episode-date-and-support-links.md) | The episode date and the support links | accepted. The visual checks passed on 2026-11-26. |
| [ADR 0032](0032-curiohoster-socket-io-live-value.md) | The curiohoster Socket.IO live value | accepted. ADR 0038 changes its timing and adds the auto-boost. musicindex ADR 0150 changes the order of the live values. The visual acceptance criteria are open. |
| [ADR 0033](0033-early-artwork-download.md) | The early artwork download | accepted. The visual acceptance criteria are open. |
| [ADR 0034](0034-the-playback-queue.md) | The playback queue | accepted. The queue, its screen and its actions have code. The visual acceptance criteria are open. |
| [ADR 0035](0035-transport-seek-and-the-hls-window.md) | Transport, seek and the HLS window | accepted. The stations and the queue track have code. The episode source has no code. The visual acceptance criteria are open. |
| [ADR 0037](0037-the-musicindex-browser.md) | The musicindex browser | accepted. The tabs, Search, the pages, the follows and the Library have code. The stream of a live item comes from stophammer ADR 0120. The visual acceptance criteria are open. |
| [ADR 0038](0038-socket-io-timing-and-auto-boost.md) | The timing and the auto-boost of a Socket.IO source | accepted. The visual acceptance criteria are open. |
| [ADR 0039](0039-a-custom-daily-limit-and-no-limit.md) | A custom daily limit and no limit | accepted. The visual acceptance criteria are open. |
| [ADR 0041](0041-the-highlight-colors-segments-and-grain-of-musicindex.md) | The highlight colors, the segmented control and the grain of musicindex.org | accepted. Commit `624b80a` has the code of items 1 to 3. Phase 4 of the mockup build plan gives the code of items 7 to 9 and 12, and phase 9 gives items 10 and 11. |
| [ADR 0042](0042-search-reads-the-shared-query-text.md) | Search reads the shared query text of musicindex | accepted. Phase 8 of the mockup build plan gives the code. The visual criteria are open. |
| [ADR 0043](0043-the-on-screen-keyboard-closes-as-in-system-apps.md) | The on-screen keyboard closes as in the system apps | accepted. Phase 1 of the mockup build plan gives the code. The visual criteria are open. |
| [ADR 0044](0044-the-library-holds-items-downloads-and-personal-playlists.md) | The Library holds items, with downloads and personal playlists | accepted. Phases 4 to 7 of the mockup build plan give the code. The visual criteria are open. |
| [ADR 0045](0045-a-private-feed-in-the-library.md) | A private feed in the Library | accepted. It applies musicindex ADR 0124 to the Library. The visual criteria are open. |
| [ADR 0046](0046-design-b-tabs-library-segments-and-one-list-menu.md) | Design B: four tabs with Settings, four Library segments and one list menu | accepted. It changes ADR 0040, ADR 0042, ADR 0044 and ADR 0045. The packets of design B give the code. The visual criteria are open. |
| [ADR 0047](0047-boosts.md) | Boosts | accepted. It supersedes ADR 0036 and keeps its section names. The heart of §The signals comes in a packet of design B. The route of an episode song has no code. The visual acceptance criteria are open. |
| [ADR 0048](0048-the-tabs-settings-pages-player-and-boost-sheet.md) | The tabs, Settings, the pages, the player and the boost sheet | accepted. It supersedes ADR 0040. The saved filter visual criteria are open. |
| [ADR 0049](0049-the-shared-cover-loader.md) | The shared cover loader | accepted. It changes ADR 0008 and ADR 0015. The visual acceptance criteria are open. |
| [ADR 0050](0050-the-browse-tabs-of-search.md) | Search has browse tabs before a person types | accepted. It changes ADR 0042 and applies also to Rainbrook for Android. The iPhone has the code of the three tabs. The visual criteria are open. |
| [ADR 0051](0051-the-live-tab-has-three-segments-and-stations-from-a-feed.md) | The Live tab has three segments and stations from a feed | accepted. It applies musicindex ADR 0140 and changes ADR 0048. The Live tab packets give the code. The visual criteria are open. |
| [ADR 0052](0052-the-bundle-id-is-org-musicindex-rainbrook.md) | The bundle ID is org.musicindex.rainbrook | accepted. It changes ADR 0029 Decisions 2 and 3. The visual acceptance criteria are open. |
| [ADR 0053](0053-a-pause-limit-and-an-offline-drop-limit.md) | A pause limit and an offline drop limit | accepted. It changes ADR 0021 and ADR 0035. The countdown logic comes from musicindex-lib. The code comes in parts B and C of the energy brief. |
| [ADR 0054](0054-stations-and-the-sequence-of-their-sources.md) | Stations and the sequence of their sources | accepted. It supersedes ADR 0017, changes ADR 0051 item 17 and applies musicindex ADR 0150. The visual criteria are open. |
| [ADR 0055](0055-covers-from-memory-and-animated-covers.md) | Covers from memory and animated covers | accepted. It supersedes ADR 0015 and changes ADR 0049. The visual criteria are open. |
| [ADR 0056](0056-the-node-address-setting.md) | The node address setting | accepted. It applies musicindex ADR 0157. Node task 001 gives the code. The visual criteria are open. |
