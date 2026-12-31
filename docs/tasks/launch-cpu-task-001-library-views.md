# Launch CPU Task 001: Fewer Library Views

One launch makes the complete Library view 44 times. With a large Library, each view is slow to read, and most of the
reads occur on the main thread. This task removes the views that nobody uses.

## Measurement before the change

Release simulator build of `73aab96`, one launch for each row. The profiler samples the CPU time from the first
instruction to idle.

| Library | CPU time | Main thread | Views |
| --- | --- | --- | --- |
| 22 tracks | 6.7 s | 4.9 s | not counted |
| 1022 tracks | 26.4 s | 18.0 s | 44 |

The 44 views are 1 in `init`, 13 in `LibraryModel.send`, 15 in `ListRunner` and 15 in `LibraryModel.observeRunner`.
`observeRunner` discarded the view of the runner and made it again.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| List runner | extend | Rainbrook/Core/SearchListRunner.swift | It gets a stream of changes that has no view. |
| Library model | extend | Rainbrook/LibraryModel.swift | It reads the stream of changes. |
| Runner tests | extend | Tests/RainbrookCoreTests/LibraryRunnerTests.swift | They have the network double. |

## Work

1. `ListRunner.changes` gives one signal for a group of changes. The runner makes a view only for a reader of `views`.
2. `LibraryModel.observeRunner` reads `changes` and makes one view for each signal.
3. `ListRunner.perform` gives no signal in `changes`, because `LibraryModel.send` already has the view of that change.
4. `FollowsModel.readFollowedFeeds` sends the clock and the read as one group.

## Acceptance criteria (mechanical)

1. `testChangesGiveOneSignalForAGroupAndMakeNoView` and `testPerformGivesNoChangeSignal` pass.
2. `scripts/check.sh` passes.
3. In one launch with 1022 tracks, the runner makes no Library view. A breakpoint count shows this.

## Measurement after the change

Same method, on 2026-12-31. The table gives each launch.

| Library | CPU time | Main thread | Views |
| --- | --- | --- | --- |
| 22 tracks, first launch | 7.2 s | 5.4 s | not counted |
| 22 tracks, second launch | 7.7 s | 5.3 s | not counted |
| 1022 tracks | 13.0 s | 11.4 s | 13 |

The 13 views are 1 in `init`, 9 in `LibraryModel.send`, 3 in `LibraryModel.observeRunner` and 0 in `ListRunner`.

- With 1022 tracks, the launch uses 51 % less CPU time.
- With 22 tracks, `LibraryModel.view` used 0.15 s before the change and 0.05 s after it.
- With 22 tracks, the total shows no gain. The before value comes from one launch, and other programs used the
  computer. The difference of 0.5 s to 1.0 s has no proven cause.
- The simulator translates the code. The times do not apply to an iPhone.

A check on the simulator shows that an added release and its artist appear in the Library immediately.

## Open

- A direct read of the integers in the generated UniFFI file is a separate experiment. musicindex ADR 0117 owns the
  binding.
