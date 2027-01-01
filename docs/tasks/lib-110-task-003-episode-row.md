# Library Pin 110a0a3 Task 003: The Episode Row Has Three Lines

musicindex ADR 0178 R-EPISODEROW-1 to R-EPISODEROW-4 own the episode row. Task 002 already draws the lines of the crate.
This task gives the episodes their own layout and the look of each listening state.

Read these documents first:

- `/home/citizen/build/musicindex/docs/adr/0178-*.md`, the rules R-EPISODEROW-1 to R-EPISODEROW-4.
- `/home/citizen/build/musicindex-lib/api/README.md`, the section "Row lines".
- `/home/citizen/.agents/skills/asd-ste100/SKILL.md`, before you write a comment.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Shared row label | extend | Rainbrook/ListControls.swift | It draws each release row and each track row. |
| Row layouts | extend | Rainbrook/Core/ItemRow.swift | `TrackRowLayout` names the layouts of a track row. |
| Row line text | extend | Rainbrook/Core/RowLineText.swift | It writes the parts of a line. |
| Cover with bars | reuse | Rainbrook/ListControls.swift | `ArtworkBars` draws the bars on a cover. |
| State icon | extend | Rainbrook/ListControls.swift | `LibraryStatePicture` draws the dashed ring. |

## Work

1. Add one case for an episode to `TrackRowLayout`. The layout comes from the group of the item (podcast) in the lists below,
   not from the text of a line. For a `LibraryTrack`, use `isEpisode`. It is also true for a private episode.
2. Use the layout in these lists:
   - the Library segment **Episodes** and the page of a show in the Library.
   - the show page of a podcast. Its episodes then have no number column.
   - each episode in Search, also in **In your Library**, and each episode in Browse.
   The queue, **Next from**, History and the playlist rows keep their layout, also for an episode. Music rows do not change.
3. The layout has these parts, from left to right: the cover of 54 pt, the lines, the state icon, ⋯.
   - The title has a maximum of two lines, with the explicit mark after it. At an accessibility text size it has no limit.
   - The crate gives the other lines. The line with the show name has one text line and ends with "…". The line with the
     date and the duration is never cut. At an accessibility text size, no line has a limit.
   - The lines have the muted color. A reason such as "Waits for Wi-Fi" has its own line after them, as now.
   - On the row that plays now, `ArtworkBars` is on the cover and the title has the accent color, also for a played episode.
4. Draw the listening state from `RowListeningLook` of the crate. The app makes no rule of its own.
   - `progress`: a line of 4 pt at the lower edge of the cover. A dark track has the full width, and the filled part has the
     accent color. The line has no spoken text and stays inside the corners of the cover.
   - The part `TimeLeft` has the accent color.
   - `played`: the title has the muted color. The part `Played` has the accent color, with the SF Symbol `checkmark` before the word in the
     size of the text. VoiceOver reads only the word.
   - A row of the crate (`SearchListRow`, `FeedPageRow`) has the field `listening`. A row that the app makes calls
     `rowListeningLook(item:)`. Each episode is Not started now, because the store of plays does not exist.
5. The dashed ring of **Queued** has the weight and the color of the down arrow of **Downloaded**. Draw the ring with the same
   stroke weight as the arrow. The arrow does not change.
6. Delete each helper that nothing uses after the change.

Do not add **Hide Played**, **Mark as Played**, a store of plays or a stored position.

## Acceptance criteria (mechanical)

1. A Core test gives the layout of an episode for each list of item 2 of "Work". It gives the other layout for the queue, History
   and a playlist.
2. A Core test gives the title lines, the line limits and the cover size of the episode layout.
3. A Core test makes a `RowItem` with each `RowListening` case. It reads the progress, the played fact and the parts "time left" and
   "Played", with the accent mark that the view reads. It includes a started episode with no duration.
4. A test finds that an episode row has no number and no duration column.
5. `APPIMAGE_EXTRACT_AND_RUN=1 scripts/check.sh` passes.

## Acceptance criteria (visual, the main session examines them on the simulator)

1. Each list of item 2 shows the three lines at the default text size and at an accessibility text size. A show page has two lines.
2. The dashed ring is as heavy and as bright as the down arrow.
3. A SwiftUI preview shows an episode of each listening state. A person cannot see the started state and the played state in the
   app before the store of plays exists.

## Rules for the delegate

- Keep the change small where a small change is sufficient. Add no option that no row uses.
- Do not commit, push or stage. Leave the change in the working tree and report it.
- Do not change the sign of an item in the Library, the follow icons or the Live rows. Task 004 owns them.
- Do not change `docs/` or `AGENTS.md`. The main session changes them.
- Put no file larger than 100 MB in `/tmp`. Delete your temporary files at the end.
