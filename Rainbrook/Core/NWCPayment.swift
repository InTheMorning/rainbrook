import Foundation
import MusicIndexFFI

/// One TLV record of a keysend payment.
public struct TLVRecord: Codable, Equatable, Sendable {
    public let type: UInt64
    /// The value as lowercase hexadecimal text.
    public let value: String

    public init(type: UInt64, value: String) {
        self.type = type
        self.value = value
    }
}

/// The data for one NIP-47 `pay_keysend` request.
public struct KeysendPayment: Equatable, Sendable {
    public let amountMsat: Int64
    public let pubkey: String
    public let tlvRecords: [TLVRecord]

    public init(amountMsat: Int64, pubkey: String, tlvRecords: [TLVRecord]) {
        self.amountMsat = amountMsat
        self.pubkey = pubkey
        self.tlvRecords = tlvRecords
    }
}

/// One payment that `NWCClient.pay(_:requestTimeout:)` sends to the wallet.
///
/// ADR 0012 §The payment names the two kinds of payment.
public enum NWCPayment: Equatable, Sendable {
    case keysend(KeysendPayment)
    case invoice(String)

    /// The request for `nwcRequestEvent` of musicindex-lib (musicindex ADR 0123 R-NWC-2 item 3).
    var request: NwcRequest {
        switch self {
        case .keysend(let payment):
            .payKeysend(
                amountMsat: UInt64(max(0, payment.amountMsat)), pubkey: payment.pubkey,
                tlvRecords: payment.tlvRecords.map { NwcTlvRecord(tlvType: $0.type, value: $0.value) }
            )
        case .invoice(let invoice):
            .payInvoice(invoice: invoice)
        }
    }
}

/// The result of one payment request.
public enum NWCPaymentOutcome: Equatable, Sendable {
    /// The wallet sent a `result` object.
    case paid
    /// The wallet does not list the method. The client sent no request.
    case unsupported
    /// The wallet sent an `error` object, or the relay did not accept the request.
    case walletError(code: String, message: String)
    /// The wallet sent no response in the time limit, or the connection failed after the request.
    /// The wallet can have paid it.
    case timeout
    /// The response content was not a valid NIP-47 response.
    case invalidResponse
    /// The connection failed before this payment, so the client did not send it.
    case notSent
}
