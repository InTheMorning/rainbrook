import Foundation
import MusicIndexFFI

/// A wallet that sends payments. `NWCClient` conforms.
public protocol WalletPaying: Sendable {
    /// Sends the payments and gives one outcome for each payment, in the payment sequence.
    /// A throw means that the wallet sent no payment.
    func pay(_ payments: [NWCPayment]) async throws -> [NWCPaymentOutcome]
}

extension NWCClient: WalletPaying {
    /// Sends the payments with the time limit of ADR 0047 §The payment for each request.
    public func pay(_ payments: [NWCPayment]) async throws -> [NWCPaymentOutcome] {
        try await pay(payments, requestTimeout: .seconds(30))
    }
}

/// The result of one boost.
public struct BoostPaymentResultSummary: Equatable, Sendable {
    public let counts: MusicIndexFFI.BoostResult
    public var paidMsat: Int64 { counts.paidMsat }
    /// The full sats of `paidMsat`, rounded down.
    public var paidSats: Int { Int(wholeSats(msat: UInt64(max(0, paidMsat)))) }
    /// The millisats of the parts with the outcome `.timeout`. The wallet can have paid them.
    public var unknownMsat: Int64 { counts.unknownMsat }
    /// The full sats of `unknownMsat`, rounded down.
    public var unknownSats: Int { Int(wholeSats(msat: UInt64(max(0, unknownMsat)))) }
    public var paidParts: Int64 { counts.paidParts }
    public var unknownParts: Int64 { counts.unknownParts }
    public var totalParts: Int64 { counts.totalParts }
    /// One result for each part, in the part sequence. ADR 0047 §The history names the results.
    public let parts: [BoostPartResult]

    /// A result with the part results. The counts come from the part results:
    /// a confirmed part is paid, and an unknown part has an unknown result.
    public init(parts: [BoostPartResult]) {
        counts = boostResultSummary(parts: parts.map(\.libPart))
        self.parts = parts
    }
}

/// Runs the HTTPS and wallet effects of the lib payer (ADR 0047).
public actor BoostPayerRunner {
    private let wallet: any WalletPaying
    private let fetcher: any SnapshotFetching

    public init(wallet: any WalletPaying, fetcher: any SnapshotFetching) {
        self.wallet = wallet
        self.fetcher = fetcher
    }

    public func pay(
        parts: [BoostPart], payload: RelayValuePayload, amountSats: Int, sender: BoostSender, context: BoostContext
    ) async -> BoostPaymentResultSummary {
        let payer = MusicIndexFFI.BoostPayer.pay(
            parts: parts, payload: payload, totalSats: Int64(amountSats), sender: sender, context: context
        )
        return BoostPaymentResultSummary(parts: await run(payer))
    }

    public func retry(parts: [BoostPartResult]) async -> [BoostPartResult] {
        await run(MusicIndexFFI.BoostPayer.retry(parts: parts.map(\.libPart)))
    }

    private func run(_ payer: MusicIndexFFI.BoostPayer) async -> [BoostPartResult] {
        var effect = payer.start()
        while true {
            let input: BoostPayerInput
            switch effect {
            case .fetch(let address):
                do {
                    guard let url = URL(string: address) else {
                        effect = payer.step(input: .fetchFailed)
                        continue
                    }
                    let response = try await fetcher.fetch(url)
                    guard let status = UInt16(exactly: response.status) else {
                        effect = payer.step(input: .fetchFailed)
                        continue
                    }
                    input = .fetched(status: status, body: response.body)
                } catch {
                    input = .fetchFailed
                }
            case .pay(let requests):
                do {
                    // The lib payer asks only for payments. Another request sends nothing, and the step gets a
                    // wallet failure.
                    let payments = try requests.map { request -> NWCPayment in
                        switch request {
                        case .payKeysend(let amount, let pubkey, let records):
                            return .keysend(KeysendPayment(
                                amountMsat: Int64(amount), pubkey: pubkey,
                                tlvRecords: records.map { TLVRecord(type: $0.tlvType, value: $0.value) }
                            ))
                        case .payInvoice(let invoice):
                            return .invoice(invoice)
                        case .getInfo:
                            throw CancellationError()
                        }
                    }
                    let outcomes = try await wallet.pay(payments)
                    input = .walletAnswered(outcomes: outcomes.map(\.libOutcome))
                } catch {
                    input = .walletFailed
                }
            case .finished(let parts):
                return parts.map(BoostPartResult.init(libPart:))
            }
            effect = payer.step(input: input)
        }
    }
}

private extension NWCPaymentOutcome {
    var libOutcome: NwcPaymentOutcome {
        switch self {
        case .paid: .paid
        case .unsupported: .unsupported
        case .walletError(let code, let message): .walletError(code: code, message: message)
        case .timeout: .timeout
        case .invalidResponse: .invalidResponse
        case .notSent: .notSent
        }
    }
}
