import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The gray tools of the queue screen (musicindex ADR 0171 R-QUEUELOOK-3 items 11 to 13).
final class QueueToolTests: XCTestCase {
    private typealias Object = [String: Any]

    private static let reasons: [String: QueueToolReason] = [
        "library_not_read": .libraryNotRead, "no_album_in_library": .noAlbumInLibrary,
        "all_albums_in_queue": .allAlbumsInQueue, "no_current_item": .noCurrentItem, "episode": .episode,
        "artist_releases_in_queue": .artistReleasesInQueue, "album_in_queue": .albumInQueue,
        "nothing_to_add": .nothingToAdd, "history_empty": .historyEmpty,
    ]

    func testEachReasonHasItsText() {
        let texts = Set(Self.reasons.values.map(\.text))
        XCTAssertEqual(texts.count, Self.reasons.count)
        XCTAssertFalse(texts.contains(""))
    }

    /// Item 13. The two empty results of a read are not the same.
    func testAReadThatAddsNothingTellsWhy() {
        let release = UITestLaunchData.privateRelease
        let current = release.tracks[0].queueItem
        XCTAssertEqual(queueMoreEmptyText(tracks: release.tracks, current: current),
                       "The queue already has all tracks of this release.")
        XCTAssertEqual(queueMoreEmptyText(tracks: [release.tracks[0]], current: current),
                       "This release has no other tracks.")
    }

    /// Item 12: the tap adds only the tracks that the queue does not have, and a track of the history again.
    func testTheAlbumItemAddsOnlyTheTracksThatTheQueueDoesNotHave() throws {
        let tracks = UITestLaunchData.privateRelease.tracks
        let queue = PlaybackQueue()
        _ = queue.update(event: .startContext(items: tracks.prefix(2).map(\.queueItem), index: 0, title: nil, clearUpNext: false))
        _ = queue.update(event: .next(endAction: .stop, hasStation: false))
        _ = queue.update(event: .addToQueue(items: [tracks[3].queueItem], startIfIdle: nil))
        let added = try queueMoreTracks(tracks: tracks, queue: queue).map(\.title)
        XCTAssertEqual(added, tracks[2...2].map(\.title) + tracks[4...].map(\.title))
    }

    /// musicindex ADR 0148 R-UICHECK-9 item 2: a state of the UI test has the name, the data and the result of a case of
    /// musicindex-lib `e9d63cf`.
    func testTheUIStatesAgreeWithTheSharedCases() throws {
        let lists = try object("library-list-cases")
        var tested: Set<QueueToolReason> = []
        for state in UITestQueueState.allCases {
            let name = state.rawValue
            let reason: QueueToolReason
            let model = MusicIndexFFI.LibraryModel()
            if state.loadsLibrary { _ = try model.update(event: .load(library: nil, follows: nil)) }
            if let (file, test) = find(name, in: lists, "random_album") {
                try checkLibrary(state, test, file)
                XCTAssertEqual(Set(state.queue.feedGuids()), Set(test["queued"] as? [String] ?? ["?"]), name)
                if state.loadsLibrary { try add(state, to: model) }
                guard case .notAvailable(let found) = model.randomAlbum(queueFeedGuids: state.queue.feedGuids(), seed: 0) else {
                    XCTFail("\(name): Random Album is available."); continue
                }
                reason = found
                XCTAssertEqual(reason, Self.reasons[test["reason"] as? String ?? ""], name)
            } else if let (file, test) = find(name, in: lists, "queue_more") {
                try checkLibrary(state, test, file)
                checkItems(state.context, test["context"], name)
                checkItems(state.upNext, test["up_next"], name)
                if state.loadsLibrary { try add(state, to: model) }
                guard case .notAvailable(let found) = model.queueMore(queue: state.queue, albumTitle: nil) else {
                    XCTFail("\(name): More from… is available."); continue
                }
                reason = found
                XCTAssertEqual(reason, Self.reasons[test["reason"] as? String ?? ""], name)
            } else {
                let cases = try XCTUnwrap(object("queue-select-cases")["cases"] as? [Object])
                let test = try XCTUnwrap(cases.first { $0["name"] as? String == name }, "No shared case has the name \(name).")
                let step = try XCTUnwrap((test["steps"] as? [Object])?.first)
                let view = try XCTUnwrap(step["view"] as? Object)
                checkItems(state.context, view["context"], name)
                checkItems(state.upNext, view["up_next"], name)
                guard case .notAvailable(let found) = state.queue.history() else {
                    XCTFail("\(name): History is available."); continue
                }
                reason = found
                XCTAssertEqual(reason, Self.reasons[(step["history_tool"] as? Object)?["reason"] as? String ?? ""], name)
            }
            tested.insert(reason)
        }
        XCTAssertEqual(tested, Set(Self.reasons.values), "A reason has no state for the UI test.")
    }

    func testTheStoredStateGivesTheSameLibraryAndQueue() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let domain = "queue-state-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let arguments = ["app", UITestLaunchData.argument, UITestQueueState.argument, "The queue has all releases of the artist"]
        let state = try XCTUnwrap(UITestQueueState.state(in: arguments))
        let library = folder.appendingPathComponent("library.json")
        let queue = folder.appendingPathComponent("queue.json")
        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [], libraryFile: library,
                               coverFolder: folder.appendingPathComponent("covers"), queueState: state, queueFile: queue)
        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: Data(contentsOf: library), follows: nil))
        let stored = await PlaybackQueueFileStore(fileURL: queue).load()
        XCTAssertEqual(model.queueMore(queue: stored, albumTitle: nil), .notAvailable(reason: .artistReleasesInQueue))
        XCTAssertNil(UITestQueueState.state(in: Array(arguments.dropFirst(2))), "The state needs the test data argument.")
    }

    private func add(_ state: UITestQueueState, to model: MusicIndexFFI.LibraryModel) throws {
        for release in state.releases { _ = try model.update(event: .addRelease(release: release)) }
    }

    private func object(_ name: String) throws -> Object {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/musicindex-lib"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
    }

    private func find(_ name: String, in lists: Object, _ key: String) -> (Object, Object)? {
        guard let file = lists[key] as? Object, let cases = file["cases"] as? [Object],
              let test = cases.first(where: { $0["name"] as? String == name }) else { return nil }
        return (file, test)
    }

    private func checkLibrary(_ state: UITestQueueState, _ test: Object, _ file: Object) throws {
        XCTAssertEqual(state.loadsLibrary, test["load"] as? Bool ?? true, state.rawValue)
        XCTAssertEqual(state.releases.map(\.feedGuid), test["saved"] as? [String], state.rawValue)
        for release in state.releases {
            let shared = try XCTUnwrap((file["releases"] as? [Object])?.first { $0["feedGuid"] as? String == release.feedGuid })
            XCTAssertEqual(release.title, shared["title"] as? String)
            XCTAssertEqual(release.artist, shared["artist"] as? String)
            XCTAssertEqual(release.typeWord, shared["typeWord"] as? String)
            XCTAssertEqual(release.releaseKind, shared["releaseKind"] as? String)
            XCTAssertEqual(release.tracks.map(\.trackGuid), (shared["tracks"] as? [Object])?.map { $0["trackGuid"] as? String })
        }
    }

    private func checkItems(_ items: [QueueItem], _ shared: Any?, _ name: String) {
        let shared = shared as? [Object] ?? []
        XCTAssertEqual(items.map(\.feedGuid), shared.map { $0["feedGuid"] as? String }, name)
        XCTAssertEqual(items.map(\.trackGuid), shared.map { $0["trackGuid"] as? String }, name)
        XCTAssertEqual(items.map { $0.group == .podcast }, shared.map { $0["group"] as? String == "podcast" }, name)
    }
}
