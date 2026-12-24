# Source Task 001: The Source Line And The Source Menu

This task adds the source line below the artist of the player, and the menu with the groups **Formats** and
**Versions**. The owner is musicindex ADR 0165 R-SELECT-1 to R-SELECT-5
(`/home/citizen/build/musicindex/docs/adr/0165-the-phone-apps-show-video-and-let-the-listener-select-a-source.md`).
Read these rules first. The crate work is `/home/citizen/build/musicindex-lib/docs/tasks/media-source-task-001.md`.

The pin in `scripts/build-musicindex-ffi.sh` is changed and the binding is built. Do not build the binding again.
A **format** is the same recording in a different file. A **version** is a different recording, for example an
instrumental.

## Work: the read

All paths are in `Rainbrook/` when no folder is given.

1. `MusicIndexAPI.trackValue` gives the same answer bytes to `boostReadTrackValue` and to `readTrackMedia`. It returns
   the two results. A fault in one result does not remove the other. The read already occurs for each play of an index
   track, also with no wallet. Do not add a second request.
2. `BoostModel.startOnDemandPlay` gives the `TrackMedia` with its play ID to `RadioPlayer`. The player ignores media of
   a play that is not the current play. The media changes only the selection list. It does not change the source that
   plays, its trial or the stored queue item. The playback does not wait for the read.
3. A private feed has no read. Its list comes from the candidates and the versions of the queue item.

## Work: the player

4. `RadioPlayer` keeps the URL text of the current `SourceAction.try`, in the form that the crate gave. An HLS stream
   can play a variant with a different URL, so do not use `currentStream` for this. It is nil for a downloaded file, a
   stop and a failed state.
5. `RadioPlayer` gives the `SourceSelection` of `sourceSelection(...)` for the current item, with
   `TrackSources.playableTypes` and `appLanguage`. A queue item is `.track`, a live item and a station from a feed are
   `.liveItem`, and a typed station is `.typedStation`. Calculate it when an input changes, not at each position update.
6. A new function selects an entry. It makes a `SourceTrial` from `selectedCandidates(...)` with the usual candidates
   and the `candidate` of the entry. Never give the versions as candidates. It uses the path of `startNextSource`, so
   the audio session, the play ID and the queue item stay. A selection of the current entry has no action.
7. The start position comes from `selectionStart(...)` with the stored position of the main recording. Nil means the live position. A track starts at the given
   position, and its duration reads again.
8. While a version plays, the app does not store its position in the queue item. The stored position stays the position
   of the main recording at the selection. When the version fails and the trial gives a usual candidate, that
   candidate starts at the stored position.
9. The next play of the item uses `startTrack` or `play` with no change, so it has the usual order. Do not store the
   selection.
10. A selection from a downloaded file plays from the network, and the file stays.
11. A selection while the item is paused starts the playback of the selected entry.
12. A change of the source is not a new play. The play ID stays, so the app sends no second automatic boost.
13. A station or a live item resolves the HLS variant of a selected version before it starts, as `play` does for the
    candidates.

## Work: the alternate stream

14. Remove `usingAlternateStream` and the text "Alternate stream" of `PlayerView.swift`. The text of the station editor
    stays. `TrackInfoModel.alternateStreamStarted` must still run after each change of the source of a station or a live
    item, also after a selection (ADR 0054 item 18). Give it an event, not a state.

## Work: the line

15. Below the artist line, `PlayerView.swift` shows the source line when `showsControl` is true. It is a `Menu` with the
    text `currentLabel` and the symbol `chevron.up.chevron.down`, in the secondary text color. It has a touch target of
    44 points and does not move the controls below it. The identifier is `sourceLine`.
16. The menu has two sections with `formatsTitle` and `versionsTitle`. A group with no entry has no section. The
    current entry has a check mark: use a `Picker` or a `Toggle` in the menu, so that VoiceOver reads the state.
17. When `showsControl` is true and `currentLabel` is nil, a downloaded file plays. The line shows the text
    "Downloaded" of the crate (`download-downloaded` in `language/texts/en.ftl`), and no entry has a check mark. Use the
    function that gives the label of the state icon. If no function gives this text alone, stop and report it.
18. The line is one `Equatable` view, as `PlayerInfoMenu` is, so that a position update does not close the open menu.
19. All labels and titles come from the crate. Make no new text.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Track value read | extend | Rainbrook/Core/MusicIndexAPI.swift | It gives two results from one answer. |
| Source trial | extend | Rainbrook/Core/TrackSources.swift | It gives the URL text of each source. |
| Player | extend | Rainbrook/RadioPlayer.swift | It keeps the list and starts a selected source. |
| Player screen | extend | Rainbrook/PlayerView.swift | It shows the line. |

## Acceptance criteria (mechanical)

Each one is a Core test in `Tests/RainbrookCoreTests/`. Put the logic of the list, the selection and the start position
in a Core type, so that a test can reach it.

1. One answer with `source_enclosures` gives the value and the media. An answer with no value block gives the media.
2. Media of an earlier play does not change the list of the current play.
3. The list marks the URL of the current source, also after a failure gives the next source.
4. A selected format starts at the play position, a selected version at 0, and a live item gives the live position.
5. After a selected version fails, the next source is the first usual candidate, and its start is the stored position.
6. The next play of the item starts with the usual first candidate.
7. A typed station with two addresses and an item with one entry show no line.
8. A downloaded file gives a list with no current entry.

## Visual checks

The main session does these checks in the simulator: the line, the open menu with the two groups, a selection of a
format and of a version, and no line for an item with one source.

## Rules

- Read `AGENTS.md` first. Write comments and text in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`). Use few comments.
- `docs/adr/0042-search-reads-the-shared-query-text.md` and `docs/runbooks/iphone-setup.md` have changes of a different
  session. Do not change them. Do not change an ADR.
- Do not commit. Put temporary files of more than 100 MB in `.build/`.
- Checks: `swift build --build-tests`, `swift test`, `python3 scripts/check-strings.py`, and
  `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` for the app target. If the last command cannot run in your sandbox, say
  so in the report. The main session then runs it.
- Report each choice that this packet did not make, and each check with its result.
