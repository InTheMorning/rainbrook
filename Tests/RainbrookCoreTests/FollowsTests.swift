import Foundation
import XCTest
@testable import RainbrookCore

final class FollowsTests: XCTestCase {
    func testFileStoreRoundTripAndBadFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("follows.json")
        let fixtures = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let list = try Data(contentsOf: fixtures.appendingPathComponent("follows-swift.json"))
        await FollowFileStore(fileURL: url).save(list)
        let loaded = await FollowFileStore(fileURL: url).load()
        XCTAssertEqual(loaded, list)
        try Data("bad json".utf8).write(to: url)
        let bad = await FollowFileStore(fileURL: url).load()
        XCTAssertEqual(bad, Data("bad json".utf8))
    }



    // ADR 0037 §Follows item 4: the feeds of a removed follow are not followed feeds.
}
