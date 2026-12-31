import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// The undo of one addition with the two crate models (musicindex ADR 0174 R-NOTICE-6).
final class LibraryAdditionTests: XCTestCase {
    private let library = MusicIndexFFI.LibraryModel()
    private let downloads = MusicIndexFFI.DownloadModel()

    private func track(_ guid: String) -> LibraryTrack {
        LibraryTrack(group: .music, feedGuid: "feed", trackGuid: guid, title: guid, artist: "Artist",
                     releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/\(guid).mp3")!)
    }

    private func tracks(_ range: ClosedRange<Int>) -> [LibraryTrack] { range.map { track("t\($0)") } }

    /// Runs an action as the app does, and gives the input of its pill.
    @discardableResult
    private func add(_ addition: LibraryAddition, number: UInt64, starts: Bool) throws -> Addition {
        for event in addition.libraryEvents(number: number) { _ = try library.update(event: event) }
        var settings = defaultDownloadSettings()
        settings.music.autoDownload = starts
        _ = downloads.update(event: .settings(settings: settings, nowMs: 0))
        let jobs = addition.jobs(model: downloads, changedLibrary: true, earlierTracks: [])
        if let event = addition.downloadEvent(number: number, jobs: jobs, nowMs: 0) { _ = downloads.update(event: event) }
        return addition.result(inLibrary: library.batchCount(undo: number), downloads: downloads.batchCount(undo: number))
    }

    private func undo(_ number: UInt64) throws {
        let later = downloads.laterDownloads(undo: number)
        let kept = library.batchKept(undo: number, laterDownloads: later)
        _ = try library.update(event: .undoAddBatch(undo: number, laterDownloads: later))
        _ = downloads.update(event: .undoEnqueueBatch(undo: number, keep: kept, nowMs: 0))
    }

    private var libraryGuids: Set<String> { Set(library.view(language: "en").singleTracks.map(\.trackGuid)) }

    func testTheRequestHasEachTrackAlsoOneWithADownload() throws {
        let first = tracks(1...2)
        _ = downloads.update(event: .enqueue(jobs: downloadJobs([first[0]]), nowMs: 0))
        XCTAssertFalse(downloads.canDownload(trackGuid: "t1"))
        let addition = LibraryAddition(release: nil, tracks: first, isDownload: true)
        guard case .enqueueBatch(let number, let jobs, _) = addition.downloadEvent(number: 7, jobs: addition.jobs(model: downloads, changedLibrary: false, earlierTracks: []), nowMs: 0) else {
            return XCTFail("Two tracks give no batch.")
        }
        XCTAssertEqual(number, 7)
        XCTAssertEqual(jobs.map(\.trackGuid), ["t1", "t2"])
        let one = LibraryAddition(release: nil, tracks: [first[0]], isDownload: true)
        guard case .enqueue(let job, _) = one.downloadEvent(number: 8, jobs: one.jobs(model: downloads, changedLibrary: false, earlierTracks: []), nowMs: 0) else {
            return XCTFail("One track gives a batch.")
        }
        XCTAssertEqual(job.map(\.trackGuid), ["t1"])
    }

    func testAutoDownloadGivesOnlyTheNewPlayableTracksOfTheAddition() {
        func episode(_ guid: String, mimeType: String = "audio/mpeg") -> LibraryTrack {
            var episode = track(guid)
            episode.group = .podcast
            episode.candidates = mediaCandidates(
                item: ItemMedia(enclosure: MediaEnclosureInput(url: "https://example.org/\(guid)", mimeType: mimeType), alternates: []),
                playableTypes: nil
            )
            return episode
        }
        func automaticJobs(_ release: LibraryRelease?, _ tracks: [LibraryTrack], earlier: Set<String> = []) -> [String] {
            LibraryAddition(release: release, tracks: tracks, isDownload: false)
                .jobs(model: downloads, changedLibrary: true, earlierTracks: earlier).map(\.trackGuid)
        }
        let mixed = [episode("old"), episode("new"), episode("ogg", mimeType: "audio/ogg"), track("song")]
        XCTAssertEqual(automaticJobs(nil, mixed), [])
        var settings = defaultDownloadSettings()
        settings.podcasts.autoDownload = true
        _ = downloads.update(event: .settings(settings: settings, nowMs: 0))
        // musicindex ADR 0177 R-AUTODL-2 item 7: an episode of the Library does not download again.
        XCTAssertEqual(automaticJobs(nil, mixed, earlier: ["old"]), ["new"])
        let show = LibraryRelease(group: .podcast, feedGuid: "feed", title: "Show", artist: "Host", typeWord: "Show",
                                  tracks: [episode("new")])
        XCTAssertEqual(automaticJobs(show, show.tracks), [])
        settings.music.autoDownload = true
        _ = downloads.update(event: .settings(settings: settings, nowMs: 0))
        let album = LibraryRelease(group: .music, feedGuid: "album", title: "Album", artist: "Artist", typeWord: "Album",
                                   tracks: tracks(1...2))
        XCTAssertEqual(automaticJobs(album, album.tracks), ["t1", "t2"])
    }

    func testUndoTakesBackOnlyTheAddedTrack() throws {
        for track in tracks(1...11) { _ = try library.update(event: .addTrack(track: track)) }
        // The page sends only the new track, and the person selected 12.
        let result = try add(LibraryAddition(release: nil, tracks: tracks(12...12), isDownload: false, selected: 12),
                             number: 1, starts: false)
        XCTAssertEqual(result, Addition(to: .libraryTracks, selected: 12, added: 1))
        try undo(1)
        XCTAssertEqual(libraryGuids, Set(tracks(1...11).map(\.trackGuid)))
    }

    func testUndoKeepsATrackThatThePersonDownloadsLater() throws {
        // Auto-download starts the first jobs, so the later request starts no second job.
        for starts in [false, true] {
            let number: UInt64 = starts ? 2 : 1
            let added = starts ? tracks(4...6) : tracks(1...3)
            try add(LibraryAddition(release: nil, tracks: added, isDownload: false), number: number, starts: starts)
            let later = LibraryAddition(release: nil, tracks: [added[0]], isDownload: true)
            XCTAssertFalse(later.isBatch)
            try add(later, number: 100, starts: true)
            try undo(number)
            XCTAssertEqual(libraryGuids.intersection(added.map(\.trackGuid)), [added[0].trackGuid])
            XCTAssertTrue(downloads.hasDownload(trackGuid: added[0].trackGuid))
            XCTAssertFalse(downloads.hasDownload(trackGuid: added[1].trackGuid))
        }
    }

    func testUndoOfDownloadAllKeepsAnEarlierDownload() throws {
        let all = tracks(1...3)
        _ = downloads.update(event: .enqueue(jobs: downloadJobs([all[0]]), nowMs: 0))
        let release = LibraryRelease(group: .music, feedGuid: "feed", title: "Release", artist: "Artist", typeWord: "Album", tracks: all)
        let result = try add(LibraryAddition(release: release, tracks: all, isDownload: true), number: 1, starts: true)
        XCTAssertEqual(result, Addition(to: .downloads, selected: 3, added: 2))
        XCTAssertTrue(library.containsFeed(feedGuid: "feed"))
        try undo(1)
        XCTAssertFalse(library.containsFeed(feedGuid: "feed"))
        XCTAssertEqual(all.map { downloads.hasDownload(trackGuid: $0.trackGuid) }, [true, false, false])
    }

    /// A batch replaces a saved release, and Undo puts the earlier release back (R-NOTICE-6 items 7 and 9).
    func testUndoOfDownloadAllPutsTheEarlierReleaseBack() throws {
        func release(_ title: String, _ tracks: [LibraryTrack]) -> LibraryRelease {
            LibraryRelease(group: .music, feedGuid: "feed", title: title, artist: "Artist", typeWord: "Album", tracks: tracks)
        }
        func saved() -> [String] {
            library.view(language: "en").releases.flatMap { [$0.title] + $0.tracks.map(\.trackGuid) }
        }
        _ = try library.update(event: .addRelease(release: release("Earlier", tracks(1...1))))
        _ = try library.update(event: .addTrack(track: track("t2")))
        let page = release("Page", tracks(1...3))
        let addition = LibraryAddition(release: page, tracks: page.tracks, isDownload: true)
        XCTAssertEqual(addition.libraryEvents(number: 1), [.addBatch(undo: 1, items: [.release(release: page)])])

        XCTAssertEqual(try add(addition, number: 1, starts: true), Addition(to: .downloads, selected: 3, added: 3))
        XCTAssertEqual(library.batchCount(undo: 1), 0)
        XCTAssertEqual(saved(), ["Page", "t1", "t2", "t3"])
        try undo(1)
        XCTAssertEqual(saved(), ["Earlier", "t1"])
        XCTAssertEqual(libraryGuids, ["t2"])
        XCTAssertFalse(page.tracks.contains { downloads.hasDownload(trackGuid: $0.trackGuid) })

        // A later download of a track that only the page has keeps the new release and its downloads.
        try add(addition, number: 2, starts: true)
        try add(LibraryAddition(release: nil, tracks: tracks(3...3), isDownload: true), number: 3, starts: true)
        try undo(2)
        XCTAssertEqual(saved(), ["Page", "t1", "t2", "t3"])
        XCTAssertTrue(page.tracks.allSatisfy { downloads.hasDownload(trackGuid: $0.trackGuid) })
    }

    func testAPageWithOneTrackThatPlaysKeepsTheSelectedNumber() {
        // Download All on a page of two tracks, where the app can use only one (R-NOTICE-6 item 3).
        let release = LibraryRelease(group: .music, feedGuid: "feed", title: "Release", artist: "Artist", typeWord: "Album", tracks: tracks(1...1))
        let addition = LibraryAddition(release: release, tracks: release.tracks, isDownload: true, selected: 2)
        XCTAssertTrue(addition.isBatch)
        XCTAssertEqual(addition.result(inLibrary: 1, downloads: 1), Addition(to: .downloads, selected: 2, added: 1))
    }

    func testOneReleaseInTheLibraryIsOneItem() {
        let release = LibraryRelease(group: .music, feedGuid: "feed", title: "Release", artist: "Artist", typeWord: "Album", tracks: tracks(1...3))
        let addition = LibraryAddition(release: release, tracks: release.tracks, isDownload: false)
        XCTAssertFalse(addition.isBatch)
        XCTAssertEqual(addition.libraryEvents(number: 1), [.addRelease(release: release)])
        XCTAssertNil(addition.downloadEvent(number: 1, jobs: [], nowMs: 0))
    }

    func testANewDownloadEndsAPendingDeletion() {
        _ = downloads.update(event: .launch(queue: Data(), pendingDeletions: Data(), downloaded: ["t1"], podcastGuids: []))
        _ = downloads.update(event: .markForDeletion(trackGuids: ["t1"], nowMs: 0))
        XCTAssertTrue(downloads.canDownload(trackGuid: "t1"))
        _ = downloads.update(event: .enqueue(jobs: downloadJobs(tracks(1...1)), nowMs: 0))
        XCTAssertEqual(downloads.update(event: .commit(trackGuids: ["t1"], nowMs: 0)), [])
        XCTAssertTrue(downloads.hasDownload(trackGuid: "t1"))
    }
}
