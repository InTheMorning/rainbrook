# Audio cache task 003: A download uses the cached parts

- Decision: musicindex ADR 0176 R-AUDIOCACHE-3 item 3.
- Needs: [task 001](audio-cache-task-001-core-cache.md).

## Goal

A download of a source that the cache holds loads only the other parts. The file then belongs to the downloads.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Byte cache | extend | Rainbrook/Core/AudioCache.swift | It takes a part from a download and writes the full file. |
| Download model | reuse | ../../musicindex-lib/api/src/download/model.rs | The app gives the task IDs, so the crate does not change. |
| Download tasks | extend | Rainbrook/DownloadModel.swift | It makes a range task or no task. |
| Download files | reuse | Rainbrook/Core/DownloadStore.swift | `store(_:job:)` takes the full file. |
| Choice of the next part | new | Rainbrook/Core/CachedDownload.swift | Searched Rainbrook/Core/DownloadEffects.swift and ../../musicindex-lib/api/src/download: no code has a part of a file. |

## The rules

1. The model gets a task ID from the app, not from `URLSession`. The task description holds the track GUID and that ID.
   A task of an earlier build has only the GUID, and then its ID is the `URLSession` identifier.
2. The app makes the `URLSession` task at `resumeTask`, so that the range is current. `CachedDownload.next` selects
   one of these steps from the snapshot of the cache:
   - No entry, an entry with no loaded byte or an item larger than 256 MiB: the full download, as before.
   - A complete entry: write the full file and store it, with no request.
   - A part entry that the player loads now: wait for it. The app looks again each second. When the player leaves the
     item or its load stops for 30 s, the app selects again with that step not permitted.
   - Each other part entry: one request with a range for the first missing part.
3. A range task ends with 206. The app gives its bytes to the cache with the headers. The cache accepts them only for
   the same file (task 001 rule 8). Then the app selects again. A different answer than 206 is a failure, but 200 is a
   full file.
4. After eight range tasks, or after a different file, the app makes the full download.
5. After the file is stored, the cache removes the entry when the player does not use it.
6. The progress is the loaded part of the full file. A stop or a removal also ends the wait of rule 2.
7. The background session, its events and the recovery after a launch stay as they are.

## Mechanical acceptance criteria

1. `CachedDownloadTests` proves each step of rule 2 and the limit of rule 4.
2. `AudioCacheTests` proves: a complete entry gives an equal file. A part from a download completes the entry. A part of
   a different file does not join. The entry goes after the store, and an entry in use goes after its use.
3. The description of rule 1 reads back, also for the old form and for a GUID that holds each separator.
4. `swift test` passes, and `APPIMAGE_EXTRACT_AND_RUN=1 xtool dev build` passes with no new warning.

## Notes for a delegate

- Read `~/.agents/skills/asd-ste100/SKILL.md` for the comments.
- Put `~/bin` and `~/.local/bin` in `PATH` for `xtool`.
- Do not record a URL in a log. Do not commit. Do not change `docs/` or `RadioPlayer.swift`.
- If a rule cannot work, stop and report it.
