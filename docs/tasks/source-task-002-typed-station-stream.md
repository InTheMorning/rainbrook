# Source Task 002: The Selected Stream Of A Typed Station

A typed station with two streams shows the source line and its menu. The app gives the selection to the crate, and the
crate stores it. The next Play starts with the selected stream.

These musicindex rules are the owners:

- ADR 0165 R-SELECT-1 item 6, R-SELECT-3 item 3, R-SELECT-5 item 3 and R-SELECT-6 items 1 to 7.
- ADR 0140 R-STATION-3 item 4.

The rules are in musicindex commit `25063dd`. Read them in `/home/citizen/build/musicindex/docs/adr/`. The crate work is
`/home/citizen/build/musicindex-lib/docs/tasks/media-source-task-003.md`.

A **typed station** is a station whose addresses the listener typed. A **station from a feed** reads a feed.

**Start condition.** The main session changes the pin in `scripts/build-musicindex-ffi.sh` and builds the binding. Do
not build the binding again. The pin and all work of this packet go into one commit. With only the new pin, **Save** of
the editor can store the two addresses in the incorrect sequence.

The names `StationEvent.selectStream(id:candidate:)`, `StationRow.stream` and `StationRow.alternateStream` are the
planned names of the crate. The main session corrects them here if the pin has different names.

## Facts

- After a selection, `candidates` of `StationRow` and of `StationPlay` have the selected stream first. The entries of
  the menu keep the sequence of the editor fields.
- The crate gives the two labels, "Stream" and "Alternate stream". The app adds no text.
- Row taps, Siri and the widget get the candidates from the crate. The app does not sort them.
- `RadioPlayer` compares `activeURL` with the first candidate in two locations. The first is the resume of a paused
  station (near line 674). The second is a Play of the station that already plays (near line 1002).

## Work

All paths are in `Rainbrook/` when no folder is given.

1. `StationEditorView.swift:31`: read the two fields from `station?.stream` and `station?.alternateStream`. Do not read
   them from the candidates.
2. `Core/TrackSources.swift`, `PlayerSources.select`: remove the condition that refuses `.typedStation`. The condition
   for the current entry stays.
3. `RadioPlayer.selectSource`: after a permitted selection of a typed station, do these two steps. No other path does
   them. A failure that starts the other stream does not do them (R-SELECT-6 item 4).
   - Send `selectStream` with `activeStationID` and the `candidate` of the entry through `StationsModel.shared.send`.
     The playback does not wait for the result.
   - Set `activeURL` to the first source of the selected candidate. Without this step, a tap on the row that plays
     starts the stream again, and a resume does the same.
4. Put the decision of step 3 in `PlayerSources`, so that a test can reach it. For example, `select` also gives the
   station event, or nil for each other item. A live item and a station from a feed give nil (R-SELECT-6 item 7).
5. `StationsSection.swift:72`: the host below the name comes from `station.stream`. The row text then does not change
   with a selection.
6. `Core/InfoMenu.swift`: **Copy Stream URL** keeps `candidates.firstSource`, which is now the selected stream. Change
   the comment, because "its first stream source" is no longer correct.
7. Add the new fields to each `StationRow(...)` of the tests.

## Records

The main session changes these texts in the same commit:

- Rainbrook ADR 0054 items 10, 16 and 17, and ADR 0058 item 111 with its "Revised" line and its "Uses" line.
- `AGENTS.md`, the paragraph about the source line.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Source list and trial | extend | Rainbrook/Core/TrackSources.swift | It refuses a typed station now. |
| Player | extend | Rainbrook/RadioPlayer.swift | It gives the selection to the crate. |
| Station events | reuse | Rainbrook/StationsModel.swift | `send` keeps the sequence of the events. |
| Station editor | extend | Rainbrook/StationEditorView.swift | It reads the two fields of the row. |
| Source line and menu | reuse | Rainbrook/PlayerView.swift | It draws each selection list of the crate. |

## Acceptance criteria (mechanical)

Each one is a Core test in `Tests/RainbrookCoreTests/`.

1. A typed station with two candidates gives a control and the entries "Stream" and "Alternate stream", in this
   sequence. This is also true when the candidate of the alternate stream is first. The test replaces the typed station
   part of `testTypedStationAndItemWithOneEntryHaveNoLine`.
2. A typed station with one candidate gives no control.
3. A selection of the alternate stream gives a trial that starts with it. The other stream is next in the trial.
4. That selection gives the event `selectStream` with the station ID and the candidate. A selection of the current entry
   gives no trial and no event.
5. When the selected stream fails, the check mark goes to the other entry, and no event occurs.
6. A selection of a live item, of a station from a feed and of a track gives no event.
7. A `StationStore` test sends `selectStream`, makes a new store from the same file and sends Play. The alternate stream
   is the first candidate. `stream` and `alternateStream` of the row keep their meaning.

The editor has no Core type. The last review examines step 1, and visual check 3 shows the result.

## Visual checks

The main session does these checks in the simulator.

1. ADR 0165 check 9: play a typed station with two streams and select "Alternate stream". Stop, then play. The line
   shows "Alternate stream". Close the app fully, open it and play. The line shows the same words.
2. After the selection, tap the row of the station that plays. The sound continues with no new start.
3. After the selection, open the editor of the station. The two addresses are in their fields. Save with no change, and
   open the editor again. The fields are the same.
4. A station with one stream shows no line.

## Choices of this session, open for the operator

- The row of the Live tab shows the host of the first stream, also when the alternate stream is selected.
- **Copy Stream URL** copies the selected stream. The musicindex-lib session recorded the same choice.

## Rules

- Read `AGENTS.md` first. Write comments in Simplified Technical English
  (`/home/citizen/.agents/skills/asd-ste100/SKILL.md`). Use few comments.
- Do not change an ADR or `AGENTS.md`. Do not commit. Put temporary files of more than 100 MB in `.build/`, and delete
  your temporary files at the end.
- Checks: `swift build --build-tests`, `swift test`, `python3 scripts/check-strings.py` and
  `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build`. If the last command cannot run in your sandbox, say so.
- Report each choice that this packet did not make, and each check with its result.
