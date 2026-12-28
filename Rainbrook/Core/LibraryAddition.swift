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

    /// `inLibrary` is true when the Library has the release. The batch then skips the release, and a second event puts the
    /// new tracks of its page into the Library.
    public func libraryEvents(number: UInt64, inLibrary: Bool = false) -> [LibraryEvent] {
        if isBatch {
            let batch = LibraryEvent.addBatch(
                undo: number, items: [release.map { .release(release: $0) } ?? .tracks(tracks: tracks)])
            return [batch] + (inLibrary ? release.map { [.addRelease(release: $0)] } ?? [] : [])
        }
        return release.map { [.addRelease(release: $0)] } ?? tracks.map { .addTrack(track: $0) }
    }

    /// `starts` is false for an addition to the Library that starts no download. A batch then has no job, because the
    /// download model must know which downloads came later.
    public func downloadEvent(number: UInt64, starts: Bool, nowMs: UInt64) -> DownloadEvent? {
        let jobs = starts ? downloadJobs(tracks) : []
        if isBatch { return .enqueueBatch(undo: number, jobs: jobs, nowMs: nowMs) }
        return starts ? .enqueue(jobs: jobs, nowMs: nowMs) : nil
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
    tracks.compactMap { track in
        guard var job = try? downloadJob(track: track) else { return nil }
        // musicindex ADR 0150 R-SOURCEORDER-3 item 5: the queue tries only the sources that the app can play.
        job.candidates = TrackSources.playable(job.candidates)
        return job
    }
}
