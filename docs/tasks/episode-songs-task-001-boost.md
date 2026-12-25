# Episode Songs Task 001: The Boosts Of The Songs Of An Episode

An on-demand episode with value time splits pays the song that plays. This is packet 1 of
[the plan](../plans/2026-12-25-episode-songs.md), with rules 1 to 8. Packet 2 changes the shown song, **Previous** and
**Next**.

Owners: ADR 0047 §Auto-boost of an on-demand item, §The value of an on-demand item, §The signals and §Manual boost,
musicindex ADR 0114 R-AMOUNT-4 and musicindex ADR 0146 R-BOOSTSONG-2 and R-BOOSTSONG-3. The crate work is
`docs/tasks/episode-songs-task-001.md` of musicindex-lib, commit `d3ffe0c`. The pin is that commit.

Rules 1, 2 and 7 of the plan replace the times and the range end in ADR 0047. The main session changes the ADR. This
difference is not a cause to stop.

## Terms

- **Split**: one `podcast:valueTimeSplit` of the episode.
- **Song visit**: the time from the entry into a song to the exit. The counter gives each visit its own play identity.

## Work

1. **Runner.** Run the effects of `EpisodeSongs` with `ListRunner`. Add an adapter that conforms to `CrateList`, as
   `StationIO` does. `EpisodeSongs` is a class with a lock, so the main actor reads its results directly. The stream
   `views` tells the model that a read ended. Send `.nodeOptions` before `.open`, with `readNodeOptions` of
   `MusicIndexClient`. Do not send `.appPaused`, because the audio and the auto-boost continue on a locked phone.
2. **Core model.** Put the logic that needs no Apple framework in one new type in `Rainbrook/Core/`, with tests. For each
   play, it holds the `EpisodeSongs` and the song visits that wait. It gives these results:
   - the ranges for the counter
   - the manual result for a position: a target with its show and its note, reading, or failed
   - the payment of a song visit, after the read of that song ends
   - the heart inputs for the current song
3. **Start.** `BoostModel.startOnDemandPlay` makes the songs after the value read when `value.splits` is not empty. A nil
   result of `newEpisodeSongs` keeps the behavior of today. Send the ranges to the player one time. The player sends
   `.songs(itemId:ranges:)` to the counter.
4. **Moments.** `RadioPlayer.updatePlays` gets a list. Send each `.songLeft` and each `.left` to `boostMoments`, in
   sequence, at each call of `updatePlays`. Today three calls ignore the result. The queue item of a moment is the item that
   played, also when a new item starts.
5. **Position.** Send `.position` to the songs at each position of the player and after a seek. Calculate the manual target
   again at the same time, also for a seek during a pause. Publish only a changed value.
6. **Auto-boost of a song.** For `.songLeft(split, moment)`, give `moment.playId` to `songPayment`:
   - `.known`: use `boostDecideOnDemand` with the payload and `isKnownSong: true` for the permission. The override
     target is the release target of the play, as today.
   - `.reading`: keep the moment. Ask again after the read, also when the play ended before that.
   - `.unknown` and `.failed`: no auto-boost.
   Read the settings at the moment, as `onDemandMoment` does. The title and the artist in the history and in the result line
   are those of the song. Each visit can pay, so `playValues.moment` must not stop a second song.
7. **Auto-boost of the episode.** When the play has a minimum of one song range, the `.left` moment makes no decision, no
   status text and no result line. Without this rule, it replaces the result of the last song.
8. **Heart and line.** While a song is current, use the count and the length of `currentSong`, `isKnownSong` from the state of
   the song, and "has value" from its read. A song that is reading has the value nil. The play identity of the heart mark
   is the identity of the song visit. Before the first song, no auto-boost can occur.
9. **Manual boost.** The target comes from `EpisodeSongs.boost(position:playId:language:)` when the play has songs.
   - `.reading`: **Boost** is not active.
   - `.failed`: **Boost** stays active, so the listener can open the sheet. The open of the sheet sends `.sheetOpened`.
   - The sheet keeps the position of the time when it opened. When it has no target yet, it shows no title, and **Send** is
     not active. It gets the target after the read. After that, the target of the sheet does not change.
   - The sheet shows the note of the result.
10. **Episode part.** Give `payload.episodePart` to `boostManualPreview` and to each other call that has this parameter.
11. **Record.** The context of an episode boost uses the show of the `EpisodeSongs` result, also when it is nil. It does not
    use the live item, the kept show payload or the station. A song boost of a station does not change.
12. **Life of a play.** Remove the songs of a play after its `.left` moment and after its last waiting song visit.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Effect runner | reuse | Rainbrook/Core/SearchListRunner.swift | `ListRunner` runs each `ListEffect`. |
| Songs of one play | new | Rainbrook/Core/EpisodePlaySongs.swift | Searched `Rainbrook/Core` and musicindex-lib. `EpisodeSongs` has no transport and holds no waiting visit. |
| Value read and node options | reuse | Rainbrook/Core/MusicIndexAPI.swift | `trackValue` gives the splits. |
| Boost model | extend | Rainbrook/BoostModel.swift | It has one value for each play. |
| Player | extend | Rainbrook/RadioPlayer.swift | It expects one counter result. |
| Permission | extend | Rainbrook/Core/BoostOverride.swift | It has no known song. |
| Kept target | extend | Rainbrook/Core/TrackActions.swift | It has no show, note or later target. |
| Boost record show | extend | Rainbrook/Core/BoostShowState.swift | It always selects the show of the stream. |
| Boost sheet | extend | Rainbrook/BoostSheet.swift | It has no note and no wait. |

## Acceptance criteria (mechanical)

Tests in `Tests/RainbrookCoreTests/EpisodePlaySongsTests.swift` prove items 1 to 8 with a test HTTP client and the real
binding. Write them before the code. Extend `BoostShowStateTests` for item 9.

1. The model sends the node options before the open. One batch request reads two songs.
2. A position in a known song gives a target with an episode part. A position between the songs gives the episode.
3. An unknown song gives the episode and the note.
4. A song that is reading gives no target. After the answer, the same position gives the target.
5. A visit that ends during the read gives its payment after the answer, also after the play ended.
6. A failed read gives the failed state. The open of the sheet reads it again, and the target comes.
7. A visit of an unknown song or a failed song gives no payment.
8. A counter with the ranges of the model gives one moment for each of two songs. The two payments have different block GUIDs.
9. The context of an episode boost gives the show of the episode when a station show is kept, and no show for nil.
10. Each earlier test passes. Change `BoostOverrideTests` and other callers only where the binding changed.

## Visual checks

A person examines these items on an iPhone, with Episode 164 of Homegrown Hits:

1. The heart fills during a song, stays full to its end, and starts again with the next song.
2. The boost sheet shows the title of the song and the recipients of the song and of the show.
3. In split 6, the sheet shows the note and the recipients of the show.
4. A song that plays to its end gives one payment and one history entry with the title of the song.

## Choices of this session, open for the operator

- After a failed read, **Boost** stays active and **Send** is gray. A gray **Boost** cannot open the sheet, and the open of
  the sheet starts the new read (rule 5 of the plan).
- An episode with songs gives no result text at its end.
- A song visit with a failed read gives no auto-boost.
- When the read fails again while the boost sheet is open, the sheet shows no text about the failure.

## Review findings with no change

- When the episode value arrives late, a song that ended before it gives no auto-boost. The app can miss an auto-boost.
- A song visit can wait through a failed read and a new read. Then it gives one payment to the correct recipients.
- The app does not compare the GUIDs of the episode value with the request. The node owns the recipients of each item.
- An auto-boost of an album track, or of an episode with no remote split, that starts after a change to a station can
  name the station in its record. This defect is older than this packet.

## Rules for the delegate

- Read `AGENTS.md`, `/home/citizen/.agents/skills/asd-ste100/SKILL.md` and
  `/home/citizen/.agents/skills/swiftui-specialist/SKILL.md` if it exists. Write comments in Simplified Technical English.
- The binding is in `Vendor/musicindex-ffi/MusicIndexFFI/MusicIndexFFI.swift`. Do not edit `Vendor/`, `docs/`, `AGENTS.md`
  or the pin. A new text follows the `Localizable.xcstrings` steps in `AGENTS.md`.
- Run `swift build` and `swift test`. The app files need an iOS build: run
  `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` and correct each compiler error.
- Do not commit. Do not put large files in `/tmp`. If a step is not possible, stop and report it.
