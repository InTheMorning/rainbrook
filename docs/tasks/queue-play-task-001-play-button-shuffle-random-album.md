# Queue play task 001: The Play button, Shuffle and the random album

- Decision: [ADR 0034](../adr/0034-the-playback-queue.md) §The Play button of a page, §Shuffle on a page, §Shuffle on
  the queue screen and §Add a random album. musicindex ADR 0166, 0169, 0171 and 0174 give the shared rules.
- Status: done. The human visual checks are open.

## Goal

The large button of a page has three actions and a setting. **Shuffle** is on each page with that button, on the page of
a group of singles and on the queue screen. The queue screen has a bar with **Add a Random Album**.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Queue events, start rule, shuffle order and random album | reuse | Vendor/musicindex-ffi | |
| Action row and large button | extend | Rainbrook/PageHeaderView.swift | The button gets the menu and the setting. |
| Queue calls of the player | extend | Rainbrook/RadioPlayer.swift | The calls give the new event fields. |
| Addition to Queue with a pill | extend | Rainbrook/MoreSheet.swift | The Play button gives the playback state. |
| Undo pill | extend | Rainbrook/UndoPillView.swift | The pill of the random album shows a cover. |
| Cover view | reuse | Rainbrook/Artwork.swift | |
| Glyphs of the queue actions | reuse | Rainbrook/Core/PageMenuGlyph.swift | |
| Setting store | extend | Rainbrook/Core/QueueSettings.swift | It keeps the other queue setting. |

## Files to read

- `AGENTS.md`, ADR 0034, and the generated Swift API in `Vendor/musicindex-ffi/` (`QueueEvent`, `QueueResult`,
  `PlaybackQueue`, `ShuffleKey`, `shuffleOrder`, `AddedTo`, `LibraryModel.randomAlbum`).
- The Swift examples in `~/build/musicindex-lib/ffi/tests/swift/`.
- `Rainbrook/QueueView.swift`, `Rainbrook/UndoCenter.swift`, `Rainbrook/Core/UndoPills.swift`,
  `Rainbrook/Core/ActionMessage.swift`, `Rainbrook/LibraryModel.swift`, `Rainbrook/SinglesPageView.swift`,
  `Rainbrook/BrowserPages.swift`, `Rainbrook/PrivateReleasePage.swift`, `Rainbrook/PersonalPlaylistPage.swift`,
  `Rainbrook/PlaybackSettingsView.swift`.

## Steps

Write no queue rule and no order rule in Swift. musicindex-lib holds them.

1. **Setting.** Add `PlayButtonAction` (`play`, `playNext`, `addToQueue`, a `String` enum) to `Rainbrook/Core/` with its
   text and its glyph. **Play** has the glyph `play.fill`. The other two take the glyph from `PageMenuGlyph`. Add
   `QueueSettings.playButton` with the default `play`, also for an unknown stored text. The views read the same key with
   `@AppStorage`, so a change applies immediately on each page.
2. **Settings screen.** Add the picker **Play button** after **At end of queue**, in the form of that picker, with the
   line of ADR 0034 item 7 and the identifier `playButtonPicker`.
3. **Large button.** `PageActionRow` gets `play: (PlayButtonAction) -> Void`. The button is a `Menu` with a
   `primaryAction`. A tap does the action of the setting. A long press shows the three actions in the sequence Play,
   Play Next, Add to Queue, with a fixed menu order. The button has the text and the glyph of the setting. It keeps the
   present look, the present spinner and the present disabled state, and it opens no menu when it is disabled. Add an
   accessibility action for each of the three, so that VoiceOver needs no long press. The text must not be cut on a
   small phone. Give the button the identifier `pagePlayButton`. The button "Play N Singles" stays a plain button.
4. **Player.** `playContext` gets a parameter that sets `clearUpNext` (default `false`) and gives the removed items.
   Only the Play button, **Shuffle** on a page and "Play N Singles" set it. `playNext` and `addToQueue` with a list get
   a parameter for a start when nothing plays. With it, they send `startIfIdle: state`. For the result `play(item:)`,
   start the item in the same way as `playRow`. Share that code. ⋯, a row, a slide and a selection send no state. Add
   `shuffleUpNext()` with a new random seed, `canShuffleUpNext`, and the feed GUIDs of the queue. Update the last two
   only when the rows change, also after the read of the stored queue.
5. **Pages.** The three pages with `PageActionRow` do the three actions with the tracks that **Play** starts on that
   page. An artist page loads its tracks first. Removed items show the pill of **Clear** (`removedFromQueue`), and an
   empty list shows no pill. **Play Next** and **Add to Queue** use `addToUpNext`. When the result is a start, show no
   pill. Use one shared function for the start of a page with the clear and the pill.
6. **Shuffle order.** Replace each call of `shuffleOrder(count:seed:)`. Make one function that gives a list of
   `QueueItem` in the mixed sequence. Its key is `ShuffleKey(artist: item.artist, release: item.feedGuid)`.
7. **Singles page.** "Play N Singles" clears **Queue** with the pill. Add the round **Shuffle** button of
   `PageActionRow` at the left, with the large button in the center. Share the code of the round button. **Shuffle** is
   not available while the page loads the tracks.
8. **Queue header.** Add the text button **Shuffle** at the left of **Clear**, 44 points high, with the identifier
   `queueShuffleButton`. It shows with **Clear**, and it is disabled when `canShuffleUpNext` is false. The header must
   not cut its text with large text: use `ViewThatFits` or a second line.
9. **Random album bar.** Put a bar below the list in `QueueView`, outside `.undoPill(priority: 2)`, so that the pill
   floats above the bar and the bar does not move. Its button has the label **Add a Random Album** with the symbol
   `dice`, a full-width target of 44 points or more, `.background(.bar)` and the identifier `addRandomAlbumButton`. Hide
   the bar in Select mode. For the state, call `randomAlbum` with the seed 0 and disable the button for nil. Do that
   only when the feed GUIDs of the queue or the Library change. For a tap, use a new random seed, make items with new
   identities from the tracks of the release, and send `addToQueue` with no state.
10. **Pill.** After the tap, send an addition with `.upNextAlbum(title:)`, `selected` and `added` equal to the number of
    tracks, and the undo `addedToUpNext`. The pill shows the cover of the release (32 points, not read by VoiceOver).
    Keep the cover with the undo data of that pill number, so that a different pill shows no cover.
11. **Texts.** Use the words of ADR 0034. Follow the two steps for texts in `AGENTS.md`. The French texts are in rows
    432 to 435 of `../../musicindex/docs/glossary.md`. **Shuffle** is "Aléatoire", as now.
12. **Tests.** Update each test that builds a queue event. Add Core tests: the setting (default, each value with its
    text and glyph, an unknown text), the mixed list has each item one time, the undo of a start that clears
    **Queue**, the start result of the two additions, and the cover of the pill of the random album.

## Limits

- Do not commit. Do not change `docs/adr/`, `AGENTS.md`, `scripts/` or `Rainbrook/Core/CachedDownload.swift`.
- Write comments and texts in Simplified Technical English (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`).
- `/tmp` is memory. Put large files in `.build/`. Delete your temporary files.
- Start no simulator.

## Acceptance criteria

Mechanical:

- `swift test` passes.
- `scripts/check.sh` passes, with `APPIMAGE_EXTRACT_AND_RUN=1`.
- No Swift code decides if playback starts, which album the bar adds or in which sequence tracks play.

Visual: the items of ADR 0034 §Visual for these four sections, for the operator on an iPhone.
