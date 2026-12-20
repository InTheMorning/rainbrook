import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// UI check task 003: the fixed data of the UI tests.
final class UITestLaunchDataTests: XCTestCase {
    func testArgumentIsRequiredForTheTestData() {
        XCTAssertTrue(UITestLaunchData.isRequested(["app", "-RainbrookUITestData"]))
        XCTAssertFalse(UITestLaunchData.isRequested(["app"]))
    }

    func testStateIdentifierNamesEachValueThatChangesTheAudit() {
        XCTAssertEqual(
            UITestLaunchData.expectedStateIdentifier,
            "rainbrook-ui-test-state size=UICTContentSizeCategoryL appearance=light reduceTransparency=off"
        )
        XCTAssertNotEqual(
            UITestLaunchData.stateIdentifier(contentSize: "UICTContentSizeCategoryL", dark: false, reduceTransparency: true),
            UITestLaunchData.expectedStateIdentifier
        )
        XCTAssertNotEqual(
            UITestLaunchData.stateIdentifier(contentSize: "UICTContentSizeCategoryL", dark: true, reduceTransparency: false),
            UITestLaunchData.expectedStateIdentifier
        )
    }

    func testResetRemovesStoredDataAndStoresOneTestStation() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Rainbrook"), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: folder.appendingPathComponent("Rainbrook/library.json"))
        let store = StationStore(defaults: defaults)
        let saved = store.read(baseURL: MusicIndexClient.defaultBase)
        _ = saved.update(event: .addTyped(id: "live", name: "Saved Live Station", stream: "https://radio.example.org/live",
                                          alternateStream: "", trackInfo: ""))
        store.save(saved)
        defaults.set(true, forKey: "rainbrook.someSetting")

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder])

        XCTAssertNil(defaults.object(forKey: "rainbrook.someSetting"))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
        let view = store.read(baseURL: MusicIndexClient.defaultBase).view()
        XCTAssertEqual(view.rows.map(\.name), ["Test Station"])
        XCTAssertEqual(view.selected, UITestLaunchData.stationID)
        XCTAssertTrue(UITestLaunchData.stationStream.contains(".invalid/"), "The test station must not be a live station.")
    }

    /// Tile task 001: the test data has a release with a wide cover and one with a tall cover, with the covers in the
    /// cover cache, and **Releases** shows tiles.
    func testResetStoresReleasesWithWideAndTallCovers() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let libraryFile = folder.appendingPathComponent("Rainbrook/library.json")
        let coverFolder = folder.appendingPathComponent("Covers", isDirectory: true)

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [], libraryFile: libraryFile,
                               coverFolder: coverFolder)

        let library = String(decoding: try Data(contentsOf: libraryFile), as: UTF8.self)
        XCTAssertTrue(library.contains("Wide Cover") && library.contains("Tall Cover"))
        XCTAssertTrue(library.contains(UITestLaunchData.wideCover.absoluteString))
        var cache = CoverDiskCache(folder: coverFolder)
        let wide = try XCTUnwrap(cache.read(UITestLaunchData.wideCover)).data
        let tall = try XCTUnwrap(cache.read(UITestLaunchData.tallCover)).data
        XCTAssertEqual(Self.bitmapSize(wide), [600, 200])
        XCTAssertEqual(Self.bitmapSize(tall), [200, 600])
        XCTAssertEqual(ListPreferences(defaults: defaults).view(for: .releases), .tiles)
        // ADR 0048 item 35: the private release has 8 tracks, so its page has Reverse.
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: UITestLaunchData.indexBase)
        _ = try model.update(event: .load(library: try Data(contentsOf: libraryFile), follows: nil))
        let stored = try XCTUnwrap(model.view().releases.first { $0.title == UITestLaunchData.privateReleaseTitle })
        XCTAssertTrue(stored.isPrivate)
        XCTAssertEqual(stored.tracks.count, 8)
        XCTAssertNotNil(TrackSection(kind: .release, count: stored.tracks.count).reverseItem(reversed: false))
    }

    func testResetStoresTheTestPlaylistInTrackOrder() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PersonalPlaylistStore(fileURL: folder.appendingPathComponent("Rainbrook/playlists.json"), empty: Data())

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder], playlistStore: store)

        let model = MusicIndexFFI.PlaylistsModel()
        _ = try model.update(event: .load(json: try XCTUnwrap(store.readBytes())))
        let playlists = model.view().playlists
        XCTAssertEqual(playlists.map(\.name), ["Test Playlist"])
        XCTAssertEqual(playlists.first?.entries.map(\.track.title), ["Private Track 1", "Private Track 2", "Private Track 3"])
    }

    private static func bitmapSize(_ data: Data) -> [Int] {
        let bytes = [UInt8](data)
        guard bytes.count > 26, bytes[0] == 0x42, bytes[1] == 0x4D else { return [] }
        func read32(_ offset: Int) -> Int { (0..<4).reduce(0) { $0 | Int(bytes[offset + $1]) << (8 * $1) } }
        guard read32(2) == bytes.count else { return [] }
        return [read32(18), read32(22)]
    }
}
