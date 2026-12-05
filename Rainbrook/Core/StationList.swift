import Foundation

/// ADR 0040 item 10: the record that restores a deleted station.
public struct StationDeletion: Equatable, Sendable {
    public let station: Station
    public let index: Int
    public let wasSelected: Bool

    public init(station: Station, index: Int, wasSelected: Bool) {
        self.station = station
        self.index = index
        self.wasSelected = wasSelected
    }

    /// ADR 0040 item 60: the message in the deleted row.
    public var message: String { "Deleted \"\(station.name)\"." }
}

/// ADR 0040 item 60: a station row or its delete message.
public enum StationListRow: Equatable, Sendable, Identifiable {
    case station(Station)
    case deleted(StationDeletion)

    public var id: UUID {
        switch self {
        case .station(let station): station.id
        case .deleted(let deletion): deletion.station.id
        }
    }
}

public enum StationList {
    /// ADR 0040 item 60: keeps the position of the deleted row.
    public static func rows(stations: [Station], pending: StationDeletion?) -> [StationListRow] {
        var rows = stations.map { StationListRow.station($0) }
        if let pending {
            rows.insert(.deleted(pending), at: max(0, min(pending.index, rows.count)))
        }
        return rows
    }
}
