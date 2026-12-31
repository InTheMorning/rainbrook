import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

@MainActor
final class NodeSettingsModelTests: XCTestCase {
    private let address = "https://node.example/catalog"
    private let index = "https://index.example/api"
    private let imageCache = "https://images.example/art"
    private let lyrics = "https://lyrics.example"
    private let start = Date(timeIntervalSince1970: 200_000)

    private func withDefaults(_ test: @MainActor (UserDefaults) async throws -> Void) async rethrows {
        let domain = "NodeSettingsModelTests.\(UUID())"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        try await test(defaults)
    }

    private var list: NodeHTTP.Reply {
        .status(200, """
            {"version":1,"index":"\(index)/","image_cache":"\(imageCache)","lyrics":"\(lyrics)"}
            """)
    }

    private var draft: NodeSettingsDraft {
        var draft = NodeSettingsDraft()
        draft.address = address
        return draft
    }

    func testSaveAppliesAndStoresTheNewBases() async throws {
        try await withDefaults { defaults in
            let http = NodeHTTP([list, .status(200)])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            let client = MusicIndexClient(http: http, base: model.indexBase, scene: await SceneActivity(isActive: true))
            model.applyIndexBase = { await client.setBase($0) }
            await model.save(draft)

            XCTAssertEqual(model.result, .saved)
            XCTAssertEqual(model.host, "node.example")
            XCTAssertEqual(client.base.absoluteString, index)
            let requests = await http.requests
            XCTAssertEqual(requests, [try serviceListUrl(node: address), nodeOptionsUrl(baseUrl: index)])

            let restored = NodeSettingsModel(http: http, defaults: defaults)
            XCTAssertEqual(restored.settings, draft)
            XCTAssertEqual(restored.services, Services(index: index, imageCache: imageCache, lyrics: nil, relay: index, push: nil))
        }
    }

    func testMissingListUsesTheNodeAsIndex() async {
        await withDefaults { defaults in
            let http = NodeHTTP([.status(404), .status(200)])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            await model.save(draft)

            XCTAssertEqual(model.result, .saved)
            XCTAssertEqual(model.services, Services(index: address, imageCache: nil, lyrics: nil, relay: address, push: nil))
            let requests = await http.requests
            XCTAssertEqual(requests.last, nodeOptionsUrl(baseUrl: address))
        }
    }

    func testFailedSaveKeepsTheSettingsAndBases() async {
        let cases: [([NodeHTTP.Reply], NodeSettingsModel.Result)] = [
            ([.status(200, "{}")], .invalidList),
            ([.failure], .connectionFailed),
            ([.status(503)], .connectionFailed),
            ([list, .failure], .connectionFailed),
            ([list, .status(500)], .indexStatus(500))
        ]
        for (replies, cause) in cases {
            await withDefaults { defaults in
                let http = NodeHTTP([list, .status(200)] + replies)
                let model = NodeSettingsModel(http: http, defaults: defaults)
                await model.save(draft)
                let previous = model.services
                var replacement = draft
                replacement.address = "https://other.example"
                replacement.index = "https://override.example"

                await model.save(replacement)

                XCTAssertEqual(model.result, cause)
                XCTAssertEqual(model.settings, draft)
                XCTAssertEqual(model.services, previous)
                let restored = NodeSettingsModel(http: http, defaults: defaults)
                XCTAssertEqual(restored.settings, draft)
                XCTAssertEqual(restored.services, previous)
            }
        }
    }

    func testInvalidAddressAndOverrideSendNoRequests() async {
        await withDefaults { defaults in
            let http = NodeHTTP([])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            var invalid = draft
            invalid.address = "http://public.example"
            await model.save(invalid)
            XCTAssertEqual(model.result, .invalidAddress(.NotPrivate))
            XCTAssertEqual(model.result?.text, "The address is not valid: Use a private IP address with http.")

            invalid = draft
            invalid.imageCache = "ftp://images.example"
            await model.save(invalid)
            XCTAssertEqual(model.result, .invalidAddress(.Scheme))
            XCTAssertEqual(model.result?.text, "The address is not valid: Use the https or http scheme.")
            let requests = await http.requests
            XCTAssertTrue(requests.isEmpty)
            XCTAssertEqual(model.settings, NodeSettingsDraft())
        }
    }

    func testResetClearsAllOverridesAndChecksTheDefaultNode() async throws {
        try await withDefaults { defaults in
            let http = NodeHTTP([list, .status(200), .status(404), .status(200)])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            var custom = draft
            custom.index = index
            custom.imageCache = imageCache
            await model.save(custom)

            await model.reset()

            XCTAssertEqual(model.result, .saved)
            XCTAssertEqual(model.settings, NodeSettingsDraft())
            XCTAssertEqual(model.indexBase.absoluteString, defaultNode())
            let requests = await http.requests
            XCTAssertEqual(Array(requests.suffix(2)), [try serviceListUrl(node: defaultNode()),
                                                      nodeOptionsUrl(baseUrl: defaultNode())])
        }
    }

    func testFailedResetAppliesTheDefaultNodeAndStoresDefaultSettings() async {
        await withDefaults { defaults in
            let http = NodeHTTP([list, .status(200), .failure])
            let model = NodeSettingsModel(http: http, defaults: defaults, now: { self.start })
            var custom = draft
            custom.index = "https://override.example"
            await model.save(custom)

            await model.reset()

            XCTAssertEqual(model.result, .connectionFailed)
            let restored = NodeSettingsModel(http: http, defaults: defaults, now: { self.start })
            XCTAssertEqual(restored.settings, NodeSettingsDraft())
            XCTAssertEqual(restored.services, Services(index: defaultNode(), imageCache: nil, lyrics: nil, relay: defaultNode(), push: nil))
        }
    }

    func testStartSkipsAFreshListAndKeepsTheBasesWhenAnOldListFails() async throws {
        try await withDefaults { defaults in
            let http = NodeHTTP([list, .status(200), .failure])
            let initial = NodeSettingsModel(http: http, defaults: defaults, now: { self.start })
            await initial.save(draft)

            let fresh = NodeSettingsModel(http: http, defaults: defaults, now: { self.start.addingTimeInterval(86_399) })
            XCTAssertEqual(fresh.services, initial.services)
            await fresh.refreshAtStart()
            let freshRequests = await http.requests
            XCTAssertEqual(freshRequests.count, 2)

            let stale = NodeSettingsModel(http: http, defaults: defaults, now: { self.start.addingTimeInterval(86_401) })
            await stale.refreshAtStart()
            await stale.refreshAtStart()
            XCTAssertEqual(stale.services, initial.services)
            XCTAssertNil(stale.result)
            let requests = await http.requests
            XCTAssertEqual(requests.count, 3)
            XCTAssertEqual(requests.last, try serviceListUrl(node: address))
        }
    }

    func testStartAppliesAGoodListWithNoCapabilitiesRequest() async throws {
        try await withDefaults { defaults in
            let http = NodeHTTP([list])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            XCTAssertEqual(model.indexBase.absoluteString, defaultNode())
            XCTAssertFalse(model.isNodeRead)

            await model.refreshAtStart()

            XCTAssertEqual(model.indexBase.absoluteString, index)
            let restored = NodeSettingsModel(http: http, defaults: defaults)
            XCTAssertTrue(restored.isNodeRead)
            XCTAssertEqual(restored.services, model.services)
            let requests = await http.requests
            XCTAssertEqual(requests, [try serviceListUrl(node: defaultNode())])
        }
    }

    func testOverrideReplacesOnlyItsService() async {
        await withDefaults { defaults in
            let http = NodeHTTP([list, .status(200)])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            var custom = draft
            custom.imageCache = "https://override.example/art/"
            await model.save(custom)

            XCTAssertEqual(model.services,
                           Services(index: index, imageCache: "https://override.example/art", lyrics: nil, relay: index, push: nil))
            XCTAssertEqual(model.advertised.imageCache, imageCache)
        }
    }

    func testImageCacheCallbackOnStartSaveAndReset() async {
        await withDefaults { defaults in
            let http = NodeHTTP([list, list, .status(200), .status(404), .status(200)])
            let model = NodeSettingsModel(http: http, defaults: defaults)
            var received: [String?] = []
            model.applyImageCache = { received.append($0) }

            await model.refreshAtStart()
            XCTAssertEqual(received, [imageCache])

            let base = model.indexBase
            var custom = model.settings
            custom.imageCache = "https://override.example/art"
            await model.save(custom)
            XCTAssertEqual(model.indexBase, base)
            XCTAssertEqual(received.last ?? nil, custom.imageCache)

            let restored = NodeSettingsModel(http: http, defaults: defaults)
            XCTAssertEqual(restored.services.imageCache, custom.imageCache)

            await model.reset()
            XCTAssertEqual(received.count, 4)
            XCTAssertNil(received.last ?? nil)
        }
    }

    private func stored(relay: String?, push: String? = nil) -> Data {
        let relayField = (relay.map { #","relay":"\#($0)""# } ?? "") + (push.map { #","push":"\#($0)""# } ?? "")
        return Data(#"""
            {"settings":{"address":"\#(address)","index":"","imageCache":"","lyrics":"\#(lyrics)"},
             "services":{"index":"\#(index)","imageCache":"\#(imageCache)","lyrics":"\#(lyrics)"\#(relayField)},
             "advertised":{"index":"\#(index)"\#(relayField)}}
            """#.utf8)
    }

    /// musicindex ADR 0157 R-NODE-8 item 2: a snapshot from before the relay base has no relay. Then the relay base
    /// is the index base.
    func testASnapshotWithNoRelayUsesTheIndexBaseAsRelay() async {
        await withDefaults { defaults in
            defaults.set(stored(relay: nil), forKey: "rainbrook.nodeSettings")
            let model = NodeSettingsModel(http: NodeHTTP([]), defaults: defaults)
            XCTAssertEqual(model.settings.address, address)
            XCTAssertEqual(model.services, Services(index: index, imageCache: imageCache, lyrics: nil, relay: index, push: nil))
            XCTAssertEqual(model.advertised, Services(index: index, imageCache: nil, lyrics: nil, relay: index, push: nil))
        }
    }

    func testASnapshotKeepsARelayBaseThatIsNotTheIndexBase() async {
        await withDefaults { defaults in
            let relay = "https://relay.example/live"
            defaults.set(stored(relay: relay), forKey: "rainbrook.nodeSettings")
            let model = NodeSettingsModel(http: NodeHTTP([]), defaults: defaults)
            XCTAssertEqual(model.services, Services(index: index, imageCache: imageCache, lyrics: nil, relay: relay, push: nil))
            XCTAssertEqual(model.advertised.relay, relay)
        }
    }

    /// musicindex ADR 0172 R-PUSH-2: the push base comes from the service list, also after a new start of the app.
    func testASnapshotKeepsThePushBase() async {
        await withDefaults { defaults in
            let push = "https://push.example"
            defaults.set(stored(relay: nil, push: push), forKey: "rainbrook.nodeSettings")
            let model = NodeSettingsModel(http: NodeHTTP([]), defaults: defaults)
            XCTAssertEqual(model.services.push, push)
        }
    }

    /// musicindex ADR 0157 R-NODE-4 item 5 and Check 2.
    func testTheSettingsHaveNoLyricsOverrideAndIgnoreAStoredOne() async throws {
        XCTAssertEqual(Mirror(reflecting: NodeSettingsDraft()).children.compactMap(\.label),
                       ["address", "index", "imageCache"],
                       "musicindex ADR 0157 R-NODE-4 item 5: the node settings have no lyrics override. Remove the field.")
        try await withDefaults { defaults in
            defaults.set(stored(relay: nil), forKey: "rainbrook.nodeSettings")
            let model = NodeSettingsModel(http: NodeHTTP([list, .status(200)]), defaults: defaults)
            XCTAssertEqual(model.settings, draft)

            await model.save(model.settings)

            XCTAssertEqual(model.result, .saved)
            XCTAssertNil(model.services.lyrics)
            let bytes = try XCTUnwrap(defaults.data(forKey: "rainbrook.nodeSettings"))
            XCTAssertFalse(String(decoding: bytes, as: UTF8.self).contains("lyrics"))
        }
    }

    func testDebugIndexBaseSkipsTheServiceList() async {
        await withDefaults { defaults in
            let http = NodeHTTP([.status(200)])
            let debug = URL(string: "https://index.invalid")!
            let model = NodeSettingsModel(http: http, defaults: defaults, debugIndexBase: debug)
            await model.refreshAtStart()
            let initialRequests = await http.requests
            XCTAssertTrue(initialRequests.isEmpty)
            await model.save(draft)
            XCTAssertEqual(model.indexBase, debug)
            let requests = await http.requests
            XCTAssertEqual(requests, [nodeOptionsUrl(baseUrl: debug.absoluteString)])
        }
    }
}

private actor NodeHTTP: MusicIndexHTTP {
    enum Reply {
        case status(Int, String = "")
        case failure
    }

    private var replies: ArraySlice<Reply>
    private(set) var requests: [String] = []

    init(_ replies: [Reply]) { self.replies = replies[...] }

    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        requests.append(url.absoluteString)
        switch replies.popFirst() {
        case .status(let status, let text): return (status, nil, Data(text.utf8))
        case .failure, nil: throw URLError(.notConnectedToInternet)
        }
    }

    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        XCTFail("The node settings send GET requests.")
        throw URLError(.unsupportedURL)
    }
}
