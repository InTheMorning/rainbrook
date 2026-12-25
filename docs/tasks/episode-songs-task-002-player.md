# Episode Songs Task 002: The Song That Plays, Previous And Next

The player and Now Playing show the song of an episode, and **Previous** and **Next** go to the songs. This is packet 2 of
[the plan](../plans/2026-12-25-episode-songs.md), with rule 9. Packet 3 adds the song list and the marks of the seek bar.

Owners:

- ADR 0035 §The sources, §The songs of an episode items 1 to 6 and §The lock screen
- ADR 0058 items 49 and 51
- ADR 0049 for the cover

The crate work is `docs/tasks/episode-songs-task-001.md` of musicindex-lib, commit `33277a0`.

The main session changes the ADR. In ADR 0035 item 1, a song starts at `start_time` with its fraction. This difference is
not a cause to stop.

## Work

1. **Core.** Add a `@MainActor` protocol for the player to `Rainbrook/Core/EpisodePlaySongs.swift`, because
   `EpisodePlaySongs` is generic. `EpisodePlaySongs` conforms to it. It gives:
   - `ranges`
   - `shownSong(at:)`, from `EpisodeSongs.shownSong(position:)`
   - `previousPosition(from:)`, from `EpisodeSongs.previous(position:)`
   - `nextPosition(from:duration:)`, from `EpisodeSongs.next(position:)`. It is nil when the crate gives none, and when the
     start is at or after the known duration. Nil means the next item of the queue.
2. **Transport source.** `TransportSource.onDemand` gets the parameter `hasSongs: Bool?` with no default value. Correct its
   comment. `leadingControl` gives `.previous` and `trailingControl` gives `.next` for `.episodeSongs`.
3. **Songs in the player.** `BoostModel.onEpisodeRanges` gives the songs object in the place of the ranges. `RadioPlayer`
   keeps the songs with the ID of their queue item.
   - `hasSongs` is true only while the current queue item has that ID and `ranges` is not empty. Else it is nil.
   - Do not use `hasSongs` of a Library track here. The app does not read the songs of a private feed.
   - Set `transport` again when the songs arrive and when the current item changes.
4. A pause, a stop and a new start of the same item keep the songs. A different current item removes them. Do not keep the
   songs of an old item in memory.
5. **Previous and Next.** For `.episodeSongs`, `previousTrack()` seeks to `previousPosition`. It does not change the queue.
   `nextTrack()` seeks to `nextPosition`, or else calls `startNextItem()`. Use `seekTrack(to:)` and `currentTrackPosition`,
   so that a second tap during a seek measures from the target of the first seek.
6. **Shown song.** `RadioPlayer` publishes the shown song (`EpisodeSongDisplay?`). Calculate it again at each of these events,
   and publish only a changed value:
   - a position of the player, a seek, and a seek while no audio item exists
   - a stop, and a change of the current item
   - the songs arrive, and a read of the songs ends (the closure that `songs.start` calls)
7. **Lines.** In `TrackInfoModel.updateLines`, an on-demand item with a shown song gives the title and the artist of the song.
   A missing artist gives no artist line. Do not show the artist of the episode there. Update the lines when the shown song
   changes. `boost.selectedPlay` keeps the title and the artist of the item.
8. **Cover.** With a shown song that has an image, the player loads that image as a `Cover` with the source index. When the
   song has no image, or its load gives no image, the player shows the cover of the item. When two songs have the same
   image URL, do not load it again. A late result for an older song or item is ignored.
9. **Now Playing.** `RadioPlayer.updateNowPlaying` uses the title and the artist of the shown song. The elapsed time and the
   duration stay those of the episode.
10. **Info menu and Library icon.** They keep the identity of the queue item (ADR 0058 item 51). `infoMenuInput` gives the
    title of the item as `trackTitle` for an on-demand item, because the links of the group are those of its feed.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Songs of one play | extend | Rainbrook/Core/EpisodePlaySongs.swift | It has the crate model, but no shown song and no navigation. |
| Transport source | extend | Rainbrook/Core/TransportControls.swift | It gives nil for the songs of an episode. |
| Player | extend | Rainbrook/RadioPlayer.swift | **Previous** and **Next** know only the queue. |
| Boost model | extend | Rainbrook/BoostModel.swift | It makes the songs and gives only the ranges. |
| Lines and cover | extend | Rainbrook/TrackInfoModel.swift | It shows only the queue item. |
| Side buttons | reuse | Rainbrook/PlayerView.swift | They already call `previousTrack` and `nextTrack`. |
| Cover load | reuse | Rainbrook/TrackInfoModel.swift | `loadPlaybackCover` loads the copy and the original. |

## Acceptance criteria (mechanical)

Write the tests before the code. Items 1 to 5 go in `Tests/RainbrookCoreTests/EpisodePlaySongsTests.swift`, with its test HTTP
client and the real binding. Item 6 goes in `TransportControlsTests.swift`.

1. The songs model gives the known song in its payable range. It gives no song between the ranges, for an unknown song and
   before the read ends.
2. **Previous** more than 3 s after the start of a song gives that start. At 3 s or less, it gives the start of the song
   before it. In the first song and before it, it gives 0.
3. **Next** gives the start of the next song, also between two payable ranges. In the last song it gives nil.
4. **Next** gives nil when the start of the next song is at or after the duration.
5. **Previous** and **Next** give the same positions before the read of the songs ends.
6. An episode with `hasSongs` true has the buttons **Previous** and **Next** and the lock commands next track and previous track,
   with no skip. With nil or false, it has the skips. A music track is a track in each case.
7. Each earlier test passes. Change an earlier test only where a parameter changed.

## Visual checks

A person examines these items on an iPhone, with Episode 164 of Homegrown Hits:

1. The player, the mini player and the lock screen change to the title, the artist and the cover of each song.
2. Between the songs, they show the episode.
3. **Next** and **Previous** go to the songs, in the player and on the lock screen.
4. After the last song, **Next** plays the next item of the queue.

Agent check in the simulator on 2026-12-25, with recorded answers of musicindex and test audio: the player and the mini
player show items 1 to 4 correctly. The simulator shows no media controls on its lock screen, so only the iPhone can
show the lock screen.

## Choices of this session, open for the operator

- The info menu and the Library state icon keep the episode while a song shows. ADR 0058 item 51 names the queue track.
- A song with no image shows the cover of the episode.
- After an app start with a stored queue, the episode has the skips and its own title until **Play**. The app reads the songs
  when a play starts.

## Rules for the delegate

- Read `AGENTS.md`, `/home/citizen/.agents/skills/asd-ste100/SKILL.md` and
  `/home/citizen/.agents/skills/swiftui-specialist/SKILL.md` if it exists. Write comments in Simplified Technical English.
- The binding is in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`. Do not edit `Vendor/`, `docs/`, `AGENTS.md`
  or `scripts/`. This task needs no new text.
- Run `swift build` and `swift test`. Then run `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` and correct each compiler error.
- Do not commit. Do not put large files in `/tmp`. If a step is not possible, stop and report it.
