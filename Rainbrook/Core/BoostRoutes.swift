import Foundation
import MusicIndexFFI

/// The value routes of the boost sheet (ADR 0048 item 55 and musicindex ADR 0082 R-ROUTES-1 to R-ROUTES-5).
public struct BoostRoutes: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        /// The initial share keeps the custom key and value for the open row.
        public let share: BoostShare
        public let name: String
        public let fullAddress: String
        public let shortAddress: String
        public let typeText: String
        public let sharesText: String
        public var fee: Bool { share.destination.fee }
        public var fraction: Double { share.percent / 100 }
        public var percentageText: String { BoostRoutes.percentage(share.percent) }
        public var satsText: String {
            (Double(share.msat) / 1000).formatted(.number.precision(.fractionLength(0...3)))
        }
        /// The sats with the word, for example "1 sat" or "42.75 sats".
        public var satsLabel: String { "\(satsText) \(CountText.word(isOne: share.msat == 1000, "sat", "sats"))" }
        public var feeText: String? { fee ? "\(percentageText) of the total" : nil }

        fileprivate init(share: BoostShare, total: Double) {
            self.share = share
            switch share.destination.kind {
            case .node(let pubkey):
                fullAddress = pubkey
                shortAddress = MusicIndexFFI.shortAddress(text: pubkey)
                typeText = "Lightning node"
            case .lightningAddress(let name, let host):
                fullAddress = "\(name)@\(host)"
                shortAddress = fullAddress
                typeText = "Lightning address"
            }
            let suppliedName = share.destination.name ?? ""
            name = suppliedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fullAddress : suppliedName
            sharesText = "Shares: \(BoostRoutes.decimal(share.destination.split)) of \(BoostRoutes.decimal(total))"
        }
    }

    public struct Segment: Equatable, Sendable {
        public let name: String
        public let rows: [Row]
        public let isOther: Bool
        public var fraction: Double { rows.reduce(0) { $0 + $1.fraction } }
        public var fee: Bool { !isOther && rows.first?.fee == true }
    }

    public struct Group: Equatable, Sendable {
        public let title: String
        public let rows: [Row]
        public let emptyText: String
    }

    public let segments: [Segment]
    public let accessibilityName: String
    public let namesLine: String
    public let groups: [Group]

    public init(shares: [BoostShare]) {
        let total = shares.reduce(0) { $0 + $1.destination.split }
        let rows = shares.map { Row(share: $0, total: total) }
        // musicindex ADR 0082 R-ROUTES-3 item 4: equal shares keep their initial sequence.
        let byShare = rows.indices.sorted {
            let left = rows[$0].share.destination.split
            let right = rows[$1].share.destination.split
            return left == right ? $0 < $1 : left > right
        }.map { rows[$0] }
        groups = [
            Group(title: "Recipients", rows: byShare.filter { !$0.fee }, emptyText: "No recipients."),
            Group(title: "Fees", rows: byShare.filter(\.fee), emptyText: "No fees.")
        ]

        let positive = rows.indices.filter { rows[$0].share.percent > 0 }
        let largest = positive.sorted {
            let left = rows[$0].share.percent
            let right = rows[$1].share.percent
            return left == right ? $0 < $1 : left > right
        }
        let ordered = largest.filter { !rows[$0].fee } + largest.filter { rows[$0].fee }
        var named = Set<Int>()
        var rest = positive.reduce(0) { $0 + rows[$1].share.percent }
        // musicindex ADR 0082 R-ROUTES-1 item 4: name the largest shares before grouping the remaining shares.
        for index in largest {
            if named.count == 20 || (rest <= 10 && rows[index].share.percent < 5) { break }
            named.insert(index)
            rest -= rows[index].share.percent
        }
        if positive.count - named.count == 1 { named.formUnion(positive) }
        var shown = ordered.filter { named.contains($0) }.map {
            Segment(name: rows[$0].name, rows: [rows[$0]], isOther: false)
        }
        let other = ordered.filter { !named.contains($0) }.map { rows[$0] }
        if !other.isEmpty { shown.append(Segment(name: "Other", rows: other, isOther: true)) }
        segments = shown
        accessibilityName = ordered.map {
            let row = rows[$0]
            return "\(row.name) \(row.percentageText)" + (row.fee ? " fee" : "")
        }.joined(separator: " · ")

        // musicindex ADR 0082 R-ROUTES-2 items 2 to 4: the three largest named segments keep the bar sequence.
        let lineIndices = Set(largest.filter { named.contains($0) }.prefix(3))
        var line = ordered.filter { lineIndices.contains($0) }.map {
            let row = rows[$0]
            let name = row.name.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? row.name
            return "\(name) \(row.percentageText)"
        }
        let remaining = ordered.filter { !lineIndices.contains($0) }
        if !remaining.isEmpty {
            let percent = remaining.reduce(0) { $0 + rows[$1].share.percent }
            line.append("\(remaining.count) more \(Self.percentage(percent))")
        }
        namesLine = line.joined(separator: " · ")
    }

    private static func percentage(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + " %"
    }

    private static func decimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}
