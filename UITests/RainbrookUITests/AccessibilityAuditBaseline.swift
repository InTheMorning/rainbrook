// The baseline of the accessibility audit: musicindex ADR 0148 R-UICHECK-4, the ratchet of the operator choice of
// 2026-12-18. docs/tasks/ui-check-task-002-audit-ratchet.md gives the rules.
//
// - An issue that is not in this list fails the UI test.
// - A line that the audit does not find fails the UI test. A fix removes its line in the same commit.
// - A new line needs a comment with the cause.
// - A disabled control is not a contrast issue. AccessibilityAudit.swift skips it.

/// One known issue: the screen, the issue type and the element as "elementType 'identifier' 'label'".
struct AuditBaselineEntry: Hashable {
    let screen: String
    let type: String
    let element: String
}

enum AccessibilityAuditBaseline {
    /// The issues of the UI test with the fixed test data of UI check task 003: the screen "launch" (the Live tab on
    /// **Music**), "live-my-stations" (the Live tab on **My Stations** with the one test station) and
    /// "library-playlists", and "library-releases" (the tiles of **Releases** with the two test releases of tile task
    /// 001). Cause: open defects. No fix exists yet.
    static let entries: Set<AuditBaselineEntry> = [
        // The title of the mini player on the translucent bar has a contrast below the limit, and its text is clipped.
        .init(screen: "launch", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "launch", type: "textClipped", element: "48 '' 'Test Station'"),
        // The Music segment of the launch screen reads the live items since the scene phase correction of the Live
        // tab. The primary test has no answer for them, so the error line shows. The line is secondary text that
        // almost passes the contrast limit.
        .init(screen: "launch", type: "contrast", element: "48 '' 'musicindex is not available'"),
        .init(screen: "live-my-stations", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-my-stations", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-playlists", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-playlists", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-releases", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-releases", type: "textClipped", element: "48 '' 'Test Station'"),
        // The section header nearly passes the contrast limit.
        .init(screen: "live-my-stations", type: "contrast", element: "48 '' 'Stations'"),
        .init(screen: "library-playlists", type: "contrast", element: "48 '' 'Your playlists'"),
        // The same screen with the new items test data. The app has a follow, so the "Follow an artist" row does not
        // show. The other issues and their causes are those of "live-my-stations".
        .init(screen: "live-my-stations-new-items", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-my-stations-new-items", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-my-stations-new-items", type: "contrast", element: "48 '' 'Stations'"),
        // Tile task 001, Releases with tiles. The Select button of the toolbar has a contrast below the limit, and it
        // does not change its text size with Dynamic Type.
        .init(screen: "library-releases", type: "contrast", element: "9 '' 'Select'"),
        .init(screen: "library-releases", type: "dynamicType", element: "9 '' 'Select'"),
        // ADR 0058 item 35, the private test release with 8 tracks. Its tile pushes the footer of the list below the
        // screen, so the audit does not examine the footer now. The row "Add Private Feed…", the type word and the
        // private mark of the tile have a contrast below the limit or near it. The audit reports the title of the tile
        // as clipped. The cause is not known.
        .init(screen: "library-releases", type: "contrast", element: "9 '' 'Add Private Feed…'"),
        .init(screen: "library-releases", type: "contrast", element: "48 '' 'Album'"),
        .init(screen: "library-releases", type: "contrast", element: "48 '' 'Private'"),
        .init(screen: "library-releases", type: "textClipped", element: "48 '' 'Private Test Release'"),
        // The secondary line of a tile nearly passes the contrast limit. Since musicindex-lib 4c7f1af, the line has
        // no type word.
        .init(screen: "library-releases", type: "contrast", element: "48 '' 'Test Artist'"),
        // The application element has no description while the tiles show.
        .init(screen: "library-releases", type: "sufficientElementDescription", element: "1 '' ''"),
        // ADR 0050 item 9, the Releases browse tab of Search with the View menu. The mini player title has the issues
        // of the other screens. The index read of the browse tab fails on the .invalid host, and its error text nearly
        // passes the contrast limit.
        .init(screen: "search-releases", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "search-releases", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "search-releases", type: "contrast", element: "48 '' 'musicindex is not available'"),
        // The page of a release of the browse tab Releases, opened from tiles (operator report of
        // 2026-12-20, Back). The mini player title has the issues of the other screens. The application element has
        // no description while the page shows.
        .init(screen: "search-browse-release-tiles", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "search-browse-release-tiles", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "search-browse-release-tiles", type: "sufficientElementDescription", element: "1 '' ''"),
        // musicindex ADR 0149, the Podcasts results of Search ("search-all-podcasts" and "search-podcasts") and the
        // pages of the test show and the test episode. The mini player title has the issues of the other screens.
        .init(screen: "search-all-podcasts", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "search-all-podcasts", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "search-podcasts", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "search-podcasts", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "podcast-show", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "podcast-show", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "podcast-episode", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "podcast-episode", type: "textClipped", element: "48 '' 'Test Station'"),
        // The secondary line of a result row and the section header nearly pass the contrast limit. The audit reports
        // the episode title, the show title and one element with no label as clipped, but the screenshots show the
        // complete text. The cause is not known. The show row has Add since df4a84b, and the first UI run after that
        // commit gave the report for the show title. The line of the episode is cut, and the screenshots show it: the
        // publish date comes before the author, and the row is too narrow (musicindex ADR 0175 R-EPISODEDATE-3).
        .init(screen: "search-all-podcasts", type: "contrast", element: "48 '' 'Show · Test Host'"),
        .init(screen: "search-all-podcasts", type: "contrast", element: "48 '' 'Episode · Sep 14, 2023 · Test Host'"),
        .init(screen: "search-all-podcasts", type: "textClipped", element: "48 '' 'Episode · Sep 14, 2023 · Test Host'"),
        .init(screen: "search-all-podcasts", type: "textClipped", element: "48 '' 'Homegrown Test Episode'"),
        .init(screen: "search-all-podcasts", type: "textClipped", element: "48 '' 'Homegrown Test Show'"),
        .init(screen: "search-all-podcasts", type: "textClipped", element: "49 '' ''"),
        .init(screen: "search-podcasts", type: "contrast", element: "48 '' 'Show · Test Host'"),
        .init(screen: "search-podcasts", type: "contrast", element: "48 '' 'Episode · Sep 14, 2023 · Test Host'"),
        .init(screen: "search-podcasts", type: "textClipped", element: "48 '' 'Episode · Sep 14, 2023 · Test Host'"),
        .init(screen: "search-podcasts", type: "textClipped", element: "48 '' 'Homegrown Test Episode'"),
        .init(screen: "search-podcasts", type: "textClipped", element: "48 '' 'Homegrown Test Show'"),
        .init(screen: "search-podcasts", type: "textClipped", element: "49 '' ''"),
        .init(screen: "search-all-podcasts", type: "contrast", element: "48 '' 'Podcasts'"),
        // On the show page and the episode page, the type word, the row number, the duration and the footer nearly
        // pass the contrast limit. The footer does not use each Dynamic Type size. The audit reports the duration as
        // clipped, but the screenshot shows "10:00" complete. The cause is not known.
        .init(screen: "podcast-show", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "podcast-show", type: "contrast", element: "48 '' '1'"),
        .init(screen: "podcast-show", type: "contrast", element: "48 '' 'Sep 14, 2023, 10 minutes'"),
        .init(screen: "podcast-show", type: "contrast", element: "48 '' '1 episode, 10 min'"),
        .init(screen: "podcast-show", type: "dynamicType", element: "48 '' '1 episode, 10 min'"),
        .init(screen: "podcast-show", type: "textClipped", element: "48 '' 'Sep 14, 2023, 10 minutes'"),
        .init(screen: "podcast-episode", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "podcast-episode", type: "contrast", element: "48 '' '1'"),
        .init(screen: "podcast-episode", type: "contrast", element: "48 '' 'Sep 14, 2023, 10 minutes'"),
        .init(screen: "podcast-episode", type: "contrast", element: "48 '' '1 episode, 10 min'"),
        .init(screen: "podcast-episode", type: "dynamicType", element: "48 '' '1 episode, 10 min'"),
        .init(screen: "podcast-episode", type: "textClipped", element: "48 '' 'Sep 14, 2023, 10 minutes'"),
        // boost no wallet task 001: the wallet page of the Settings sheet, opened from the mini player and from the
        // player. Its Done button is on the translucent bar, and the help text is secondary text. Cause: open defects.
        .init(screen: "boost-no-wallet-mini-player-wallet", type: "contrast", element: "9 '' 'Done'"),
        .init(screen: "boost-no-wallet-mini-player-wallet", type: "dynamicType", element: "9 '' 'Done'"),
        .init(screen: "boost-no-wallet-mini-player-wallet", type: "contrast",
              element: "48 '' 'Copy the connection text from your wallet, then tap Paste. Or scan its connection QR code.'"),
        .init(screen: "boost-no-wallet-player-wallet", type: "contrast", element: "9 '' 'Done'"),
        .init(screen: "boost-no-wallet-player-wallet", type: "dynamicType", element: "9 '' 'Done'"),
        .init(screen: "boost-no-wallet-player-wallet", type: "contrast",
              element: "48 '' 'Copy the connection text from your wallet, then tap Paste. Or scan its connection QR code.'"),
        // The player of the test station. The station line does not grow with the text size. Cause: an open defect.
        .init(screen: "boost-no-wallet-player", type: "dynamicType", element: "48 'playerBarTitle' 'Test Station'"),
        // musicindex ADR 0173: the player with a queue track. The time labels are secondary text, and the title in the
        // navigation bar does not change its size. The title shows on one line. Cause: open defects
        // from before that ADR. The artist line and the album line have no issue.
        .init(screen: "player-queue-track", type: "contrast", element: "48 '' '0:00'"),
        .init(screen: "player-queue-track", type: "contrast", element: "48 '' '-3:45'"),
        .init(screen: "player-queue-track", type: "dynamicType", element: "9 'playerBarTitle' 'Animated Cover'"),
        .init(screen: "player-queue-track", type: "textClipped", element: "9 'playerTitleLine' 'Animated Track'"),
        // musicindex ADR 0151: the Podcasts segment of the Library and the Library page of a show. The mini player
        // title has the issues of the other screens. The host line, the type word and the footer are secondary text
        // near the contrast limit. The footer does not grow with each text size. Cause: open defects.
        .init(screen: "library-podcasts-shows", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-podcasts-shows", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-podcasts-shows", type: "contrast", element: "48 '' 'Test Host'"),
        .init(screen: "library-podcasts-episodes", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-podcasts-episodes", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-podcasts-episodes", type: "contrast", element: "none"),
        .init(screen: "library-podcast-show-page", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-podcast-show-page", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-podcast-show-page", type: "contrast", element: "48 '' '2 episodes'"),
        .init(screen: "library-podcast-show-page", type: "dynamicType", element: "48 '' '2 episodes'"),
        .init(screen: "library-podcast-show-page", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "library-podcast-show-page", type: "contrast", element: "none"),
        // musicindex ADR 0152: the page of the test playlist after Undo of a remove. The mini player title has the
        // issues of the other screens. The type word, the footer and the secondary text of the rows are near the
        // contrast limit. Cause: open defects.
        .init(screen: "playlist-row-slide-undo", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "playlist-row-slide-undo", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "playlist-row-slide-undo", type: "contrast", element: "48 '' 'Playlist'"),
        .init(screen: "playlist-row-slide-undo", type: "contrast", element: "48 '' '3 tracks, 3 min'"),
        .init(screen: "playlist-row-slide-undo", type: "contrast", element: "none"),
        .init(screen: "playlist-row-slide-undo", type: "textClipped", element: "none"),
        // musicindex ADR 0153 R-GROUPDL-1 item 7: the Artists segment of the Library and the page of the test artist.
        // The mini player title and Select have the issues of the other screens. The secondary line of a row, the
        // help text, the header line and the section header "Releases" are secondary text below or near the contrast
        // limit. Cause: open defects.
        .init(screen: "library-artists-downloads", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-artists-downloads", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-artists-downloads", type: "contrast", element: "9 '' 'Select'"),
        .init(screen: "library-artists-downloads", type: "dynamicType", element: "9 '' 'Select'"),
        .init(screen: "library-artists-downloads", type: "contrast", element: "48 '' 'Artist name · 2 releases'"),
        .init(screen: "library-artists-downloads", type: "contrast",
              element: "48 '' 'The artists of the items in your Library and the artists that you follow.'"),
        .init(screen: "artist-downloads", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "artist-downloads", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "artist-downloads", type: "contrast", element: "48 '' 'Singles'"),
        .init(screen: "artist-downloads", type: "contrast", element: "48 '' '2'"),
        .init(screen: "artist-downloads", type: "contrast", element: "48 '' 'Artist · 2 releases'"),
        // The New segment (musicindex ADR 0155) and the release page that a New track row opens. The mini player
        // title has the issues of the other screens. The subtitle of a New row, the section heading and the
        // secondary text of the release page are secondary text below or near the contrast limit. A long subtitle
        // is clipped to one line. Cause: open defects.
        .init(screen: "library-new-after-undo", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-new-after-undo", type: "contrast", element: "48 '' 'Today'"),
        .init(screen: "library-new-after-undo", type: "contrast", element: "48 '' 'Test Artist · Album · 3 tracks'"),
        .init(screen: "library-new-after-undo", type: "contrast", element: "48 '' 'Test Artist · New track in Test Release With New Track'"),
        .init(screen: "library-new-after-undo", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-new-after-undo", type: "textClipped", element: "48 '' 'Test Artist · Album · 3 tracks'"),
        .init(screen: "library-new-after-undo", type: "textClipped", element: "48 '' 'Test Artist · New track in Test Release With New Track'"),
        .init(screen: "library-new", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-new", type: "contrast", element: "48 '' 'Today'"),
        .init(screen: "library-new", type: "contrast", element: "48 '' 'Test Artist · Album · 3 tracks'"),
        .init(screen: "library-new", type: "contrast", element: "48 '' 'Test Artist · New track in Test Release With New Track'"),
        .init(screen: "library-new", type: "textClipped", element: "48 '' 'Test Artist · New track in Test Release With New Track'"),
        .init(screen: "library-new", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-new", type: "textClipped", element: "48 '' 'Test Artist · Album · 3 tracks'"),
        .init(screen: "library-new-release-track", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "library-new-release-track", type: "contrast", element: "48 '' 'Album'"),
        .init(screen: "library-new-release-track", type: "contrast", element: "48 '' '1 track, 4 min'"),
        .init(screen: "library-new-release-track", type: "contrast", element: "48 '' '1'"),
        .init(screen: "library-new-release-track", type: "contrast", element: "48 '' '3 minutes 45 seconds'"),
        .init(screen: "library-new-release-track", type: "dynamicType", element: "48 '' '1 track, 4 min'"),
        .init(screen: "library-new-release-track", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "library-new-release-track", type: "textClipped", element: "48 '' '3 minutes 45 seconds'"),
        // The release header, track and mini player have contrast and text issues.
        .init(screen: "animated-cover-release", type: "contrast", element: "48 '' '1 track, 4 min'"),
        .init(screen: "animated-cover-release", type: "contrast", element: "48 '' '1'"),
        .init(screen: "animated-cover-release", type: "contrast", element: "48 '' '3 minutes 45 seconds'"),
        .init(screen: "animated-cover-release", type: "contrast", element: "48 '' 'Album'"),
        .init(screen: "animated-cover-release", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "animated-cover-release", type: "dynamicType", element: "48 '' '1 track, 4 min'"),
        .init(screen: "animated-cover-release", type: "textClipped", element: "48 '' '3 minutes 45 seconds'"),
        .init(screen: "animated-cover-release", type: "textClipped", element: "48 '' 'Test Station'"),
        // musicindex ADR 0164 R-EXPLICIT-3, the same release page with the gray row of an explicit track. The mini player
        // and the header have the issues of "animated-cover-release". The audit gives no element for the issues "none".
        // Probably they are the row numbers, the durations, and the gray title and mark of the explicit track.
        .init(screen: "release-explicit-track", type: "contrast", element: "48 '' '3 tracks, 11 min'"),
        .init(screen: "release-explicit-track", type: "contrast", element: "48 '' 'Album'"),
        .init(screen: "release-explicit-track", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "release-explicit-track", type: "contrast", element: "none"),
        .init(screen: "release-explicit-track", type: "textClipped", element: "48 '' 'Test Station'"),

        // musicindex ADR 0170 and ADR 0171, the queue screen. The secondary lines and the section headers use the shared
        // secondary text color, which nearly passes the contrast limit. The Select button and the Done
        // button of the sheet are the accent color on glass.
        .init(screen: "queue", type: "contrast", element: "48 '' 'Private'"),
        .init(screen: "queue", type: "contrast", element: "48 '' 'Test Artist'"),
        .init(screen: "queue", type: "contrast", element: "48 '' 'Queue'"),
        .init(screen: "queue", type: "contrast", element: "48 '' 'Next from: Private Test Release'"),
        .init(screen: "queue", type: "contrast", element: "9 '' 'Select'"),
        .init(screen: "queue", type: "contrast", element: "9 '' 'Done'"),
        // A gray tool of the bar accepts a tap (musicindex ADR 0171 R-QUEUELOOK-3 item 4), so the audit does not see it as
        // disabled. It has the shared secondary text color.
        .init(screen: "queue", type: "contrast", element: "48 '' 'Random Album'"),
        .init(screen: "queue", type: "contrast", element: "48 '' 'More from…'"),
        // Select mode has the same colors. Remove is the danger color of the tokens on the bar.
        .init(screen: "queue-select", type: "contrast", element: "48 '' 'Private'"),
        .init(screen: "queue-select", type: "contrast", element: "48 '' 'Test Artist'"),
        .init(screen: "queue-select", type: "contrast", element: "48 '' 'Queue'"),
        .init(screen: "queue-select", type: "contrast", element: "48 '' 'Next from: Private Test Release'"),
        .init(screen: "queue-select", type: "contrast", element: "9 '' 'Cancel'"),
        .init(screen: "queue-select", type: "contrast", element: "9 '' 'Done'"),
        .init(screen: "queue-select", type: "contrast", element: "9 'queueSelectionRemove' 'Remove'"),

        // Live push task 002, frames 2 to 9 of the live reminders. In the four screens, the mini player has the issues of
        // the screen "launch". The audit gives no element for the issues "none". Probably they are
        // the secondary texts. On **Music**, the hit area of the bell passes.
        .init(screen: "live-reminders-music", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-music", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-music", type: "contrast", element: "none"),
        // The station rows have the issues of "live-my-stations". The test leaves out the dynamic type.
        // The line about the follows is behind the mini player.
        .init(screen: "live-reminders-stations", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-stations", type: "contrast", element: "48 '' 'Stations'"),
        .init(screen: "live-reminders-stations", type: "contrast", element: "none"),
        .init(screen: "live-reminders-stations", type: "contrast",
              element: "48 '' 'Follow an artist in Search to see their live items here.'"),
        .init(screen: "live-reminders-stations", type: "textClipped", element: "48 '' 'Test Station'"),
        // The values and the statement of the Settings root are secondary text. "Show explicit content" shows in full.
        .init(screen: "live-reminders-settings", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-settings", type: "textClipped", element: "48 '' 'Show explicit content'"),
        .init(screen: "live-reminders-settings", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-settings", type: "contrast", element: "none"),
        // The footer is secondary text on the gray list background.
        .init(screen: "live-reminders-notifications", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-notifications", type: "contrast",
              element: "48 '' 'Rainbrook sends a notification when a show goes live. The node keeps an address of this phone and "
                + "the shows that you select. When you turn all of them off, the node deletes them.'"),
        .init(screen: "live-reminders-notifications", type: "textClipped", element: "48 '' 'Test Station'"),
        // Live look task 003, the show pages. The mini player has the issues of the screen "launch". The word "Show", the
        // number, the duration and the count of the track list are secondary text. The bell that is off is a glyph in the
        // secondary color, and the audit examines it as text. The live row has only the issue of its later start.
        .init(screen: "live-reminders-show", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-show", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-show", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "live-reminders-show", type: "contrast", element: "40 '' 'Notifications for Homegrown Test Show'"),
        .init(screen: "live-reminders-show", type: "textClipped", element: "40 '' 'Notifications for Homegrown Test Show'"),
        .init(screen: "live-reminders-show", type: "contrast", element: "48 '' '1 episode, 10 min'"),
        .init(screen: "live-reminders-show", type: "contrast", element: "48 '' '1'"),
        .init(screen: "live-reminders-show", type: "contrast", element: "48 '' 'Sep 14, 2023, 10 minutes'"),
        .init(screen: "live-reminders-show", type: "textClipped", element: "48 '' 'Sep 14, 2023, 10 minutes'"),
        // The line of the later start is secondary text. AccessibilityAudit.swift writes TIME for its clock time.
        // The element with no description shows only on a page with no episode. Probably it is the empty track list.
        .init(screen: "live-reminders-show-next", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-show-next", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-show-next", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "live-reminders-show-next", type: "contrast", element: "40 '' 'Notifications for Short Show'"),
        .init(screen: "live-reminders-show-next", type: "textClipped", element: "40 '' 'Notifications for Short Show'"),
        .init(screen: "live-reminders-show-next", type: "contrast", element: "48 '' 'Next: TIME'"),
        .init(screen: "live-reminders-show-next", type: "sufficientElementDescription", element: "1 '' ''"),
        .init(screen: "live-reminders-show-quiet", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-show-quiet", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-show-quiet", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "live-reminders-show-quiet", type: "sufficientElementDescription", element: "1 '' ''"),
        .init(screen: "live-reminders-library-show", type: "contrast", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-library-show", type: "textClipped", element: "48 '' 'Test Station'"),
        .init(screen: "live-reminders-library-show", type: "contrast", element: "48 '' 'Show'"),
        .init(screen: "live-reminders-library-show", type: "contrast", element: "40 '' 'Notifications for Homegrown Test Show'"),
        .init(screen: "live-reminders-library-show", type: "textClipped", element: "40 '' 'Notifications for Homegrown Test Show'"),
        .init(screen: "live-reminders-library-show", type: "contrast", element: "48 '' '0 episodes'"),
    ]
}
