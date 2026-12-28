# Download effects task 001: An older queue does not replace a newer queue

- Decision: musicindex ADR 0117 R-CORE-1. The crate gives the effects, and the app does them in sequence.
- Defect: limit 5 of the review of `6037e3b`.

## Goal

After each event, the queue file holds the newest queue of the download model.

## The defect

`DownloadModel.run` reported a new task to the model while it did the effects of an earlier event. A URL that is not HTTP
gets no task, so the app also reported a failed try at once. The model then gave a newer `saveQueue`. The app did it, and
then did the older `saveQueue` of the first event. The file showed the job as running with no tries, and the model showed
it as failed after three tries. A restart reads the file, so it could try the failed download again.

The app also reported the failure before it reported the other new tasks. The crate asks for `TaskStarted` of each new
task before a different event.

`Tests/RainbrookCoreTests/DownloadEffectsTests.swift` failed with the earlier sequence and passes with the new one.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Download model | reuse | ../../musicindex-lib/api/src/download/model.rs | It gives the effects. |
| Queue file | reuse | Rainbrook/Core/DownloadStore.swift | It writes the bytes of the model. |
| Sequence of the effects | new | Rainbrook/Core/DownloadEffects.swift | Searched Rainbrook/DownloadModel.swift, Rainbrook/Core/DownloadQueue.swift and Rainbrook/Core/SearchListRunner.swift. The sequence was in the iOS file, where no Linux test can reach it. |

## Mechanical acceptance criteria

`DownloadEffectsTests` proves these items with the crate model.

1. The app saves the queues in the sequence in which the model gives them.
2. The app reports each new task before it reports a failure.

## Open Items

- No test covers `URLSession` in this path. The iOS file only makes, resumes and cancels the tasks.
