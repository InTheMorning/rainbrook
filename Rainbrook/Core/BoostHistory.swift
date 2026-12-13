import Foundation
import MusicIndexFFI

/// The result of one payment of a boost part.
///
/// ADR 0047 §The history names the three results.
public enum BoostPaymentResult: String, Codable, Equatable, Sendable {
    case confirmed, failed, unknown

    /// Maps one wallet outcome to its result.
    /// A `.paid` outcome gives confirmed. A `.timeout` outcome gives unknown.
    /// Each other outcome gives failed.
    public init(_ outcome: NWCPaymentOutcome) {
        switch outcome {
        case .paid:
            self = .confirmed
        case .timeout:
            self = .unknown
        case .unsupported, .walletError, .invalidResponse, .notSent:
            self = .failed
        }
    }
}

/// The reason of one failed part. ADR 0047 §The failure reason.
public enum BoostFailure: Codable, Equatable, Sendable {
    /// The wallet sent an error. The message has a maximum of 200 characters.
    case walletError(code: String, message: String)
    /// The wallet does not list the method.
    case unsupported
    /// The wallet answer was not valid.
    case invalidResponse
    /// The app sent no request for the part.
    case notSent
    /// An LNURL request or check failed.
    case lightningAddress

    /// The maximum number of characters of a wallet error message that the app keeps.
    public static let maximumMessageLength = 200

    /// True for walletError, notSent and lightningAddress.
    /// ADR 0047 §The retry names the retryable reasons.
    public var isRetryable: Bool {
        switch self {
        case .walletError, .notSent, .lightningAddress:
            return true
        case .unsupported, .invalidResponse:
            return false
        }
    }

    /// Maps one wallet outcome to its reason. Nil for .paid and .timeout.
    /// A wallet error keeps the first 200 characters of its message.
    public init?(_ outcome: NWCPaymentOutcome) {
        switch outcome {
        case .paid, .timeout:
            return nil
        case .unsupported:
            self = .unsupported
        case .walletError(let code, let message):
            self = .walletError(code: code, message: String(message.prefix(Self.maximumMessageLength)))
        case .invalidResponse:
            self = .invalidResponse
        case .notSent:
            self = .notSent
        }
    }
}

/// The data to send one part again. ADR 0047 §The retry.
public enum BoostRetryPayment: Codable, Equatable, Sendable {
    /// A keysend part. A retry sends the same TLV records.
    case keysend(pubkey: String, amountMsat: Int64, tlvRecords: [TLVRecord])
    /// A lightning address part. A retry does the keysend-first steps of ADR 0023 §A lightning address part again.
    ///
    /// `tlvRecords` holds the boost record. A keysend sends it again. `payerName` is the LUD-18 name of the invoice.
    /// The two keys are optional, because an older history file does not have them.
    /// With no `tlvRecords`, the retry gets only a new invoice.
    case lightningAddress(
        name: String, host: String, amountMsat: Int64, comment: String,
        tlvRecords: [TLVRecord]? = nil, payerName: String? = nil
    )
}

/// The path that paid a lightning address part, or that failed last. ADR 0023 §A lightning address part.
public enum BoostPaymentPath: String, Codable, Sendable {
    case keysend, invoice
}

/// The result of one part of a boost.
public struct BoostPartResult: Codable, Equatable, Sendable {
    /// A part pays a keysend destination or a lightning address.
    public enum Kind: String, Codable, Sendable { case keysend, lightningAddress }

    /// The recipient name. Nil when the part has no name.
    public let name: String?
    public let kind: Kind
    /// The millisats of the part (ADR 0047 §The history). A history file with no `msat` key gives `sats` × 1000.
    public let msat: Int64
    /// The full sats of the part, rounded down.
    public var sats: Int { Int(wholeSats(msat: UInt64(max(0, msat)))) }
    public let result: BoostPaymentResult
    /// The reason of the failure. Nil unless the result is failed.
    public let failure: BoostFailure?
    /// The data to send the part again.
    /// Not nil only when the result is failed and the failure is retryable.
    public let retry: BoostRetryPayment?
    /// The number of payments of this part. It is 1 after the first payment.
    public let attempts: Int
    /// The path that paid the part, or that failed last (ADR 0023). It is keysend for a keysend part.
    /// Nil for a lightning address part of a history file that has no path.
    public let path: BoostPaymentPath?

    private enum CodingKeys: String, CodingKey { case name, kind, msat, sats, result, failure, retry, attempts, path }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encode(kind, forKey: .kind)
        try container.encode(msat, forKey: .msat)
        try container.encode(result, forKey: .result)
        try container.encodeIfPresent(failure, forKey: .failure)
        try container.encodeIfPresent(retry, forKey: .retry)
        try container.encode(attempts, forKey: .attempts)
        try container.encodeIfPresent(path, forKey: .path)
    }

    /// True when the result is failed and the part has retry data.
    public var isRetryable: Bool { result == .failed && retry != nil }

    /// Removes a failure from a part that did not fail.
    /// Removes the retry data from a part that is not retryable (ADR 0047 §The retry).
    /// A keysend part always gets the path keysend (ADR 0023).
    public init(
        name: String?, kind: Kind, msat: Int64, result: BoostPaymentResult,
        failure: BoostFailure? = nil, retry: BoostRetryPayment? = nil, attempts: Int = 1,
        path: BoostPaymentPath? = nil
    ) {
        let keptFailure = result == .failed ? failure : nil
        self.name = name
        self.kind = kind
        self.msat = msat
        self.result = result
        self.failure = keptFailure
        self.retry = keptFailure?.isRetryable == true ? retry : nil
        self.attempts = attempts
        self.path = kind == .keysend ? .keysend : path
    }

    /// A part result with an amount in full sats.
    public init(
        name: String?, kind: Kind, sats: Int, result: BoostPaymentResult,
        failure: BoostFailure? = nil, retry: BoostRetryPayment? = nil, attempts: Int = 1,
        path: BoostPaymentPath? = nil
    ) {
        self.init(
            name: name, kind: kind, msat: Int64(sats) * 1000, result: result,
            failure: failure, retry: retry, attempts: attempts, path: path
        )
    }

    /// Decodes a part result. The keys `failure`, `retry` and `attempts` are optional,
    /// because an older history file does not have them. A missing `attempts` gives 1.
    /// The key `path` is optional, because an older history file does not have it (ADR 0023).
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try container.decodeIfPresent(String.self, forKey: .name),
            kind: try container.decode(Kind.self, forKey: .kind),
            msat: try container.decodeIfPresent(Int64.self, forKey: .msat)
                ?? Int64(try container.decode(Int.self, forKey: .sats)) * 1000,
            result: try container.decode(BoostPaymentResult.self, forKey: .result),
            failure: try container.decodeIfPresent(BoostFailure.self, forKey: .failure),
            retry: try container.decodeIfPresent(BoostRetryPayment.self, forKey: .retry),
            attempts: try container.decodeIfPresent(Int.self, forKey: .attempts) ?? 1,
            path: try container.decodeIfPresent(BoostPaymentPath.self, forKey: .path)
        )
    }
}

/// The result of one boost history entry. ADR 0048 item 57 gives the four results and their marks.
public enum BoostEntryResult: Equatable, Sendable {
    case confirmed, partlyFailed, failed, notKnownYet
}

/// One entry of the boost history.
///
/// ADR 0047 §The history names the stored fields.
public struct BoostHistoryEntry: Codable, Equatable, Sendable, Identifiable {
    /// Auto marks a boost that the trigger sent. Manual marks a boost that the listener sent.
    public enum Kind: String, Codable, Sendable { case auto, manual }

    public let id: UUID
    public let date: Date
    public let kind: Kind
    public let title: String
    public let artist: String?
    public let amountSats: Int
    public let message: String?
    public let parts: [BoostPartResult]

    public init(
        id: UUID = UUID(), date: Date, kind: Kind, title: String, artist: String?,
        amountSats: Int, message: String?, parts: [BoostPartResult]
    ) {
        self.id = id
        self.date = date
        self.kind = kind
        self.title = title
        self.artist = artist
        self.amountSats = amountSats
        self.message = message
        self.parts = parts
    }

    /// ADR 0048 item 57: the result of the entry. Failed parts take precedence over parts with no known result.
    /// A failed entry has only failed parts. A partly failed entry has one or more failed parts and one or more
    /// other parts.
    public var result: BoostEntryResult {
        let failed = parts.filter { $0.result == .failed }.count
        if failed > 0 { return failed == parts.count ? .failed : .partlyFailed }
        if parts.contains(where: { $0.result == .unknown }) { return .notKnownYet }
        return .confirmed
    }

    /// The sum of the sats of the parts with the result confirmed.
    public var confirmedSats: Int {
        parts.filter { $0.result == .confirmed }.reduce(0) { $0 + $1.sats }
    }

    /// True when one or more parts are retryable.
    public var hasRetryableParts: Bool {
        parts.contains { $0.isRetryable }
    }

    /// The sum of the sats of the retryable parts.
    public var retryableSats: Int {
        parts.filter(\.isRetryable).reduce(0) { $0 + $1.sats }
    }

    /// The same entry (id, date, kind, title, artist, amount, message) with new parts.
    public func replacingParts(_ parts: [BoostPartResult]) -> BoostHistoryEntry {
        BoostHistoryEntry(
            id: id, date: date, kind: kind, title: title, artist: artist,
            amountSats: amountSats, message: message, parts: parts
        )
    }
}

/// The last 200 boosts, newest first.
///
/// ADR 0047 §The history owns this list and its file store.
public struct BoostHistory: Equatable, Sendable {
    /// The maximum number of entries that the history keeps.
    public static let capacity = 200

    public private(set) var entries: [BoostHistoryEntry]

    /// Keeps only the first `capacity` entries of the given list.
    public init(entries: [BoostHistoryEntry] = []) {
        self.entries = Array(entries.prefix(Self.capacity))
    }

    /// Inserts the entry first, then keeps the first `capacity` entries.
    public mutating func add(_ entry: BoostHistoryEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity {
            entries.removeLast(entries.count - Self.capacity)
        }
    }

    /// Replaces the entry with the same id, at the same position.
    /// When no entry has that id, the history does not change.
    public mutating func update(_ entry: BoostHistoryEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
    }

    /// Encodes the entries as JSON, with ISO 8601 dates.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(entries)
    }

    /// Decodes a history from JSON that `encoded()` wrote.
    public static func decode(_ data: Data) throws -> BoostHistory {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let entries = try decoder.decode([BoostHistoryEntry].self, from: data)
        return BoostHistory(entries: entries)
    }
}

/// A store for the boost history.
public protocol BoostHistoryStoring: Sendable {
    /// Loads the stored history. A missing file or a bad file gives an empty history.
    func load() async -> BoostHistory
    /// Adds the entry to the stored history, and gives the new history.
    func add(_ entry: BoostHistoryEntry) async -> BoostHistory
    /// Replaces the stored entry with the same id, and gives the new history.
    func update(_ entry: BoostHistoryEntry) async -> BoostHistory
}

/// Stores the boost history in a file. ADR 0047 §The history names this store.
///
/// The app keeps the file in its Application Support folder, off the main actor (ADR 0006).
public actor BoostHistoryFileStore: BoostHistoryStoring {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Loads the stored history. A missing file or a bad file gives an empty history.
    public func load() async -> BoostHistory {
        guard let data = try? Data(contentsOf: fileURL) else { return BoostHistory() }
        return (try? BoostHistory.decode(data)) ?? BoostHistory()
    }

    /// Loads the file, adds the entry, and writes the file. Gives the new history.
    ///
    /// A write error does not throw. A history problem does not stop a payment.
    /// This method gives the result in memory. The write can fail, and the result stays correct.
    public func add(_ entry: BoostHistoryEntry) async -> BoostHistory {
        var history = await load()
        history.add(entry)
        write(history)
        return history
    }

    /// Loads the file, replaces the entry with the same id, and writes the file. Gives the new history.
    ///
    /// A write error does not throw, as in `add(_:)`.
    public func update(_ entry: BoostHistoryEntry) async -> BoostHistory {
        var history = await load()
        history.update(entry)
        write(history)
        return history
    }

    /// Writes the history to the file, as one atomic write.
    /// Creates the folder of the file when the folder is missing.
    /// Ignores a write error.
    private func write(_ history: BoostHistory) {
        guard let data = try? history.encoded() else { return }
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}

/// The user texts for one boost history entry.
public enum BoostHistoryText {
    /// ADR 0048 item 57: the mark and the words of the result line of an entry.
    public static func resultLine(for entry: BoostHistoryEntry) -> String {
        "\(mark(for: entry.result)) \(resultWords(for: entry))"
    }

    /// ADR 0048 item 57: the words of the result line, with no mark.
    public static func resultWords(for entry: BoostHistoryEntry) -> String {
        let total = entry.parts.count
        switch entry.result {
        case .failed, .partlyFailed:
            return "\(entry.parts.filter { $0.result == .failed }.count) of \(CountText.count(total, "payment", "payments")) failed"
        case .notKnownYet:
            return "\(entry.parts.filter { $0.result == .unknown }.count) of \(CountText.count(total, "payment", "payments")) not known yet"
        case .confirmed:
            return total == 1 ? "Payment confirmed" : "All \(total) payments confirmed"
        }
    }

    /// ADR 0048 item 57: the mark of an entry result. The words of the line tell a failed entry from a partly
    /// failed entry, so color is not the only sign (musicindex ADR 0068 R-STATUS-1).
    public static func mark(for result: BoostEntryResult) -> String {
        switch result {
        case .confirmed: "✓"
        case .partlyFailed, .failed: "✕"
        case .notKnownYet: "?"
        }
    }

    /// ADR 0048 item 58: the mark of the result of one part.
    public static func mark(for result: BoostPaymentResult) -> String {
        switch result {
        case .confirmed: "✓"
        case .failed: "✕"
        case .unknown: "?"
        }
    }

    /// The result word of one part (ADR 0048 item 58).
    public static func label(for result: BoostPaymentResult) -> String {
        switch result {
        case .confirmed:
            return "Confirmed"
        case .failed:
            return "Failed"
        case .unknown:
            return "Not known yet"
        }
    }

    /// The path text of a lightning address part: "Keysend" or "Invoice" (ADR 0023).
    /// Nil for a keysend part and for a part with no path.
    public static func path(for part: BoostPartResult) -> String? {
        guard part.kind == .lightningAddress else { return nil }
        switch part.path {
        case .keysend:
            return "Keysend"
        case .invoice:
            return "Invoice"
        case nil:
            return nil
        }
    }

    /// The text of the failure reason of one part. Nil when the part has no failure.
    /// ADR 0047 §The failure reason names the reasons.
    public static func reason(for part: BoostPartResult) -> String? {
        switch part.failure {
        case nil:
            return nil
        case .walletError(let code, let message):
            return "Wallet error \(code): \(message)"
        case .unsupported:
            return "The wallet does not support this payment."
        case .invalidResponse:
            return "The wallet answer was not valid."
        case .notSent:
            return "The payment was not sent."
        case .lightningAddress:
            return "The lightning address request failed."
        }
    }
}

// These conversions end when the history store moves to lib L6 (task 001, D1).
public extension BoostPartResult {
    init(libPart part: MusicIndexFFI.BoostPartResult) {
        self.init(
            name: part.name, kind: part.kind == .keysend ? .keysend : .lightningAddress,
            msat: part.msat, result: BoostPaymentResult(libResult: part.result),
            failure: part.failure.map(BoostFailure.init(libFailure:)),
            retry: part.retry.map(BoostRetryPayment.init(libRetry:)), attempts: Int(part.attempts),
            path: part.path.map { $0 == .keysend ? .keysend : .invoice }
        )
    }

    var libPart: MusicIndexFFI.BoostPartResult {
        MusicIndexFFI.BoostPartResult(
            name: name, kind: kind == .keysend ? .keysend : .lightningAddress,
            msat: msat, result: result.libResult, failure: failure?.libFailure,
            retry: retry?.libRetry, attempts: Int64(attempts),
            path: path.map { $0 == .keysend ? .keysend : .invoice }
        )
    }
}

private extension BoostPaymentResult {
    init(libResult: MusicIndexFFI.BoostPaymentResult) {
        switch libResult {
        case .confirmed: self = .confirmed
        case .failed: self = .failed
        case .unknown: self = .unknown
        }
    }

    var libResult: MusicIndexFFI.BoostPaymentResult {
        switch self {
        case .confirmed: .confirmed
        case .failed: .failed
        case .unknown: .unknown
        }
    }
}

private extension BoostFailure {
    init(libFailure: MusicIndexFFI.BoostFailure) {
        switch libFailure {
        case .walletError(let code, let message): self = .walletError(code: code, message: message)
        case .unsupported: self = .unsupported
        case .invalidResponse: self = .invalidResponse
        case .notSent: self = .notSent
        case .lightningAddress: self = .lightningAddress
        }
    }

    var libFailure: MusicIndexFFI.BoostFailure {
        switch self {
        case .walletError(let code, let message): .walletError(code: code, message: message)
        case .unsupported: .unsupported
        case .invalidResponse: .invalidResponse
        case .notSent: .notSent
        case .lightningAddress: .lightningAddress
        }
    }
}

private extension BoostRetryPayment {
    init(libRetry: MusicIndexFFI.BoostRetryPayment) {
        switch libRetry {
        case .keysend(let pubkey, let amount, let records):
            self = .keysend(pubkey: pubkey, amountMsat: amount,
                            tlvRecords: records.map { TLVRecord(type: $0.tlvType, value: $0.value) })
        case .lightningAddress(let name, let host, let amount, let comment, let records, let payerName):
            self = .lightningAddress(
                name: name, host: host, amountMsat: amount, comment: comment,
                tlvRecords: records?.map { TLVRecord(type: $0.tlvType, value: $0.value) }, payerName: payerName
            )
        }
    }

    var libRetry: MusicIndexFFI.BoostRetryPayment {
        switch self {
        case .keysend(let pubkey, let amount, let records):
            .keysend(pubkey: pubkey, amountMsat: amount,
                     tlvRecords: records.map { NwcTlvRecord(tlvType: $0.type, value: $0.value) })
        case .lightningAddress(let name, let host, let amount, let comment, let records, let payerName):
            .lightningAddress(
                name: name, host: host, amountMsat: amount, comment: comment,
                tlvRecords: records?.map { NwcTlvRecord(tlvType: $0.type, value: $0.value) }, payerName: payerName
            )
        }
    }
}
