# Source Task 003: The Group Quality Of The Source Menu

The source menu of a station and of a live item has the group **Quality** with the variants of the HLS source.

Owners: musicindex ADR 0165 R-SELECT-7, ADR 0140 R-STATION-3 item 5 and ADR 0150 R-SOURCEORDER-2 item 6 (musicindex
`76eb599`). The crate work is `docs/tasks/media-source-task-004.md` of musicindex-lib, commit `be8b444`. The pin
is `06b5e66`, which contains that commit. The Rainbrook
owners are ADR 0020 §Stream quality, ADR 0054 items 22 to 24 and ADR 0058 items 111 and 124.

The main session wrote this code, because each changed part needed a line by line examination of `RadioPlayer`.

## Work

1. `Core/TrackSources.swift`: `PlayerSources` holds one `Quality` for each play. It gives the playback of a source, the
   menu, the event of a selection and the next source after a failure.
2. `RadioPlayer.swift`: the read of a source at Play gives the list of the variants, not one selected variant. The crate
   gives the variant and the URL each time that a source starts.
3. `RadioPlayer.swift`: the read of the target duration starts together with the item. The playback does not wait for it.
4. `PlayerView.swift`: the menu draws the third group.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Source list and trial | extend | Rainbrook/Core/TrackSources.swift | It has no quality state. |
| Player | extend | Rainbrook/RadioPlayer.swift | It keeps only one variant of each source. |
| Source line and menu | extend | Rainbrook/PlayerView.swift | It draws two groups. |
| Station events | reuse | Rainbrook/StationsModel.swift | `send` stores the bandwidth. |
| Stream quality setting | reuse | Rainbrook/Core/StreamQuality.swift | It gives the usual maximum. |

## Acceptance criteria (mechanical)

`PlayerSourcesTests` checks items 1 to 8. `StationAdapterTests` checks item 9.

1. A typed station with one HLS source of two variants shows the source line and the group **Quality**.
2. A track and a source with no variants show no group.
3. A selection starts the same source again. Only a typed station gives an event with the bandwidth.
4. A stored bandwidth is the maximum of the next Play.
5. After a selected variant fails, the usual quality of the same source is next, then the next source.
6. A different format ends the selected quality of a live item, and not of a typed station.
7. A separate audio playlist gives the master URL and a maximum bitrate.
8. After a stored variant failed, a selection of **Usual quality** removes the value and starts nothing.
9. The store keeps the bandwidth of a typed station after the app starts again.

## Visual checks

1. ADR 0165 check 10 on an iPhone.
2. Before a release: a video stream with a separate audio playlist has sound and a picture, with **Usual quality** and
   with a selected variant. In the simulator, the picture showed for both, with an Apple test stream from local answers.
   The simulator check did not examine the sound.

## Choices of this session, open for the operator

- The seek bar of an HLS station can show a moment after the sound starts. The playback does not wait for the read of
  the target duration.
