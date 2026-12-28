import Foundation
import MusicIndexFFI
@testable import RainbrookCore
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// musicindex ADR 0172 R-PUSH-7, R-PUSH-9 and R-PUSH-10, with the crate and a substitute push sender.
@MainActor
final class PushModelTests: XCTestCase {
    private let base = "https://node.example"
    private let feed = "11111111-1111-4111-8111-111111111111"
    private let artistFeed = "22222222-2222-4222-8222-222222222222"

    /// The Keychain and the push sender write one journal, so a test can examine the sequence.
    private final class World: SecretStore, PushHTTP, PushPermission, @unchecked Sendable {
        struct Failure: Error {}
        private let lock = NSLock()
        private var journalValue: [String] = []
        private var requestsValue: [URLRequest] = []
        private var textValue: String?
        var readFails = false
        var writeFails = false
        var allowed = true
        var requestCount = 0
        var maxFeeds = 1000
        var topic = "org.example.app"
        var answers: [String: PushHTTPResponse] = [:]

        var journal: [String] { lock.withLock { journalValue } }
        var requests: [URLRequest] { lock.withLock { requestsValue } }
        var text: String? { lock.withLock { textValue } }
        func clear() { lock.withLock { journalValue = []; requestsValue = [] } }

        func read() async throws -> String? {
            if readFails { throw Failure() }
            return text
        }
        func write(_ value: String) async throws {
            if writeFails { throw Failure() }
            lock.withLock { textValue = value; journalValue.append("save") }
        }
        func delete() async throws { lock.withLock { textValue = nil; journalValue.append("remove") } }

        func isAllowed() async -> Bool { allowed }
        func request() async -> Bool { requestCount += 1; return allowed }

        func send(_ request: URLRequest) async throws -> PushHTTPResponse {
            let line = "\(request.httpMethod!) \(request.url!.path)"
            lock.withLock { requestsValue.append(request); journalValue.append(line) }
            if let answer = answers[line] { return answer }
            switch line {
            case "GET /v1/push/key":
                return PushHTTPResponse(status: 200, body: Data("""
                {"vapid_key":"key","max_feeds":\(maxFeeds),"apns_topic":"\(topic)"}
                """.utf8))
            case "POST /v1/push/registrations":
                return PushHTTPResponse(status: 201, body: Data(#"{"id":"id1","secret":"secret1"}"#.utf8))
            case "PUT /v1/push/registrations/id1":
                return PushHTTPResponse(status: 200, body: Data(#"{"confirm":false}"#.utf8))
            default: return PushHTTPResponse(status: 204)
            }
        }
    }

    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() async throws {
        suite = "PushModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() async throws { defaults.removePersistentDomain(forName: suite) }

    private func model(_ world: World) -> PushModel {
        let model = PushModel(bundleID: "org.example.app", sandbox: true, defaults: defaults, secrets: world,
                              http: world, permission: world)
        model.requestToken = { [weak model] in model?.receive(deviceToken: Data([0x0a, 0xff])) }
        return model
    }

    private func sources(base: String?, isNodeRead: Bool = true, stations: [String] = [], artists: [String] = [],
                         artistsKnown: Bool = true) -> PushSources {
        PushSources(base: base, isNodeRead: isNodeRead, showExplicit: false,
                    stationFeeds: stations.map { PushFeed(feedGuid: $0, group: .podcast) },
                    artistFeeds: artists.map { LibraryPushFeed(feedGuid: $0, explicit: false, group: .music) },
                    artistFeedsKnown: artistsKnown)
    }

    private func wait(_ text: String, file: StaticString = #filePath, line: UInt = #line,
                      until condition: () -> Bool) async throws {
        for _ in 0..<400 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("No result: \(text)", file: file, line: line)
    }

    /// Gives the steps that are not ready time to occur, before a test says that nothing occurs.
    private func settle() async throws { try await Task.sleep(for: .milliseconds(100)) }

    private func code(_ id: String = "id1") -> Data { Data(#"{"aps":{},"type":"code","id":"\#(id)","code":"code1"}"#.utf8) }

    private func live(_ guid: String) -> Data {
        Data(#"{"type":"live","feed_guid":"\#(guid)","live_item_guid":"x","feed_title":"Show","live_item_title":""}"#.utf8)
    }

    /// Makes a confirmed registration with one bell.
    private func registered(_ world: World) async throws -> PushModel {
        let model = model(world)
        model.setSources(sources(base: base))
        model.open()
        try await wait("the bell") { model.bell(feedGuid: self.feed) != nil }
        let accepted = await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        XCTAssertTrue(accepted)
        try await wait("the registration") { world.text?.contains("secret1") == true }
        XCTAssertFalse(model.receive(code()))
        try await wait("the confirmation") { model.state == .on }
        try await wait("the last save") { world.text?.contains(#""waits_for_code":false"#) == true }
        return model
    }

    func testRegistrationSavesBeforeEachRequest() async throws {
        let world = World()
        let model = try await registered(world)
        XCTAssertEqual(world.journal, ["GET /v1/push/key", "save", "POST /v1/push/registrations", "save",
                                       "POST /v1/push/registrations/id1/confirm", "save"])
        XCTAssertEqual(model.bell(feedGuid: feed), true)
        let post = world.requests[1]
        XCTAssertEqual(post.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertNil(post.value(forHTTPHeaderField: "Authorization"))
        XCTAssertFalse(post.httpShouldHandleCookies)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(post.httpBody)) as? [String: Any])
        XCTAssertEqual(body["feed_guids"] as? [String], [feed])
        XCTAssertEqual(body["address"] as? [String: String],
                       ["type": "apns", "token": "0aff", "environment": "sandbox"])
        XCTAssertEqual(world.requests[2].value(forHTTPHeaderField: "Authorization"), "Bearer secret1")
    }

    /// The choices give an empty list until the node answer is known. The first target must not delete the registration.
    func testALaunchKeepsTheRegistration() async throws {
        let world = World()
        _ = try await registered(world)
        world.clear()
        let next = model(world)
        next.setSources(sources(base: base))
        next.open()
        try await wait("the state") { next.state == .on }
        try await settle()
        XCTAssertEqual(world.journal, [])
        XCTAssertEqual(next.bell(feedGuid: feed), true)
    }

    /// R-PUSH-9 item 10: with no address of the push sender, only a node that the app read deletes the registration.
    func testANodeThatIsNotReadKeepsTheRegistration() async throws {
        let world = World()
        _ = try await registered(world)
        let stored = world.text
        world.clear()
        let next = model(world)
        next.setSources(sources(base: nil, isNodeRead: false))
        next.open()
        try await settle()
        XCTAssertEqual(world.journal, [])
        XCTAssertEqual(world.text, stored)
        next.setSources(sources(base: nil))
        try await wait("the delete") { world.journal.contains("DELETE /v1/push/registrations/id1") }
    }

    func testTheLastBellOffDeletesTheRegistration() async throws {
        let world = World()
        let model = try await registered(world)
        world.clear()
        await model.setBell(feedGuid: feed, on: false, group: .podcast, title: "Show")
        try await wait("the delete") { world.journal.contains("DELETE /v1/push/registrations/id1") }
        XCTAssertEqual(world.journal.first, "save")
        try await wait("the empty registration") { world.text?.contains("secret1") == false }
        XCTAssertEqual(model.state, .off)
    }

    /// iOS keeps the Keychain item of an earlier installation, but not the choices.
    func testANewInstallationDeletesTheOldRegistration() async throws {
        let world = World()
        _ = try await registered(world)
        defaults.removePersistentDomain(forName: suite)
        world.clear()
        let next = model(world)
        next.setSources(sources(base: base))
        next.open()
        try await wait("the delete") { world.journal.contains("DELETE /v1/push/registrations/id1") }
    }

    func testNoPermissionDeletesTheRegistrationAndKeepsTheChoice() async throws {
        let world = World()
        let model = try await registered(world)
        world.allowed = false
        model.close()
        model.open()
        try await wait("the delete") { world.journal.contains("DELETE /v1/push/registrations/id1") }
        XCTAssertEqual(model.bell(feedGuid: feed), false)
        world.allowed = true
        model.close()
        model.open()
        try await wait("the bell") { model.bell(feedGuid: self.feed) == true }
    }

    /// **Remove** of the list **Shows with the bell on** needs no permission (musicindex ADR 0172 R-PUSH-11 item 8).
    func testRemoveNeedsNoPermission() async throws {
        let world = World()
        let model = try await registered(world)
        XCTAssertEqual(model.view.bells, [PushBell(feedGuid: feed, group: .podcast, title: "Show")])
        world.allowed = false
        model.close()
        model.open()
        try await wait("the delete") { world.journal.contains("DELETE /v1/push/registrations/id1") }
        XCTAssertEqual(model.view.bells.count, 1)
        let questions = world.requestCount
        await model.removeBell(feedGuid: feed)
        XCTAssertEqual(world.requestCount, questions)
        XCTAssertEqual(model.view.bells, [])
    }

    /// **Remove** clears the choice, and the switch controls the show again. The bell of the Live tab silences the show.
    func testRemovePutsTheShowBackUnderTheSwitch() async throws {
        let world = World()
        let model = try await registered(world)
        model.setSources(sources(base: base, stations: [feed]))
        await model.setStations(true)
        await model.removeBell(feedGuid: feed)
        XCTAssertEqual(model.view.bells, [])
        XCTAssertEqual(model.bell(feedGuid: feed), true)
        await model.setBell(feedGuid: feed, on: false, group: .podcast, title: "Show")
        XCTAssertEqual(model.bell(feedGuid: feed), false)
        await model.removeBell(feedGuid: feed)
        XCTAssertEqual(model.bell(feedGuid: feed), true)
    }

    /// The bell button and **Remove** of the Settings page each close the pill of the bell, and the pill of a different
    /// show stays (musicindex ADR 0172 R-PUSH-11 items 4 and 11).
    func testABellThatGoesOffClosesItsPillInEachLocation() async throws {
        let world = World()
        let model = try await registered(world)
        var pills = UndoPills()
        model.bellOff = { _ = pills.bellOff(feedGuid: $0, nowMs: 100) }
        let locations: [@MainActor (String) async -> Void] = [
            { await model.setBell(feedGuid: $0, on: false, group: .podcast, title: "Show") },
            { await model.removeBell(feedGuid: $0) }
        ]
        for goOff in locations {
            await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
            _ = pills.bellOn(feedGuid: feed, title: "Show", time: .usual, nowMs: 0)
            await goOff("other")
            let undo = try XCTUnwrap(pills.view.pill?.undo)
            await goOff(feed)
            XCTAssertEqual(model.bell(feedGuid: feed), false)
            XCTAssertNil(pills.view.pill)
            XCTAssertEqual(pills.undo(number: undo, nowMs: 200), [])
        }
    }

    /// **Undo** puts back each earlier choice: none, off and on.
    func testUndoPutsBackTheEarlierChoice() async throws {
        let world = World()
        let model = try await registered(world)
        model.setSources(sources(base: base, stations: [feed]))
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        await model.undoBell(feedGuid: feed)
        XCTAssertEqual(model.view.bells.count, 1)

        await model.setBell(feedGuid: feed, on: false, group: .podcast, title: "Show")
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        await model.undoBell(feedGuid: feed)
        await model.setStations(true)
        XCTAssertEqual(model.bell(feedGuid: feed), false)

        await model.removeBell(feedGuid: feed)
        await model.setStations(false)
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        await model.undoBell(feedGuid: feed)
        XCTAssertEqual(model.bell(feedGuid: feed), false)
        await model.setStations(true)
        XCTAssertEqual(model.bell(feedGuid: feed), true)
    }

    func testARefusalKeepsTheSwitchOff() async throws {
        let world = World()
        world.allowed = false
        let model = model(world)
        model.setSources(sources(base: base, stations: [feed]))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        XCTAssertEqual(world.requestCount, 0)
        let accepted = await model.setStations(true)
        XCTAssertFalse(accepted)
        XCTAssertEqual(world.requestCount, 1)
        XCTAssertFalse(model.view.stationsOn)
        XCTAssertNil(defaults.string(forKey: PushModel.choicesKey))
    }

    func testANodeWithNoPushOrADifferentTopicShowsNoBell() async throws {
        for topic in [nil, "org.example.other"] {
            let world = World()
            world.topic = topic ?? ""
            let model = model(world)
            model.setSources(sources(base: topic == nil ? nil : base))
            model.open()
            try await settle()
            XCTAssertNil(model.bell(feedGuid: feed))
            XCTAssertEqual(world.journal, topic == nil ? [] : ["GET /v1/push/key", "save"])
        }
    }

    func testTheArtistSwitchGoesToTheLibraryAndWaitsForItsFeeds() async throws {
        let world = World()
        let model = model(world)
        var given: [Bool] = []
        model.setLibraryArtists = { given.append($0) }
        model.setSources(sources(base: base, artistsKnown: false))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        await model.setArtists(true)
        XCTAssertEqual(given, [true])
        XCTAssertFalse(model.view.feedsKnown)
        model.setSources(sources(base: base, artists: [artistFeed]))
        try await wait("the registration") { world.journal.contains("POST /v1/push/registrations") }
    }

    func testAFailedSaveSendsNoRequest() async throws {
        let world = World()
        let model = model(world)
        model.setSources(sources(base: base))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        try await wait("the save") { world.text != nil }
        world.clear()
        world.writeFails = true
        world.answers["POST /v1/push/registrations"] = PushHTTPResponse(status: 201,
                                                                       body: Data(#"{"id":"id1","secret":"s"}"#.utf8))
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        try await wait("the post") { world.journal.contains("POST /v1/push/registrations") }
        _ = model.receive(code())
        try await settle()
        XCTAssertFalse(world.journal.contains("POST /v1/push/registrations/id1/confirm"))
        world.writeFails = false
        model.close()
        model.open()
        try await wait("the stored secret") { world.text?.contains("id1") == true }
        XCTAssertTrue(world.journal.firstIndex(of: "save")! < world.journal.firstIndex(of: "PUT /v1/push/registrations/id1")
                      ?? .max)
    }

    func testAnUnreadableKeychainMakesNoRegistration() async throws {
        let world = World()
        _ = try await registered(world)
        let stored = world.text
        world.clear()
        world.readFails = true
        let next = model(world)
        next.setSources(sources(base: base))
        next.open()
        try await settle()
        XCTAssertEqual(world.journal, [])
        XCTAssertEqual(world.text, stored)
        world.readFails = false
        next.close()
        next.open()
        try await wait("the state") { next.state == .on }
    }

    func testRetryAfterGivesOneClockEvent() async throws {
        let world = World()
        world.answers["POST /v1/push/registrations"] = PushHTTPResponse(status: 429, retryAfter: "0")
        let model = model(world)
        model.setSources(sources(base: base))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        try await wait("the post") { world.journal.contains("POST /v1/push/registrations") }
        world.answers = [:]
        try await wait("the second post") { world.text?.contains("secret1") == true }
    }

    func testAnOpeningWithNoPermissionDoesNotRepeatAFailedRegistration() async throws {
        let world = World()
        world.answers["POST /v1/push/registrations"] = PushHTTPResponse(status: 503)
        let model = model(world)
        model.setSources(sources(base: base))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        try await wait("the failure") { model.state == .failed }
        world.clear()
        world.allowed = false
        model.close()
        model.open()
        try await wait("the state") { model.state == .off }
        try await settle()
        XCTAssertFalse(world.journal.contains("POST /v1/push/registrations"))
    }

    /// R-PUSH-5 item 4: the app registers while it is open.
    func testARepeatInTheBackgroundWaitsForTheNextOpening() async throws {
        let world = World()
        world.answers["POST /v1/push/registrations"] = PushHTTPResponse(status: 429, retryAfter: "1")
        let model = model(world)
        model.setSources(sources(base: base))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        await model.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        try await wait("the post") { world.journal.contains("POST /v1/push/registrations") }
        world.answers = [:]
        world.clear()
        model.close()
        try await Task.sleep(for: .milliseconds(1300))
        XCTAssertFalse(world.journal.contains("POST /v1/push/registrations"))
        model.open()
        try await wait("the registration") { world.text?.contains("secret1") == true }
    }

    /// A tap on the notification of a code starts the app before the Keychain gives the registration.
    func testACodeAtTheLaunchConfirmsTheRegistration() async throws {
        let world = World()
        let first = model(world)
        first.setSources(sources(base: base))
        first.open()
        try await wait("the key") { first.view.nodeHasPush }
        await first.setBell(feedGuid: feed, on: true, group: .podcast, title: "Show")
        try await wait("the registration") { world.text?.contains("secret1") == true }
        world.clear()
        let next = model(world)
        next.receiveTap(code())
        next.setSources(sources(base: base))
        next.open()
        try await wait("the confirmation") { next.state == .on }
        XCTAssertTrue(world.journal.contains("POST /v1/push/registrations/id1/confirm"))
        XCTAssertNil(next.tappedShow)
    }

    func testLeftOutReachesTheView() async throws {
        let world = World()
        world.maxFeeds = 1
        let model = model(world)
        model.setSources(sources(base: base, stations: [feed, artistFeed]))
        model.open()
        try await wait("the key") { model.view.nodeHasPush }
        await model.setStations(true)
        XCTAssertEqual(model.leftOut, 1)
    }

    func testAReceivedPushAndATap() async throws {
        let world = World()
        let model = model(world)
        XCTAssertTrue(model.receive(live(feed)))
        XCTAssertFalse(model.receive(Data(#"{"type":"other"}"#.utf8)))
        // The tap that starts the app comes before the choices have the stations.
        model.receiveTap(live(feed))
        XCTAssertNil(model.tappedShow)
        model.setSources(sources(base: nil, stations: [feed]))
        model.open()
        try await wait("the show") { model.tappedShow != nil }
        XCTAssertEqual(model.tappedShow?.route, .podcast(target: .show(feedGuid: feed, title: "Show")))
        model.finishShow()
        XCTAssertNil(model.tappedShow)
    }

    func testTheSandboxComesFromTheProfile() {
        func profile(_ value: String) -> Data {
            Data([0x30, 0xff]) + Data("<key>aps-environment</key>\n\t<string>\(value)</string><string>development</string>".utf8)
        }
        XCTAssertTrue(isPushSandbox(profile: profile("development")))
        XCTAssertFalse(isPushSandbox(profile: profile("production")))
        XCTAssertFalse(isPushSandbox(profile: Data("<string>development</string>".utf8)))
        XCTAssertFalse(isPushSandbox(profile: nil))
    }
}
