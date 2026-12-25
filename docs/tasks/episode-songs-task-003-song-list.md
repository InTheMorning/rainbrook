# Episode Songs Task 003: The Song List And The Song Marks

The player shows a button "Song 2 of 19" below the seek bar. The button opens a sheet with the songs of the episode. The
seek bar has one mark at the start of each song. This is packet 3 of [the plan](../plans/2026-12-25-episode-songs.md),
layout B.

Owners:

- ADR 0035 §The songs of an episode items 2, 4, 7 and 11 to 14
- ADR 0058 items 39 and 110
- ADR 0049 for the covers
- musicindex ADR 0141 R-TRACKROW-3 for the bars icon

Operator choices, 2026-12-25: layout B, and the text "Unknown song" for a song that musicindex does not have.

Changed after this packet, 2026-12-25: the crate `musicindex-api` now has the rules of work items 1 and 2 and the texts of
item 8 (musicindex ADR 0117). `EpisodeSongList` keeps the answers of the crate, and the app has no tolerance constant. The
case "The song list gives the current song, the marks and the texts" of musicindex-lib tests criteria 2 to 6.

Operator choices, 2026-12-25, for the rules of the crate:

- In the 0.05 s before a song, a manual boost pays the song before it (ADR 0047).
- A duration of 0 or less is not known. **Next** then goes to the next song.

## Work

1. **Core model.** Add `Rainbrook/Core/EpisodeSongList.swift` with no SwiftUI import. It makes the shown list from
   `[EpisodeSongRow]`, a position and a language:
   - Each row has the split, the start, the title, the artist, the image URL, the time text and the spoken time.
   - A row with the state `.unknown` has the title "Unknown song", and the title is muted.
   - A row with the state `.reading` or `.failed` has no title. It shows its start time.
   - The index of the current song uses the navigation range of ADR 0035 item 2. It is nil before the first song.
   - The button text is "Song 2 of 19". Before the first song, it is "Songs".
   - The fractions of the marks are start divided by duration. A start at or after the duration has no mark. A duration
     that is 0, negative or not finite gives no marks.
2. **Position tolerance.** The current song uses the same tolerance as `shownSong(at:)` (`seekShortfallSeconds`), so a tap
   on a row selects that row. Keep one constant.
3. **Songs of the play.** `EpisodePlayerSongs` gets `rows: [EpisodeSongRow]` from `model.songs()`.
4. **Player.** `RadioPlayer` publishes the rows and the index of the current song. It sets them at the events that already call
   `updateShownSong()`, and it publishes only a changed value. A different current item, a station and a live item give an
   empty list. Do not calculate the rows from the crate in a view body.
5. **Seek row.** `TrackSeekRow` shows the marks in the player and on the full screen video. The button shows only in the player,
   between the two times. It has a touch target of 44 points. The full screen video has no button. The times stay hidden from
   VoiceOver, but the button does not.
6. **Sheet.** The sheet has the title "Songs", the button **Done**, and the heights medium and large. It opens at the current
   song. A tap on a row calls `seekTrack(to:)` with the start of the song, and the sheet stays open. When the list becomes
   empty, the sheet closes.
7. **Row.** The row has the cover, the title, the artist and the start time. It is `ItemRow.height` points high. The current
   song has the bars icon on its cover and a semibold title. At an accessibility text size, the text wraps and the time goes
   below the artist. VoiceOver reads the title, the artist and the spoken time as one button with the trait selected on the
   current song.
8. **Texts.** Add "Song %1$lld of %2$lld" (French "Morceau %1$lld sur %2$lld") and "Unknown song" (French "Morceau
   inconnu") with the steps of `AGENTS.md`. "Songs", "Done" and "Now playing" exist.
9. **Marks.** The marks are not a control and VoiceOver does not read them. Use the inset of the prototype for the thumb of the
   slider.

The prototype is in `.build/p3sim/prototype.patch`, layout B. Use its geometry. Do not copy its launch argument, its layouts A
and C, or its change of `AVPlayerItem(url:)`.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Songs of one play | extend | Rainbrook/Core/EpisodePlaySongs.swift | It does not give the rows of the crate. |
| Player | extend | Rainbrook/RadioPlayer.swift | It publishes only the shown song. |
| Seek row | extend | Rainbrook/PlayerTransport.swift | It has no marks and no button. |
| Cover of a row | reuse | Rainbrook/Artwork.swift | `BrowserArtwork` loads a cover with the source index. |
| Bars icon on a cover | extend | Rainbrook/ListControls.swift | `artworkBars` is private to one row. Share it, do not copy it. |
| Early covers | reuse | Rainbrook/EarlyCoverModifiers.swift | A list loads the covers of its next rows. |
| Time text | reuse | Rainbrook/Core/TrackPlayTime.swift | `playTimeText` and `playTimeSpoken` give the times. |
| Model of the song list | new | Rainbrook/Core/EpisodeSongList.swift | Searched `Rainbrook/Core`, `TrackRowLines` and the crate. None has a start time or marks. |
| Song sheet | new | Rainbrook/EpisodeSongSheet.swift | Searched `QueueView.swift`, `InformationSheet.swift` and `TrackRowLabel`. Their rows have a duration or a payment, not a start time. |

## Acceptance criteria (mechanical)

Write the tests before the code, in `Tests/RainbrookCoreTests/EpisodeSongListTests.swift` and `EpisodePlaySongsTests.swift`.

1. The list gives one row for each remote split, in the sequence of the start times.
2. An unknown song has the muted title "Unknown song". A song that is not read has no title.
3. The index is nil before the first song. Between two payable ranges, it is the index of the last song that started.
4. A position 0.001 s before the start of a song gives that song.
5. The button text is "Songs" before the first song and "Song 2 of 2" in the second song of two songs.
6. A start at or after the duration gives no mark. A duration of 0 gives no marks.
7. Each earlier test passes.

## Visual checks

An agent examines items 1 to 5 in the simulator. A person examines them on an iPhone.

1. The button and the marks show for Episode 164 of Homegrown Hits, and they do not show for a music track.
2. The sheet opens at the current song. A tap on a row plays that song.
3. The row "Unknown song" shows for the seventh split.
4. The marks are at the position of the thumb when a song starts.
5. At the largest text size, the button, the times and the rows show their complete text.

### Agent check, 2026-12-25

The simulator had recorded answers of musicindex.org and a local audio file of 2:45:59.

- Items 1 to 4 agree with the check. For item 1, the item with no songs was Episode 163 without its splits, not a music
  track. The button and the marks did not show.
- Item 5: the button, the times and the rows show their complete text. The bars icon was wider than the cover at the
  largest text size. It now has a fixed size, because the cover has a fixed size.
- The tool cannot read the elements of a sheet above the player. It also cannot read those of **Up Next**. Thus the
  VoiceOver text of the rows has no agent check.
- With the rules in the crate, items 1 to 4 agree with the check again for Episode 164. This check had no item without
  songs, and it did not examine item 5.
- The checks of a person on an iPhone are open.

## Choices of this session, open for the operator

- The current song has the bars icon of the other track lists, not the speaker of the prototype.
- The sheet stays open after a tap on a row.
- Before the first song, the button shows "Songs".
- The full screen video has the marks, but no button.

## Rules for the delegate

- Read `AGENTS.md`, `/home/citizen/.agents/skills/asd-ste100/SKILL.md` and, if it exists,
  `/home/citizen/.agents/skills/swiftui-specialist/SKILL.md`. Write comments in Simplified Technical English.
- Do not edit `Vendor/`, `docs/`, `AGENTS.md` or `scripts/`.
- If you add a Swift file, find out if `Rainbrook.xcodeproj` needs it, and do what the other files do.
- Run `swift build` and `swift test`. Then run `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` and correct each compiler error.
- Do not commit. Do not put large files in `/tmp`. If a step is not possible, stop and report it.
