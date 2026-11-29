# Early artwork task 001: The early download and the shared load

- Decision: [ADR 0033](../adr/0033-early-artwork-download.md). ADR 0005 for Swift 6 and the gate.
- Depends on: nothing.
- The main session did this task.

## Goal

The app downloads the artwork of each relay display state when the state arrives. The artwork loader runs one
download for each image.

## Base components

| Component | Status | Location | Reason |
| --- | --- | --- | --- |
| Artwork cache | reuse | Rainbrook/Core/LRUCache.swift | `CachedLoads` keeps its values in an `LRUCache` without a change. |
| Artwork loader | extend | Rainbrook/ArtworkLoader.swift | The loader gets its images through `CachedLoads`. The download, the checks and the decode do not change. |
| Relay state handler | extend | Rainbrook/TrackInfoModel.swift | `handle(_:)` calls `prefetchArtwork` for a snapshot, a streamed state and a replayed state. |
| Shared load cache | new | Rainbrook/Core/CachedLoads.swift | Searched rainbrook (`LRUCache`, `ArtworkLoader`, `SnapshotFetcher`) and ~/build/musicindex-lib (Rust and TypeScript only, no Swift). No component shares a running load for a key. |

## Files to change

- `Rainbrook/Core/CachedLoads.swift` (new), `Tests/RainbrookCoreTests/CachedLoadsTests.swift` (new)
- `Rainbrook/ArtworkLoader.swift`, `Rainbrook/TrackInfoModel.swift`
- `Rainbrook.xcodeproj/project.pbxproj`: one file reference and one build file for `Core/CachedLoads.swift`

## Acceptance criteria

Mechanical:

- `CachedLoadsTests` passes on Linux (ADR 0033 rules 6 and 7).
- `scripts/check.sh` passes.

Visual (open until a person does them):

- The playback log shows "Artwork early download: relay" when a state arrives, before the ICY match.
- A library song that plays after two short plays shows its image.
