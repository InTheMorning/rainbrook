import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The relay sequence of `NWCClient`. musicindex-lib makes and reads each event. Its case file tests the event
/// rules (musicindex ADR 0123 R-NWC-2). The fake wallet sends the signed events of that case file.
final class NWCClientTests: XCTestCase {
    private var cases: NWCCases!

    override func setUpWithError() throws {
        cases = try NWCCases.load()
    }

    private func makeClient(
        _ wallet: FakeWallet, _ messages: RecordingMessages, timeout: Duration = .seconds(10)
    ) throws -> NWCClient {
        let uri = try cases.walletInfo("nip44_v2 listed").uri
        return NWCClient(connection: try NWCConnection(uri: uri), connector: wallet, timeout: timeout, messages: messages)
    }

    private func wallet(info: [String], responses: [FakeWallet.Response] = []) throws -> FakeWallet {
        FakeWallet(
            infoEvents: try info.map { try cases.walletInfo($0).event },
            responses: try responses.map { try $0.resolved(cases) }
        )
    }

    // MARK: - Success

    func testGetInfoWithNIP44WalletGivesAliasMethodsAndEncryption() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.events(["get_info result"])])
        let messages = RecordingMessages()

        let info = try await makeClient(wallet, messages).getInfo()

        XCTAssertEqual(info.alias, "Test wallet")
        XCTAssertEqual(info.methods, ["get_info", "pay_invoice"])
        XCTAssertEqual(info.encryption, "nip44_v2")
        XCTAssertFalse(info.supportsKeysend)
        XCTAssertEqual(messages.requests, [.getInfo])
        let sent = await wallet.receivedRequestEvents
        let event = try XCTUnwrap(sent.first.flatMap { try JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] })
        XCTAssertEqual(event["kind"] as? Int, 23194)
        let tags = try XCTUnwrap(event["tags"] as? [[String]])
        XCTAssertTrue(tags.contains(["p", wallet.walletPublicKey]), "The request event must have a p tag with the wallet key.")
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testGetInfoWithNoEncryptionTagUsesNIP04AndTheMethodsOfTheInfoEvent() async throws {
        let wallet = try wallet(info: ["no encryption tag"], responses: [.events(["payment result with nip04"])])

        let info = try await makeClient(wallet, RecordingMessages()).getInfo()

        XCTAssertEqual(info.encryption, "nip04")
        XCTAssertNil(info.alias)
        XCTAssertEqual(info.methods, ["get_info", "pay_invoice"], "Without a result methods list, the info event methods apply.")
    }

    // MARK: - Wallet and relay errors

    func testWalletErrorResponseThrowsWalletError() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.events(["wallet error"])])

        await assertThrows(
            try makeClient(wallet, RecordingMessages()),
            equals: .walletError(code: "INSUFFICIENT_BALANCE", message: "The balance is too low.")
        )
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testResponseWithNoResultThrowsInvalidResponse() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.events(["no result and no error"])])

        await assertThrows(try makeClient(wallet, RecordingMessages()), equals: .invalidResponse)
    }

    func testRelayRejectionThrowsRelayRejected() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.rejected(message: "duplicate: already have this event")])

        await assertThrows(try makeClient(wallet, RecordingMessages()), equals: .relayRejected("duplicate: already have this event"))
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testNoInfoEventThrowsNoInfoEvent() async throws {
        let wallet = try wallet(info: [])

        await assertThrows(try makeClient(wallet, RecordingMessages()), equals: .noInfoEvent)
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testInfoEventWithNoKnownCipherThrowsUnsupportedEncryption() async throws {
        let wallet = try wallet(info: ["no known cipher"])

        await assertThrows(try makeClient(wallet, RecordingMessages()), equals: .unsupportedEncryption)
    }

    // MARK: - Forged events

    func testForgedInfoEventsAreIgnoredAndTheWalletEventApplies() async throws {
        let wallet = try wallet(
            info: ["event of a different key", "signature of a different event", "nip44_v2 listed"],
            responses: [.events(["get_info result"])]
        )

        let info = try await makeClient(wallet, RecordingMessages()).getInfo()

        XCTAssertEqual(info.encryption, "nip44_v2")
    }

    func testOnlyForgedInfoEventsThrowNoInfoEvent() async throws {
        let wallet = try wallet(info: ["event of a different key", "signature of a different event"])

        await assertThrows(try makeClient(wallet, RecordingMessages()), equals: .noInfoEvent)
    }

    func testWrongSignatureResponseIsIgnoredAndTimesOut() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.events(["signature of a different event"])])

        await assertThrows(try makeClient(wallet, RecordingMessages(), timeout: .milliseconds(200)), equals: .timeout)
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testDifferentPublicKeyResponseIsIgnoredAndTimesOut() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.events(["event of a different key"])])

        await assertThrows(try makeClient(wallet, RecordingMessages(), timeout: .milliseconds(200)), equals: .timeout)
    }

    // MARK: - Timeout

    func testWalletThatDoesNotAnswerThrowsTimeoutWithin200Milliseconds() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.noResponse])
        let client = try makeClient(wallet, RecordingMessages(), timeout: .milliseconds(200))

        let clock = ContinuousClock()
        let start = clock.now
        await assertThrows(client, equals: .timeout)
        let elapsed = clock.now - start
        XCTAssertLessThan(elapsed, .seconds(1), "The timeout must not wait much longer than the configured limit.")
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    // MARK: - Payments

    /// A node key for the keysend tests: 66 hexadecimal characters.
    private let nodePubkey = "02" + String(repeating: "ab", count: 32)

    func testPayTwoKeysendPaymentsGivesTwoPaidAndSendsTheTwoRequests() async throws {
        let wallet = try wallet(
            info: ["nip44_v2 listed"], responses: [.events(["payment result"]), .events(["payment result"])]
        )
        let messages = RecordingMessages()
        let first = KeysendPayment(
            amountMsat: 21000, pubkey: nodePubkey,
            tlvRecords: [TLVRecord(type: 7629169, value: "7b7d"), TLVRecord(type: 696969, value: "6162")]
        )
        let second = KeysendPayment(amountMsat: 1000, pubkey: nodePubkey, tlvRecords: [])

        let outcomes = try await makeClient(wallet, messages).pay(
            [.keysend(first), .keysend(second)], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.paid, .paid])
        XCTAssertEqual(messages.requests, [
            .payKeysend(amountMsat: 21000, pubkey: nodePubkey, tlvRecords: [
                NwcTlvRecord(tlvType: 7629169, value: "7b7d"), NwcTlvRecord(tlvType: 696969, value: "6162")
            ]),
            .payKeysend(amountMsat: 1000, pubkey: nodePubkey, tlvRecords: [])
        ])
        let sent = await wallet.receivedRequestEvents
        XCTAssertEqual(sent.count, 2)
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testPayInvoiceWithNIP04SendsTheInvoice() async throws {
        let wallet = try wallet(info: ["only nip04 listed"], responses: [.events(["payment result with nip04"])])
        let messages = RecordingMessages()

        let outcomes = try await makeClient(wallet, messages).pay(
            [.invoice("lnbc210n1ptestinvoice")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.paid])
        XCTAssertEqual(messages.requests, [.payInvoice(invoice: "lnbc210n1ptestinvoice")])
    }

    func testWalletWithoutPayKeysendGivesUnsupportedAndReceivesNoKeysendRequest() async throws {
        let wallet = try wallet(info: ["no encryption tag"], responses: [.events(["payment result with nip04"])])
        let messages = RecordingMessages()
        let keysend = KeysendPayment(amountMsat: 1000, pubkey: nodePubkey, tlvRecords: [])

        let outcomes = try await makeClient(wallet, messages).pay(
            [.keysend(keysend), .invoice("lnbc10n1ptest")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.unsupported, .paid])
        XCTAssertEqual(messages.requests, [.payInvoice(invoice: "lnbc10n1ptest")])
        let sent = await wallet.receivedRequestEvents
        XCTAssertEqual(sent.count, 1)
    }

    func testWalletErrorGivesWalletErrorAndTheNextPaymentIsSent() async throws {
        let wallet = try wallet(
            info: ["nip44_v2 listed"], responses: [.events(["wallet error"]), .events(["payment result"])]
        )
        let messages = RecordingMessages()

        let outcomes = try await makeClient(wallet, messages).pay(
            [.invoice("lnbc1a"), .invoice("lnbc1b")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.walletError(code: "INSUFFICIENT_BALANCE", message: "The balance is too low."), .paid])
        XCTAssertEqual(messages.requests, [.payInvoice(invoice: "lnbc1a"), .payInvoice(invoice: "lnbc1b")])
    }

    func testInvalidResponseGivesInvalidResponseAndTheNextPaymentIsSent() async throws {
        let wallet = try wallet(
            info: ["nip44_v2 listed"], responses: [.events(["result that is text"]), .events(["payment result"])]
        )

        let outcomes = try await makeClient(wallet, RecordingMessages()).pay(
            [.invoice("lnbc1a"), .invoice("lnbc1b")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.invalidResponse, .paid])
    }

    func testRelayRejectionGivesRelayRejectedWalletErrorAndTheNextPaymentIsSent() async throws {
        let wallet = try wallet(
            info: ["nip44_v2 listed"], responses: [.rejected(message: "blocked: rate limit"), .events(["payment result"])]
        )

        let outcomes = try await makeClient(wallet, RecordingMessages()).pay(
            [.invoice("lnbc1a"), .invoice("lnbc1b")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.walletError(code: "RELAY_REJECTED", message: "blocked: rate limit"), .paid])
    }

    func testRequestWithNoResponseTimesOutAndTheNextPaymentIsSent() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.noResponse, .events(["payment result"])])
        let client = try makeClient(wallet, RecordingMessages())

        let clock = ContinuousClock()
        let start = clock.now
        let outcomes = try await client.pay([.invoice("lnbc1a"), .invoice("lnbc1b")], requestTimeout: .milliseconds(200))
        let elapsed = clock.now - start

        XCTAssertEqual(outcomes, [.timeout, .paid])
        XCTAssertGreaterThanOrEqual(elapsed, .milliseconds(200), "The timeout must wait for the request time limit.")
        XCTAssertLessThan(elapsed, .seconds(1), "The timeout must not wait much longer than the request time limit.")
        let sent = await wallet.receivedRequestEvents
        XCTAssertEqual(sent.count, 2, "The payment after the timeout must still be sent.")
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testForgedResponseFromADifferentKeyIsIgnored() async throws {
        let wallet = try wallet(
            info: ["nip44_v2 listed"], responses: [.events(["event of a different key", "payment result"])]
        )

        let outcomes = try await makeClient(wallet, RecordingMessages()).pay(
            [.invoice("lnbc1a")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.paid], "The forged response must have no effect.")
    }

    func testConnectionErrorGivesTimeoutForTheRequestInFlightAndNotSentForTheRest() async throws {
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.connectionFailure])

        let outcomes = try await makeClient(wallet, RecordingMessages()).pay(
            [.invoice("lnbc1a"), .invoice("lnbc1b")], requestTimeout: .milliseconds(500)
        )

        XCTAssertEqual(outcomes, [.timeout, .notSent], "The first request was sent, so its result is not known.")
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    func testPayWithNoInfoEventThrowsNoInfoEventAndClosesTheConnection() async throws {
        let wallet = try wallet(info: [])

        do {
            _ = try await makeClient(wallet, RecordingMessages()).pay([.invoice("lnbc1a")], requestTimeout: .milliseconds(500))
            XCTFail("Expected pay(_:requestTimeout:) to throw.")
        } catch {
            XCTAssertEqual(error as? NWCClient.Error, .noInfoEvent)
        }
        let sent = await wallet.receivedRequestEvents
        XCTAssertEqual(sent, [])
        let closeCount = await wallet.closeCount
        XCTAssertEqual(closeCount, 1)
    }

    // MARK: - An isolated connection (a sub-wallet)

    /// The methods that Alby Hub gives an isolated connection, on a node backend with keysend.
    private let subWalletMethods = [
        "get_info", "get_budget", "pay_invoice", "pay_keysend", "multi_pay_invoice", "multi_pay_keysend"
    ]

    func testSubWalletConnectionSupportsKeysend() async throws {
        // The response has no list of methods, so the info event applies.
        let wallet = try wallet(info: ["nip44_v2 listed"], responses: [.events(["payment result"])])

        let info = try await makeClient(wallet, RecordingMessages(methods: subWalletMethods)).getInfo()

        XCTAssertEqual(info.methods, subWalletMethods)
        XCTAssertTrue(info.supportsKeysend)
        XCTAssertNil(WalletStatusText.keysendWarning(info))
    }

    /// Pays 100 sats to a node and 100 sats to a Lightning address with no keysend path.
    private func boostWithSubWallet(
        _ responses: [FakeWallet.Response]
    ) async throws -> (parts: [BoostPartResult], requests: [NwcRequest]) {
        let invoice = subWalletInvoice
        let fetcher = FakeLNURLFetcher([
            "https://pay.io/.well-known/lnurlp/alice": (200, """
            {"tag":"payRequest","callback":"https://pay.io/cb","minSendable":1000,"maxSendable":1000000000}
            """),
            "https://pay.io/cb?amount=100000": (200, "{\"pr\":\"\(invoice)\"}")
        ])
        let messages = RecordingMessages(methods: subWalletMethods)
        let client = try makeClient(try wallet(info: ["nip44_v2 listed"], responses: responses), messages)
        let kinds: [RelayDestinationKind] = [
            .node(pubkey: nodePubkey), .lightningAddress(name: "alice", host: "pay.io")
        ]
        let parts = kinds.map {
            BoostPart(destination: RelayValueDestination(
                kind: $0, name: nil, split: 50, fee: false, customKey: nil, customValue: nil
            ), msat: 100_000)
        }
        let payload = try XCTUnwrap(decodeLiveValue(body: Data("""
        { "title": "T", "eventGuid": "e", "blockGuid": "b", "value": { "destinations": [] } }
        """.utf8)))
        let result = await BoostPayerRunner(wallet: client, fetcher: fetcher).pay(
            parts: parts, payload: payload, amountSats: 200,
            sender: BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: nil),
            context: BoostContext(action: .boost, uuid: "6f1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d", show: nil, songFeedTitle: nil, feed: nil, positionSeconds: nil)
        )
        return (result.parts, messages.requests)
    }

    private let subWalletInvoice =
        "lnbc1u1pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdq5xysxxatsyp3k7enxv4js"

    func testSubWalletPaysANodeAndALightningAddress() async throws {
        let boost = try await boostWithSubWallet([.events(["payment result"]), .events(["payment result"])])

        XCTAssertEqual(boost.parts.map(\.result), [.confirmed, .confirmed])
        XCTAssertEqual(boost.requests.count, 2)
        guard case .payKeysend(100_000, nodePubkey, _) = boost.requests.first else {
            return XCTFail("Expected a keysend request for the node.")
        }
        XCTAssertEqual(boost.requests.last, .payInvoice(invoice: subWalletInvoice))
    }

    func testSubWalletWithALowBalanceKeepsTheErrorOfEachPart() async throws {
        let boost = try await boostWithSubWallet([.events(["payment result"]), .events(["wallet error"])])

        XCTAssertEqual(boost.parts.map(\.result), [.confirmed, .failed])
        XCTAssertEqual(
            boost.parts.last?.failure, .walletError(code: "INSUFFICIENT_BALANCE", message: "The balance is too low.")
        )
    }

    // MARK: - Helpers

    private func assertThrows(
        _ client: @autoclosure () throws -> NWCClient, equals expected: NWCClient.Error,
        file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            _ = try await client().getInfo()
            XCTFail("Expected getInfo() to throw \(expected).", file: file, line: line)
        } catch let error as NWCClient.Error {
            XCTAssertEqual(error, expected, file: file, line: line)
        } catch {
            XCTFail("Expected an NWCClient.Error, got \(error).", file: file, line: line)
        }
    }
}

/// The functions of the binding, with one change: each request event gets the id that the response cases
/// refer to. The real request event goes to the relay. This type also records each request.
private final class RecordingMessages: NWCMessages, @unchecked Sendable {
    private let binding = BindingNWCMessages()
    private let lock = NSLock()
    private var recorded: [NwcRequest] = []
    /// The methods that replace the methods of the info event, or nil. No case has the list of an isolated connection.
    private let methods: [String]?

    init(methods: [String]? = nil) {
        self.methods = methods
    }

    var requests: [NwcRequest] {
        lock.withLock { recorded }
    }

    func walletInfo(uri: String, eventJSON: String) throws -> NwcWalletInfo {
        var info = try binding.walletInfo(uri: uri, eventJSON: eventJSON)
        if let methods { info.methods = methods }
        return info
    }

    func requestEvent(uri: String, info: NwcWalletInfo, request: NwcRequest, createdAt: UInt64) throws -> NwcRequestEvent {
        let event = try binding.requestEvent(uri: uri, info: info, request: request, createdAt: createdAt)
        lock.withLock { recorded.append(request) }
        return NwcRequestEvent(eventId: NWCCases.requestEventID, eventJson: event.eventJson)
    }

    func response(uri: String, info: NwcWalletInfo, requestEventID: String, eventJSON: String) throws -> NwcResponse {
        try binding.response(uri: uri, info: info, requestEventID: requestEventID, eventJSON: eventJSON)
    }
}

/// A fake Nostr Wallet Connect wallet, reached over a fake relay connection.
///
/// This actor plays both roles: `RelayConnecting` opens the connection, and `RelayConnection` carries the
/// NIP-01 text messages. It sends the signed events of the case file of musicindex-lib.
private actor FakeWallet: RelayConnecting, RelayConnection {
    /// How the wallet answers one request event.
    enum Response {
        /// The relay accepts the request, then sends the response cases with these names.
        case events([String])
        case rejected(message: String)
        /// The connection fails, and each subsequent receive throws.
        case connectionFailure
        case noResponse

        func resolved(_ cases: NWCCases) throws -> Resolved {
            switch self {
            case .events(let names): .events(try names.map { try cases.response($0).event })
            case .rejected(let message): .rejected(message: message)
            case .connectionFailure: .connectionFailure
            case .noResponse: .noResponse
            }
        }
    }

    /// A response with the event text of each case.
    enum Resolved {
        case events([String])
        case rejected(message: String)
        case connectionFailure
        case noResponse
    }

    /// The key of the wallet secret 3.
    nonisolated let walletPublicKey = "f9308a019258c31049344f85f89d5229b531c845836f99b08601f113bce036f9"
    private let infoEvents: [String]
    /// The response for each request in sequence. After the last one, the wallet does not answer.
    private var responses: [Resolved]

    private var outgoing: [String] = []
    private var responseSubscriptionID: String?
    private var connectionFailed = false
    private(set) var closeCount = 0
    /// The JSON text of each request event, in sequence.
    private(set) var receivedRequestEvents: [String] = []

    init(infoEvents: [String], responses: [Resolved]) {
        self.infoEvents = infoEvents
        self.responses = responses
    }

    // MARK: - RelayConnecting

    func connect(to url: URL) async throws -> any RelayConnection {
        self
    }

    // MARK: - RelayConnection

    func send(_ text: String) async throws {
        handle(text)
    }

    /// Waits for the next message. The payment read task waits here before the client
    /// sends a request, so this method looks for a new message at a short interval.
    func receive() async throws -> String {
        while outgoing.isEmpty {
            if connectionFailed { throw FakeWalletConnectionError() }
            try await Task.sleep(for: .milliseconds(5))
        }
        return outgoing.removeFirst()
    }

    func close() async {
        closeCount += 1
    }

    // MARK: - Reading the client's messages

    private func handle(_ text: String) {
        guard let array = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [Any],
              let label = array.first as? String
        else {
            return
        }
        switch label {
        case "REQ":
            guard array.count == 3, let subscriptionID = array[1] as? String,
                  let filter = array[2] as? [String: Any], let kinds = filter["kinds"] as? [Int]
            else {
                return
            }
            if kinds.contains(13194) {
                outgoing += infoEvents.map { relayEventText(subscriptionID: subscriptionID, eventJSON: $0) }
                outgoing.append("[\"EOSE\",\"\(subscriptionID)\"]")
            } else if kinds.contains(23195) {
                responseSubscriptionID = subscriptionID
            }
        case "EVENT":
            guard array.count == 2, let event = array[1] as? [String: Any],
                  let data = try? JSONSerialization.data(withJSONObject: event)
            else {
                return
            }
            receivedRequestEvents.append(String(decoding: data, as: UTF8.self))
            respond(responses.isEmpty ? .noResponse : responses.removeFirst())
        default:
            break
        }
    }

    // MARK: - Sending the response

    private func respond(_ response: Resolved) {
        let id = NWCCases.requestEventID
        switch response {
        case .rejected(let message):
            outgoing.append("[\"OK\",\"\(id)\",false,\"\(message)\"]")
        case .noResponse:
            break
        case .connectionFailure:
            connectionFailed = true
        case .events(let events):
            outgoing.append("[\"OK\",\"\(id)\",true,\"\"]")
            guard let responseSubscriptionID else { return }
            outgoing += events.map { relayEventText(subscriptionID: responseSubscriptionID, eventJSON: $0) }
        }
    }

    /// Builds the NIP-01 relay-to-client shape: `["EVENT","<subscription_id>",<event>]`.
    private func relayEventText(subscriptionID: String, eventJSON: String) -> String {
        "[\"EVENT\",\"\(subscriptionID)\"," + eventJSON + "]"
    }
}

/// The fake wallet throws this error after the connection fails.
private struct FakeWalletConnectionError: Error {}
