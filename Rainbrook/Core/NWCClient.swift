import Foundation
import MusicIndexFFI

/// The wallet facts that a NIP-47 `get_info` request returns.
public struct WalletInfo: Equatable, Sendable {
    public let alias: String?
    public let methods: [String]
    public let encryption: String
    public var supportsKeysend: Bool { methods.contains("pay_keysend") }
}

/// The NWC message functions of musicindex-lib (musicindex ADR 0123 R-NWC-2).
///
/// The app uses `BindingNWCMessages`. A test can give a request event with a known id,
/// so that a signed response event of a case file refers to it.
public protocol NWCMessages: Sendable {
    func walletInfo(uri: String, eventJSON: String) throws -> NwcWalletInfo
    func requestEvent(uri: String, info: NwcWalletInfo, request: NwcRequest, createdAt: UInt64) throws -> NwcRequestEvent
    func response(uri: String, info: NwcWalletInfo, requestEventID: String, eventJSON: String) throws -> NwcResponse
}

/// The functions of the musicindex-lib binding.
public struct BindingNWCMessages: NWCMessages {
    public init() {}

    public func walletInfo(uri: String, eventJSON: String) throws -> NwcWalletInfo {
        try nwcWalletInfo(uri: uri, eventJson: eventJSON)
    }

    public func requestEvent(
        uri: String, info: NwcWalletInfo, request: NwcRequest, createdAt: UInt64
    ) throws -> NwcRequestEvent {
        try nwcRequestEvent(uri: uri, info: info, request: request, createdAt: createdAt)
    }

    public func response(uri: String, info: NwcWalletInfo, requestEventID: String, eventJSON: String) throws -> NwcResponse {
        try nwcResponse(uri: uri, info: info, requestEventId: requestEventID, eventJson: eventJSON)
    }
}

/// A Nostr Wallet Connect (NIP-47) client over a relay.
///
/// `NWCClient` keeps the relay connection and the time limits. musicindex-lib makes and reads
/// each event. ADR 0007 §Module boundaries names this rule.
public actor NWCClient {
    public enum Error: Swift.Error, Equatable {
        case noInfoEvent
        case unsupportedEncryption
        case relayRejected(String)
        case walletError(code: String, message: String)
        case invalidResponse
        case timeout
    }

    private let connection: NWCConnection
    private let connector: any RelayConnecting
    private let timeout: Duration
    private let messages: any NWCMessages

    public init(
        connection: NWCConnection, connector: any RelayConnecting, timeout: Duration = .seconds(10),
        messages: any NWCMessages = BindingNWCMessages()
    ) {
        self.connection = connection
        self.connector = connector
        self.timeout = timeout
        self.messages = messages
    }

    /// Asks the wallet for its alias, its methods and its preferred encryption.
    ///
    /// This method follows the NIP-47 `get_info` sequence. ADR 0007 §Connection
    /// test names this sequence. The complete sequence has the time limit
    /// `timeout`. After that limit, this method throws `Error.timeout`.
    public func getInfo() async throws -> WalletInfo {
        try await Self.withTimeLimit(timeout) { try await self.runGetInfo() }
    }

    /// Runs `operation` with the time limit `limit`.
    ///
    /// After that limit, this method cancels `operation` and throws `Error.timeout`.
    private static func withTimeLimit<Result: Sendable>(
        _ limit: Duration, _ operation: @escaping @Sendable () async throws -> Result
    ) async throws -> Result {
        try await withThrowingTaskGroup(of: Result.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: limit)
                throw Error.timeout
            }
            guard let result = try await group.next() else {
                throw Error.timeout
            }
            group.cancelAll()
            return result
        }
    }

    /// Runs the complete `get_info` sequence over one relay connection.
    ///
    /// This method closes the connection on every path, also after an error.
    private func runGetInfo() async throws -> WalletInfo {
        let relayConnection = try await connector.connect(to: connection.relays[0])
        do {
            let result = try await exchangeWithWallet(over: relayConnection)
            await relayConnection.close()
            return result
        } catch {
            await relayConnection.close()
            throw error
        }
    }

    /// Reads the info event, then sends and reads the signed request.
    private func exchangeWithWallet(over relayConnection: any RelayConnection) async throws -> WalletInfo {
        let info = try await readWalletInfo(over: relayConnection)
        return try await requestGetInfo(over: relayConnection, info: info)
    }

    // MARK: - Steps 1 and 2: the info event

    /// Reads the wallet methods and the cipher from the kind 13194 info event.
    ///
    /// A relay can send a forged event. musicindex-lib refuses it, and the client reads the next event.
    /// The first event from the wallet key applies.
    private func readWalletInfo(over relayConnection: any RelayConnection) async throws -> NwcWalletInfo {
        let subscriptionID = Self.randomSubscriptionID()
        let filter = NostrFilter(kinds: [13194], authors: [connection.walletPublicKey], limit: 1)
        try await relayConnection.send(ClientMessage.request(subscriptionID: subscriptionID, filter: filter))

        var info: Result<NwcWalletInfo, Error>?
        readLoop: while true {
            let text = try await relayConnection.receive()
            guard let message = try? RelayMessage(text: text) else { continue }
            switch message {
            case .event(let sid, let eventJSON):
                guard sid == subscriptionID, info == nil else { continue }
                do {
                    info = .success(try messages.walletInfo(uri: connection.uri, eventJSON: eventJSON))
                } catch NwcError.UnsupportedEncryption {
                    info = .failure(.unsupportedEncryption)
                } catch {
                    continue
                }
            case .endOfStoredEvents(let sid):
                if sid == subscriptionID { break readLoop }
            default:
                continue
            }
        }
        try await relayConnection.send(ClientMessage.close(subscriptionID: subscriptionID))

        guard let info else { throw Error.noInfoEvent }
        return try info.get()
    }

    // MARK: - Steps 3, 4 and 5: the signed request

    /// Sends the signed `get_info` request event and reads the wallet's response.
    private func requestGetInfo(over relayConnection: any RelayConnection, info: NwcWalletInfo) async throws -> WalletInfo {
        let request = try await sendRequest(.getInfo, over: relayConnection, info: info)

        while true {
            let text = try await relayConnection.receive()
            guard let message = try? RelayMessage(text: text) else { continue }
            switch message {
            case .ok(let eventID, let accepted, let okMessage):
                guard eventID == request.eventID, !accepted else { continue }
                throw Error.relayRejected(okMessage)
            case .event(let sid, let eventJSON):
                guard sid == request.subscriptionID else { continue }
                switch try response(to: request, eventJSON: eventJSON, info: info) {
                case .notForRequest:
                    continue
                case .success(let alias, let methods):
                    return WalletInfo(alias: alias, methods: methods, encryption: Self.cipherName(info.cipher))
                case .walletError(let code, let message):
                    throw Error.walletError(code: code, message: message)
                case .invalidResponse:
                    throw Error.invalidResponse
                }
            default:
                continue
            }
        }
    }

    /// A signed request event that the client sent, with the subscription for its response.
    private struct SentRequest {
        let eventID: String
        let subscriptionID: String
    }

    /// Makes the signed request event, then subscribes to its response and sends it.
    ///
    /// The subscription starts before the request, so the client cannot miss a fast response.
    private func sendRequest(
        _ request: NwcRequest, over relayConnection: any RelayConnection, info: NwcWalletInfo
    ) async throws -> SentRequest {
        let event = try messages.requestEvent(
            uri: connection.uri, info: info, request: request, createdAt: UInt64(Date().timeIntervalSince1970)
        )
        let subscriptionID = Self.randomSubscriptionID()
        let filter = NostrFilter(
            kinds: [23195], authors: [connection.walletPublicKey], eventReferences: [event.eventId]
        )
        try await relayConnection.send(ClientMessage.request(subscriptionID: subscriptionID, filter: filter))
        try await relayConnection.send(ClientMessage.event(json: event.eventJson))
        return SentRequest(eventID: event.eventId, subscriptionID: subscriptionID)
    }

    /// Reads one relay event for the request. A forged event or a response to a different request
    /// gives `notForRequest`.
    private func response(to request: SentRequest, eventJSON: String, info: NwcWalletInfo) throws -> NwcResponse {
        try messages.response(uri: connection.uri, info: info, requestEventID: request.eventID, eventJSON: eventJSON)
    }

    /// The NIP-47 name of the cipher.
    private static func cipherName(_ cipher: NwcCipher) -> String {
        switch cipher {
        case .nip44V2: "nip44_v2"
        case .nip04: "nip04"
        }
    }

    // MARK: - Subscription IDs

    /// A random subscription ID: 16 lowercase hexadecimal characters.
    private static func randomSubscriptionID() -> String {
        let digits = Array("0123456789abcdef")
        var generator = SystemRandomNumberGenerator()
        return String((0..<16).map { _ in digits[Int.random(in: 0..<16, using: &generator)] })
    }
}

// MARK: - Payments

extension NWCClient {
    /// One item for the payment read loop.
    private enum PaymentInput: Sendable {
        /// A text message from the relay.
        case message(String)
        /// The connection failed while the client waited for a message.
        case failed(any Swift.Error)
        /// The time limit for the request with this number is at its end.
        case deadline(Int)
    }

    /// Sends the payments in order over one relay connection. Throws only when the connection
    /// or the info event fails before the first payment. Each payment gets one outcome, in order.
    ///
    /// ADR 0012 §The payment names this sequence. The read of the info event has the
    /// time limit `timeout`. Each payment request has the time limit `requestTimeout`.
    /// A timeout of one request does not stop the next payment.
    public func pay(_ payments: [NWCPayment], requestTimeout: Duration = .seconds(30)) async throws -> [NWCPaymentOutcome] {
        guard !payments.isEmpty else { return [] }
        let relayConnection = try await connector.connect(to: connection.relays[0])
        do {
            let info = try await Self.withTimeLimit(timeout) { try await self.readWalletInfo(over: relayConnection) }
            let outcomes = try await sendPayments(payments, over: relayConnection, info: info, requestTimeout: requestTimeout)
            await relayConnection.close()
            return outcomes
        } catch {
            await relayConnection.close()
            throw error
        }
    }

    /// Sends each payment request in sequence, and reads one outcome for each request.
    ///
    /// One read task reads all relay messages. A request timeout does not cancel that task,
    /// because a canceled read can close the connection.
    ///
    /// This method is `nonisolated`, so the stream iterator stays in one isolation domain.
    /// On iOS 17, an actor method cannot call `next()` on an iterator without a data race error.
    private nonisolated func sendPayments(
        _ payments: [NWCPayment], over relayConnection: any RelayConnection, info: NwcWalletInfo,
        requestTimeout: Duration
    ) async throws -> [NWCPaymentOutcome] {
        let (inputs, continuation) = AsyncStream.makeStream(of: PaymentInput.self)
        let reader = Task {
            do {
                while true {
                    continuation.yield(.message(try await relayConnection.receive()))
                }
            } catch {
                continuation.yield(.failed(error))
                continuation.finish()
            }
        }
        defer { reader.cancel() }

        var iterator = inputs.makeAsyncIterator()
        var outcomes: [NWCPaymentOutcome] = []
        for (number, payment) in payments.enumerated() {
            do {
                let request: SentRequest
                do {
                    request = try await sendRequest(payment.request, over: relayConnection, info: info)
                } catch NwcError.Unsupported {
                    // The wallet does not list the method. The client sent no request.
                    outcomes.append(.unsupported)
                    continue
                }
                let deadline = Task {
                    guard (try? await Task.sleep(for: requestTimeout)) != nil else { return }
                    continuation.yield(.deadline(number))
                }
                defer { deadline.cancel() }
                let outcome = try await readPaymentOutcome(for: request, number: number, info: info, from: &iterator)
                outcomes.append(outcome)
                try await relayConnection.send(ClientMessage.close(subscriptionID: request.subscriptionID))
            } catch {
                // ADR 0012 §The limits: after a connection error, the result of the request in flight is
                // not known. It counts as a timeout, so the caller counts it against the daily limit.
                // The payments after it are not sent.
                if outcomes.count == number {
                    outcomes.append(.timeout)
                }
                outcomes.append(contentsOf: Array(repeating: .notSent, count: payments.count - outcomes.count))
                return outcomes
            }
        }
        return outcomes
    }

    /// Reads the relay messages until the response to `request`, or until its time limit.
    private nonisolated func readPaymentOutcome(
        for request: SentRequest, number: Int, info: NwcWalletInfo,
        from iterator: inout AsyncStream<PaymentInput>.Iterator
    ) async throws -> NWCPaymentOutcome {
        while let input = await iterator.next() {
            switch input {
            case .failed(let error):
                throw error
            case .deadline(let deadlineNumber):
                // A deadline from an earlier request has no effect.
                if deadlineNumber == number { return .timeout }
            case .message(let text):
                guard let message = try? RelayMessage(text: text) else { continue }
                switch message {
                case .ok(let eventID, let accepted, let okMessage):
                    guard eventID == request.eventID, !accepted else { continue }
                    return .walletError(code: "RELAY_REJECTED", message: okMessage)
                case .event(let sid, let eventJSON):
                    guard sid == request.subscriptionID else { continue }
                    switch try await response(to: request, eventJSON: eventJSON, info: info) {
                    case .notForRequest: continue
                    case .success: return .paid
                    case .walletError(let code, let message): return .walletError(code: code, message: message)
                    case .invalidResponse: return .invalidResponse
                    }
                default:
                    continue
                }
            }
        }
        // The stream ends only when the caller cancels the task.
        throw CancellationError()
    }
}
