import Foundation
import XCTest
@testable import RainbrookCore

/// Records each question, and gives the answers in sequence. After the last answer, it gives no.
private actor Listener {
    private var answers: [Bool]
    private(set) var questions: [WalletLinkQuestion] = []

    init(_ answers: [Bool]) {
        self.answers = answers
    }

    func answer(_ question: WalletLinkQuestion) -> Bool {
        questions.append(question)
        return answers.isEmpty ? false : answers.removeFirst()
    }
}

/// ADR 0007 §Connection link.
final class WalletLinkTests: XCTestCase {
    private let secret = String(repeating: "b", count: 64)

    private func uri(key: String, scheme: String = "nostr+walletconnect") -> String {
        "\(scheme)://\(String(repeating: key, count: 64))?relay=wss://relay.example.com&secret=\(secret)"
    }

    private func open(
        _ text: String, stored: String? = nil, answers: [Bool]
    ) async throws -> (result: WalletLinkResult, questions: [WalletLinkQuestion], stored: String?) {
        let store = WalletStore(secrets: FakeSecretStore())
        if let stored { try await store.save(try NWCConnection(uri: stored)) }
        let listener = Listener(answers)
        let result = await WalletLink(store: store).open(try XCTUnwrap(URL(string: text))) { await listener.answer($0) }
        return (result, await listener.questions, try await store.connection()?.uri)
    }

    func testOnlyTheWalletSchemeIsAccepted() throws {
        XCTAssertTrue(WalletLink.accepts(try XCTUnwrap(URL(string: uri(key: "a")))))
        XCTAssertTrue(WalletLink.accepts(try XCTUnwrap(URL(string: uri(key: "a", scheme: "NOSTR+WalletConnect")))))
        XCTAssertFalse(WalletLink.accepts(try XCTUnwrap(URL(string: "rainbrook://play"))))
    }

    func testWithNoWalletOneAnswerConnects() async throws {
        let new = uri(key: "a")
        let opened = try await open(new, answers: [true])
        XCTAssertEqual(opened.result, .connected)
        XCTAssertEqual(opened.questions.map(\.title), ["Connect this wallet?"])
        XCTAssertEqual(opened.stored, try NWCConnection(uri: new).uri)
    }

    func testCancelStoresNothing() async throws {
        let opened = try await open(uri(key: "a"), answers: [false])
        XCTAssertEqual(opened.result, .cancelled)
        XCTAssertNil(opened.stored)
    }

    func testAConnectedWalletIsReplacedOnlyAfterTheSecondAnswer() async throws {
        let old = try NWCConnection(uri: uri(key: "c")).uri
        let new = try NWCConnection(uri: uri(key: "a")).uri

        let refused = try await open(new, stored: old, answers: [true, false])
        XCTAssertEqual(refused.result, .cancelled)
        XCTAssertEqual(refused.questions.map(\.replacesWallet), [false, true])
        XCTAssertEqual(refused.stored, old)

        let accepted = try await open(new, stored: old, answers: [true, true])
        XCTAssertEqual(accepted.result, .connected)
        XCTAssertEqual(accepted.stored, new)
    }

    func testTheStoredConnectionGetsNoReplaceQuestion() async throws {
        let opened = try await open(uri(key: "a"), stored: uri(key: "a"), answers: [true])
        XCTAssertEqual(opened.result, .connected)
        XCTAssertEqual(opened.questions.count, 1)
    }

    func testAnIncorrectLinkAsksNothingAndKeepsTheWallet() async throws {
        let old = try NWCConnection(uri: uri(key: "c")).uri
        let opened = try await open("nostr+walletconnect://abc?relay=wss://relay.example.com&secret=\(secret)",
                                    stored: old, answers: [true, true])
        XCTAssertEqual(opened.result, .incorrectLink("The wallet key in the link is not correct."))
        XCTAssertTrue(opened.questions.isEmpty)
        XCTAssertEqual(opened.stored, old)
    }

    func testAKeychainErrorStoresNothing() async throws {
        let store = WalletStore(secrets: FakeSecretStore(fails: true))
        let result = await WalletLink(store: store).open(try XCTUnwrap(URL(string: uri(key: "a")))) { _ in true }
        XCTAssertEqual(result, .failed(WalletStatusText.storageFailure))
    }

    func testNoQuestionContainsTheSecret() async throws {
        let opened = try await open(uri(key: "a"), stored: uri(key: "c"), answers: [true, true])
        XCTAssertEqual(opened.questions.count, 2)
        for question in opened.questions {
            XCTAssertFalse("\(question)".contains(secret))
            XCTAssertTrue(question.message.contains("relay.example.com"))
        }
    }
}
