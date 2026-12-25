import Foundation
import XCTest
@testable import RainbrookCore

/// An in-memory fake of `SecretStore`, for tests.
actor FakeSecretStore: SecretStore {
    private struct Failure: Error {}
    private var value: String?
    private let fails: Bool

    init(fails: Bool = false) {
        self.fails = fails
    }

    func read() async throws -> String? {
        if fails { throw Failure() }
        return value
    }

    func write(_ value: String) async throws {
        if fails { throw Failure() }
        self.value = value
    }

    func delete() async throws {
        value = nil
    }
}

final class WalletStoreTests: XCTestCase {
    private func sampleConnection() throws -> NWCConnection {
        let key = String(repeating: "a", count: 64)
        let secret = String(repeating: "b", count: 64)
        return try NWCConnection(uri: "nostr+walletconnect://\(key)?relay=wss://relay.example.com&secret=\(secret)")
    }

    func testNoStoredValueGivesNilConnection() async throws {
        let store = WalletStore(secrets: FakeSecretStore())
        let connection = try await store.connection()
        XCTAssertNil(connection)
    }

    func testSaveThenConnectionGivesAnEqualConnection() async throws {
        let store = WalletStore(secrets: FakeSecretStore())
        let connection = try sampleConnection()
        try await store.save(connection)
        let read = try await store.connection()
        XCTAssertEqual(read, connection)
    }

    func testRemoveThenConnectionGivesNil() async throws {
        let store = WalletStore(secrets: FakeSecretStore())
        try await store.save(try sampleConnection())
        try await store.remove()
        let read = try await store.connection()
        XCTAssertNil(read)
    }

    func testAStoredValueThatDoesNotParseGivesNil() async throws {
        let secrets = FakeSecretStore()
        try await secrets.write("not a connection uri")
        let store = WalletStore(secrets: secrets)
        let read = try await store.connection()
        XCTAssertNil(read)
    }
}

/// ADR 0007 §Storage: only a new installation deletes the wallet connection of an earlier installation.
final class WalletCleanupTests: XCTestCase {
    private var suite = ""
    private var defaults = UserDefaults.standard
    private var folder = URL(fileURLWithPath: "/")

    override func setUpWithError() throws {
        suite = "WalletCleanupTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private var cleanup: WalletCleanup { WalletCleanup(defaults: defaults, dataFolder: folder) }

    func testANewInstallationIsDueUntilTheDeletionIsComplete() {
        XCTAssertTrue(cleanup.isDue())
        defaults.set(true, forKey: "rainbrook.chimeWhileConnecting")
        XCTAssertTrue(cleanup.isDue(), "After a deletion that failed, the next start must try again.")
        cleanup.finish()
        XCTAssertFalse(cleanup.isDue())
    }

    func testAnUpdateWithSettingsKeepsTheWallet() {
        defaults.set(1000, forKey: "rainbrook.dailyLimitSats")
        XCTAssertFalse(cleanup.isDue(), "ADR 0007 §Storage: an update must not delete the wallet connection.")
        XCTAssertFalse(cleanup.isDue())
    }

    func testAnUpdateWithFilesKeepsTheWallet() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        XCTAssertFalse(cleanup.isDue(), "ADR 0007 §Storage: an update must not delete the wallet connection.")
    }
}
