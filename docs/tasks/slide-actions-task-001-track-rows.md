# Slide Actions Task 001: The Slide Actions And The Menu Of A Track Row

Owner: musicindex ADR 0152 (R-SLIDE-1 to R-SLIDE-6). The crate part is musicindex-lib 48e2c66,
`track_row_actions(TrackRowInput)` in `ffi/src/download.rs`. In Swift it is `trackRowActions(input:)` of
`MusicIndexFFI`.

Status: done.

## Goal

Each track row shows only the actions that `trackRowActions` gives: the slide to the right (`leading`), the slide to
the left (`trailing`), the full slides (`leadingFull`, `trailingFull`) and the ⋯ menu (`menu`). The app runs each
action with its existing code. A remove shows the undo pill.

The main session already changed `scripts/build-musicindex-ffi.sh` to `lib_revision=48e2c66` and built
`Vendor/musicindex-ffi`. Do not change the pin.

## Changes

1. `Rainbrook/Core/LibraryPlatform.swift`: add `MoreAction.init?(_ action: TrackRowAction)`. It gives the
   `MoreAction` with the same meaning. It gives nil for `.copyRssUrl` and `.removeFromUpNext`.
2. New file `Rainbrook/TrackRowActions.swift`: one view modifier for all track rows, for example
   `.trackRowActions(_ actions: TrackRowActions, title: String, isPresented: Binding<Bool>,
   perform: @escaping (TrackRowAction) -> Void)`. It does these steps:
   - `.swipeActions(edge: .leading, allowsFullSwipe: actions.leadingFull != nil)` with one button for each item of
     `actions.leading`, in the sequence of the list. The first item is nearest to the edge, and the full slide does
     the first item. The crate gives the full action as the first item.
   - `.swipeActions(edge: .trailing, allowsFullSwipe: actions.trailingFull != nil)` with the items of
     `actions.trailing`, in the same way.
   - A button gets `role: .destructive` when `item.destructive` is true. The label text is `item.label`. Do not write
     a label in Swift.
   - The ⋯ menu: a `confirmationDialog(title, isPresented:)` with one button for each item of `actions.menu`, in the
     sequence of the list, then **Cancel**. Call `undoCenter.action()` before each action that is not a remove and is
     not Play Next or Add to Queue, as `MoreSheet.performAction` does now.
   - `.contextMenu` with the same items as the ⋯ menu.
   - When `actions` is empty (Select is active), the row has no slide, no context menu and no ⋯ button.
3. Make the input with `TrackRowInput(place:state:selecting:playable:privateFeed:)`. The state is
   `downloads.state(trackGuid:library:)`. `playable` is true when the row has a track to play.
   `privateFeed` is true for a track of a private feed.
4. Use the modifier on these rows. Remove the old `.swipeActions`, `.contextMenu` and sheet code of each row, so
   that each row has one set of actions.
   - `BrowserTrackRow`, `Rainbrook/BrowserPages.swift` about line 847: place `.list`. Its ⋯ button opens the new
     menu.
   - `LibraryTrackRow`, `Rainbrook/LibraryView.swift` about line 431: place `.list`. The ⋯ button and the state tap
     `.more` open the new menu. **Copy RSS URL** copies `LibraryMoreItem(track:anchorID:).copyURL`, as `MoreSheet`
     does now.
   - `PersonalTrackRow`, `Rainbrook/PersonalPlaylistPage.swift` about line 190: place `.playlist`. Keep `ReorderRow`
     and the accessibility actions **Move Up** and **Move Down**.
   - The rows of the **Up Next** section of `Rainbrook/QueueView.swift` (`UpNextSection`): place `.upNext`. Add a
     `MoreButton` to these rows. `.removeFromUpNext` calls the existing `remove(IndexSet(integer: index))` of
     `UpNextSection`, which shows the undo pill. Keep `.onMove`, and remove `.onDelete`, because the trailing slide
     now gives the remove. The rows of the current track, of "Playing from" and of "History" do not change.
5. Run each action with the existing code:
   - `.playNext`, `.addToQueue`: `addToUpNext` of `Rainbrook/MoreSheet.swift`. It shows the short pill.
   - `.addToPlaylist`, `.removeFromLibrary`, `.download`, `.removeDownload`: the `perform(MoreAction)` path that the
     row uses now. In the Up Next rows use `libraryRowActions` of the environment (`LibraryRowActions.perform`), as
     `TrackStateControl` in `Rainbrook/ListControls.swift` does.
   - `.addToLibrary`: `LibraryRowActions.add(_:anchorID:...)` with the `LibraryAddTarget` of the row, as
     `TrackStateControl` does. If a track is not in the Library, `.download` adds it first and then starts the
     download (ADR 0152 R-SLIDE-2 item 4). If the existing code cannot do both, do the add only and say so in your
     report.
   - `.removeFromPlaylist`: the existing remove of `PersonalPlaylistPage`. It must show the undo pill and no
     confirmation. If the existing remove shows no undo pill, add it with `undoCenter.removed(_:undo:)`, as
     `PlaylistsView.swift` line 115 does for a deleted playlist.
   - `.copyRssUrl`: `UIPasteboard.general.string`.
6. Tests:
   - `Tests/RainbrookCoreTests/`: a test of `MoreAction.init?(_:)` for each `TrackRowAction`.
   - `UITests/RainbrookUITests/LibraryPlaylistsUITests.swift`: a new test `testPlaylistTrackRowSlideActions`. Launch
     with `UITestLaunchData.playlistArgument` and open **Test Playlist**. On the first track row: slide to the left
     and find the buttons **Remove from Playlist** and **Download**. Attach a screenshot with the name
     `playlist-row-slide-left` while the slide is open. Then tap **Remove from Playlist**, find **Undo**, tap it, and
     find the row again. Then slide the row to the right and find **Play Next** and **Add to Queue**. Run the
     accessibility audit of the file on the screen `playlist-row-slide-left`, as the other tests do.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Track row actions of the crate | reuse | Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift | `trackRowActions` gives the lists. |
| Action code | reuse | Rainbrook/LibraryActions.swift | `LibraryRowActions` and `performMoreAction` run the actions. |
| Up Next add | reuse | Rainbrook/MoreSheet.swift | `addToUpNext` shows the short pill. |
| Undo pill | reuse | Rainbrook/UndoCenter.swift | `removed(_:undo:)` shows the undo pill. |
| More button | reuse | Rainbrook/MoreSheet.swift | `MoreButton` is the ⋯ button. |
| Action mapping | extend | Rainbrook/Core/LibraryPlatform.swift | `MoreAction` gets an initializer from the crate action. |
| Track row action modifier | new | Rainbrook/TrackRowActions.swift | Searched Rainbrook/ and ~/build/musicindex-lib: `MoreSheet` builds its items from flags for releases and pages, and no row modifier takes a list of items from the crate. |

## Acceptance Criteria

Mechanical:

1. `swift build --build-tests` passes, and the new core test passes.
2. The app builds with the `xcodebuild` command of `AGENTS.md`. The UI test bundle builds with `build-for-testing`.
3. In `Rainbrook/`, no track row writes the label of a slide action or of a ⋯ menu item. The labels come from the
   crate. The review reads the diff for this.
4. `BrowserPages.swift`, `LibraryView.swift`, `PersonalPlaylistPage.swift` and `QueueView.swift` have no
   `.swipeActions` of their own on a track row.

The main session runs the UI test on x86sim.

Visual, by the main session: the screenshot `playlist-row-slide-left`.

## Rules For The Delegate

- Write code comments in Simplified Technical English: `/home/citizen/.agents/skills/asd-ste100/SKILL.md`.
- Do not commit. Leave the change in the working tree.
- Do not change `scripts/build-musicindex-ffi.sh` or `Vendor/`.
- `/tmp` is a RAM disk. Put build output in `.build/`.

## Result

- ChatGPT (`gpt-6.2-sol -e medium`) wrote the code and the tests. The main session read the diff and made two small
  corrections: the page row disables only the add actions when it has no add target, and the Up Next row sends
  `privateFeed: false`, because the crate gives no **Copy RSS URL** in Up Next.
- The playlist page no longer has its own **Delete Playlist** item in the row sheet. No caller opened it.
- Gate: 597 tests, all checks passed. The app and the UI test bundle build.
- UI test `testPlaylistTrackRowSlideActions` on x86sim: the slide to the left shows **Download** and **Remove from
  Playlist**. The audit did not end in time while the slide was open, so the audit runs after **Undo**.
- Open, visual: the system draws **Remove from Playlist** in blue, not red, although the button has the destructive
  role. ADR 0152 Open Points item 2 leaves the colors open.
- Open: the rows of the current track, of "Playing from" and of "History" in the Up Next sheet have no slide actions.
