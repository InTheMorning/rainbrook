import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

private struct FakeError: Error {}

/// A wallet that gives fixed outcomes and records each call.
private actor FakeWallet: WalletPaying {
    private let outcomes: [NWCPaymentOutcome]
    private let fails: Bool
    private(set) var calls: [[NWCPayment]] = []

    init(outcomes: [NWCPaymentOutcome] = [], fails: Bool = false) {
        self.outcomes = outcomes
        self.fails = fails
    }

    func pay(_ payments: [NWCPayment]) async throws -> [NWCPaymentOutcome] {
        calls.append(payments)
        if fails { throw FakeError() }
        return outcomes
    }
}

/// A fetcher that gives a fixed response for each URL and records each request.
/// A URL with no response throws.
actor FakeLNURLFetcher: SnapshotFetching {
    private let responses: [String: (status: Int, body: String)]
    private(set) var requests: [String] = []

    init(_ responses: [String: (status: Int, body: String)]) {
        self.responses = responses
    }

    func fetch(_ url: URL) async throws -> (status: Int, body: Data) {
        requests.append(url.absoluteString)
        guard let response = responses[url.absoluteString] else { throw FakeError() }
        return (response.status, Data(response.body.utf8))
    }
}

final class BoostPayerTests: XCTestCase {
    private let pubkeyA = "02" + String(repeating: "a", count: 64)

    // The data part after the last "1" is a bech32 text. It does not contain "1".
    private let bolt11Body = "pvjluezpp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdq5xysxxatsyp3k7enxv4js"
    /// 1u is 100 sats.
    private var invoice100: String { "lnbc1u1" + bolt11Body }

    private let wellKnown = "https://pay.io/.well-known/lnurlp/alice"
    private let payRequest = """
    {"tag":"payRequest","callback":"https://pay.io/cb","minSendable":1000,"maxSendable":1000000000}
    """
    private let callback100 = "https://pay.io/cb?amount=100000"

    private let payload = try! decodeLiveValue(body: Data("""
    { "title": "T", "eventGuid": "e", "blockGuid": "b", "value": { "destinations": [] } }
    """.utf8))!

    private func node(
        _ pubkey: String, sats: Int, name: String?, customKey: String? = nil, customValue: String? = nil
    ) -> BoostPart {
        BoostPart(
            destination: RelayValueDestination(
                kind: .node(pubkey: pubkey), name: name, split: 50, fee: false,
                customKey: customKey, customValue: customValue
            ),
            msat: Int64(sats) * 1000
        )
    }

    /// A sender with no message and no sender name.
    private let plainSender = BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: nil)

    /// A manual boost with a fixed UUID and no station name.
    private let context = BoostContext(
        action: .boost, uuid: "6f1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d", show: nil, songFeedTitle: nil,
        feed: nil, positionSeconds: nil
    )

    /// The keysend address of alice. The fake fetcher throws for it unless a test gives an answer.
    private let keysendAlice = "https://pay.io/.well-known/keysend/alice"

    func testRunnerPaysANewBoostThroughHTTPSAndWallet() async throws {
        let fetcher = FakeLNURLFetcher([
            wellKnown: (200, payRequest),
            callback100: (200, "{\"pr\":\"\(invoice100)\"}")
        ])
        let wallet = FakeWallet(outcomes: [.paid, .paid])
        let runner = BoostPayerRunner(wallet: wallet, fetcher: fetcher)
        let address = BoostPart(destination: RelayValueDestination(
            kind: .lightningAddress(name: "alice", host: "pay.io"), name: "Alice", split: 50,
            fee: false, customKey: nil, customValue: nil
        ), msat: 100_000)
        let result = await runner.pay(
            parts: [node(pubkeyA, sats: 100, name: "Node"), address], payload: payload,
            amountSats: 200, sender: plainSender, context: context
        )
        XCTAssertEqual(result.paidMsat, 200_000)
        XCTAssertEqual(result.parts.map(\.result), [.confirmed, .confirmed])
        let requests = await fetcher.requests
        XCTAssertEqual(requests, [keysendAlice, wellKnown, callback100])
        let calls = await wallet.calls
        XCTAssertEqual(calls.count, 1)
        XCTAssertEqual(calls[0].count, 2)
        XCTAssertEqual(calls[0][1], .invoice(invoice100))
        guard case .keysend(let payment) = calls[0][0] else { return XCTFail("Expected keysend.") }
        XCTAssertEqual(payment.pubkey, pubkeyA)
        XCTAssertEqual(payment.amountMsat, 100_000)
        XCTAssertEqual(payment.tlvRecords.first?.type, 7_629_169)
        let record = try XCTUnwrap(payment.tlvRecords.first)
        XCTAssertFalse(record.value.isEmpty)
    }

    func testRunnerRetriesHistoryThroughWallet() async {
        let wallet = FakeWallet(outcomes: [.paid])
        let fetcher = FakeLNURLFetcher([:])
        let runner = BoostPayerRunner(wallet: wallet, fetcher: fetcher)
        let records = [TLVRecord(type: 7_629_169, value: "6162")]
        let failed = BoostPartResult(
            name: "Node", kind: .keysend, msat: 42_750, result: .failed, failure: .notSent,
            retry: .keysend(pubkey: pubkeyA, amountMsat: 42_750, tlvRecords: records.map { NwcTlvRecord(tlvType: $0.type, value: $0.value) }),
            attempts: 1, path: .keysend
        )
        let confirmed = BoostPartResult(name: "Paid", kind: .keysend, msat: 1000, result: .confirmed, failure: nil, retry: nil, attempts: 1, path: .keysend)
        let parts = await runner.retry(parts: [confirmed, failed])
        XCTAssertEqual(parts[0], confirmed)
        XCTAssertEqual(parts[1].result, .confirmed)
        XCTAssertEqual(parts[1].attempts, 2)
        let calls = await wallet.calls
        XCTAssertEqual(calls, [[.keysend(KeysendPayment(amountMsat: 42_750, pubkey: pubkeyA, tlvRecords: records))]])
        let requests = await fetcher.requests
        XCTAssertTrue(requests.isEmpty)
    }

    func testRunnerReportsFetchFailureWithoutWalletCall() async {
        let wallet = FakeWallet()
        let fetcher = FakeLNURLFetcher([:])
        let runner = BoostPayerRunner(wallet: wallet, fetcher: fetcher)
        let failed = BoostPartResult(
            name: nil, kind: .lightningAddress, msat: 100_000, result: .failed, failure: .lightningAddress,
            retry: .lightningAddress(name: "alice", host: "pay.io", amountMsat: 100_000, comment: "", tlvRecords: nil, payerName: nil),
            attempts: 1, path: nil
        )
        let parts = await runner.retry(parts: [failed])
        XCTAssertEqual(parts[0].failure, .lightningAddress)
        XCTAssertEqual(parts[0].attempts, 2)
        XCTAssertEqual(parts[0].retry, failed.retry)
        let requests = await fetcher.requests
        XCTAssertEqual(requests, [wellKnown])
        let calls = await wallet.calls
        XCTAssertTrue(calls.isEmpty)
    }

    func testRunnerReportsWalletFailure() async {
        let wallet = FakeWallet(fails: true)
        let fetcher = FakeLNURLFetcher([:])
        let runner = BoostPayerRunner(wallet: wallet, fetcher: fetcher)
        let result = await runner.pay(
            parts: [node(pubkeyA, sats: 100, name: nil)], payload: payload,
            amountSats: 100, sender: plainSender, context: context
        )
        XCTAssertEqual(result.paidMsat, 0)
        XCTAssertEqual(result.parts[0].failure, .notSent)
        XCTAssertNotNil(result.parts[0].retry)
        let calls = await wallet.calls
        XCTAssertEqual(calls.count, 1)
        let requests = await fetcher.requests
        XCTAssertTrue(requests.isEmpty)
    }
}
