import Foundation

/// ADR 0048 item 10: the record that restores a deleted station.
public struct StationDeletion: Equatable, Sendable {
    public let station: Station
    public let index: Int
    public let wasSelected: Bool

    public init(station: Station, index: Int, wasSelected: Bool) {
        self.station = station
        self.index = index
        self.wasSelected = wasSelected
    }

}

public enum StationListRow: Equatable, Sendable, Identifiable {
    case station(Station)
    public var id: UUID {
        switch self { case .station(let station): station.id }
    }
}

public enum StationList {
    public static func rows(stations: [Station]) -> [StationListRow] {
        stations.map { .station($0) }
    }
}
