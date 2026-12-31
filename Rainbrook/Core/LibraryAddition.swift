import MusicIndexFFI

/// One **Add to Library** or **Download** action of the person (musicindex ADR 0174 R-NOTICE-6).
public struct LibraryAddition {
    let release: LibraryRelease?
    let tracks: [LibraryTrack]
    /// The action is **Download**, thus an item is a track. For **Add to Library**, one release is one item.
    let isDownload: Bool
    let selected: Int

    /// `selected` is the number of items that the person selected. It can be more than the tracks that the app could
    /// read or that are new. Nil means that the action has each selected item.
    public init(release: LibraryRelease?, tracks: [LibraryTrack], isDownload: Bool, selected: Int? = nil) {
        self.release = release
        self.tracks = tracks
        self.isDownload = isDownload
        self.selected = selected ?? (release != nil && !isDownload ? 1 : tracks.count)
    }

    /// Only an action on more than one item has an undo.
    public var isBatch: Bool { selected > 1 }

    public var items: LibraryAddItems { release.map { .release(release: $0) } ?? .tracks(tracks: tracks) }

    /// A batch also replaces a release that is in the Library, and **Undo** puts the earlier release back.
    public func libraryEvents(number: UInt64) -> [LibraryEvent] {
        if isBatch {
            return [.addBatch(undo: number, items: [items])]
        }
        return release.map { [.addRelease(release: $0)] } ?? tracks.map { .addTrack(track: $0) }
    }

    public func downloadEvent(number: UInt64, jobs: [DownloadJob], nowMs: UInt64) -> DownloadEvent? {
        if isBatch { return .enqueueBatch(undo: number, jobs: jobs, nowMs: nowMs) }
        return jobs.isEmpty ? nil : .enqueue(jobs: jobs, nowMs: nowMs)
    }

    /// `earlierTracks` has the audio GUIDs of the Library before the addition. A selected track that was in the Library
    /// does not download again (musicindex ADR 0177 R-AUTODL-2 item 7).
    public func jobs(model: MusicIndexFFI.DownloadModel, changedLibrary: Bool, earlierTracks: Set<String>) -> [DownloadJob] {
        if isDownload { return downloadJobs(tracks) }
        let added: LibraryAddItems = release.map { .release(release: $0) }
            ?? .tracks(tracks: tracks.filter { !earlierTracks.contains($0.trackGuid) })
        guard changedLibrary, let jobs = try? model.autoDownloadJobs(items: added) else { return [] }
        return jobs.compactMap(playableDownloadJob)
    }

    /// The input of the pill. The counts come from `batchCount` of the two models.
    public func result(inLibrary: UInt32, downloads: UInt32) -> Addition {
        Addition(to: isDownload ? .downloads : release == nil ? .libraryTracks : .libraryReleases,
                 selected: UInt32(clamping: selected), added: isDownload ? downloads : inLibrary)
    }
}

/// The jobs of all the tracks that have an audio URL. The crate starts no second job for a track with a file or a job,
/// but **Undo** of an earlier batch needs the request (musicindex ADR 0174 R-NOTICE-6 item 9).
public func downloadJobs(_ tracks: [LibraryTrack]) -> [DownloadJob] {
    tracks.compactMap { try? downloadJob(track: $0) }.compactMap(playableDownloadJob)
}

/// musicindex ADR 0150 R-SOURCEORDER-3 item 5: the queue tries only the sources that the app can play. The crate uses the
/// audio URL of a job with no candidates, so a job that loses all its candidates must not go to the queue.
private func playableDownloadJob(_ job: DownloadJob) -> DownloadJob? {
    let candidates = TrackSources.playable(job.candidates)
    guard !candidates.isEmpty || job.candidates.isEmpty else { return nil }
    var job = job
    job.candidates = candidates
    return job
}
