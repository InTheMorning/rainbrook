# Video Task 002: The Controls Of The Full Screen Video

This task adds the playback controls to the full screen video. The owner is musicindex ADR 0165 R-VIDEO-2, and
[ADR 0058](../adr/0058-the-tabs-settings-live-tab-pages-player-and-boost-sheet.md) items 97 to 100 give the form in
this app. Operator choice, 2026-12-24, relayed by the orchestrator session: "the play/pause/seekbar should appear on
touch and disappear some time later".

Read `Rainbrook/PlayerVideo.swift` and `Rainbrook/PlayerView.swift` first. Do not use `AVPlayerViewController`: its
controls pause the player without `RadioPlayer`, and the app then starts the recovery of a drop.

## Work

1. Move the main control button, `trackSeekRow` and `windowRow` of `PlayerView` into views of a new file
   `Rainbrook/PlayerTransport.swift`. `PlayerView` and `FullScreenVideo` use the same views. Do not copy the code. The
   player screen does not change its look, its identifiers or its behavior. The size of the button is a parameter.
   Each view tells its parent when a drag of the seek bar starts and ends.
2. `FullScreenVideo` gets the `RadioPlayer`, and shows these controls above the picture:
   - **Close** at the top left, as now.
   - The main control in the center: play, pause or stop, from the same model as the player screen.
   - The seek bar with its times at the bottom, on a dark gradient. A track has the row of the track. A live source with
     a window has the row of the window. A source with neither has no bar.
   - All controls are white, also in the light theme, and stay in the safe area in portrait and in landscape.
3. The controls show when the full screen opens. A tap on the picture hides them, and the next tap shows them again.
4. The controls hide 3 seconds after the last touch, but only while the item plays. They stay during a drag of the seek
   bar, while the item is paused or connects, and while VoiceOver or Switch Control is on. Play and a seek start the
   time again.
5. A pure value type in `Rainbrook/Core/` holds the rules of items 3 and 4. Its events are the open, a tap, a use of a
   control and the time. A change of the drag, of the play state and of the assistive state are also events.
   The view has only one task that waits for the deadline of this type.
6. The controls fade. With Reduce Motion, they change with no animation.
7. VoiceOver reads **Close**, the main control and **Position** with their current labels. Hidden controls are not
   accessibility elements and take no touch. No new shown text is necessary.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Full screen video | extend | Rainbrook/PlayerVideo.swift | It shows the controls. |
| Player controls | extend | Rainbrook/PlayerView.swift | Its button and seek rows move to a shared file. |
| Player | reuse | Rainbrook/RadioPlayer.swift | It has the play, pause and seek functions. |
| Visibility rules | new | Rainbrook/Core/VideoControls.swift | Searched Rainbrook/ and ~/build/musicindex-lib for a hide timer of controls. No code has one. |

## Acceptance criteria (mechanical)

Core tests in `Tests/RainbrookCoreTests/VideoControlsTests.swift`:

1. The controls show at the start and hide at 3 seconds while the item plays.
2. A tap hides them and a second tap shows them, with a new time of 3 seconds.
3. They do not hide while the item is paused or connects, during a drag, or with the assistive state on. After the end
   of each of these states, they hide 3 seconds later.
4. A use of a control starts the time again.

## Visual checks

The main session does these checks in the simulator: the controls show, hide and show again, pause and play work, and a
seek moves the picture. A person does them on an iPhone, in landscape and with VoiceOver.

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
