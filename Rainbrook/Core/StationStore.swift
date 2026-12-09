import Foundation

/// Stores the list of stations and the selected station, in UserDefaults.
/// ADR 0017 §The station. With no stored list, the list is empty and no station is selected (ADR 0029).
public struct StationStore {
    /// The highest number of stations the list keeps.
    public static let maximumCount = 20

    private static let stationsKey = "rainbrook.stations"
    private static let selectedIDKey = "rainbrook.selectedStationID"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The stored stations. A stored list that does not decode gives an empty list.
    public var stations: [Station] {
        guard let data = defaults.data(forKey: Self.stationsKey),
              let list = try? JSONDecoder().decode([Station].self, from: data) else {
            return []
        }
        return list
    }

    /// The identifier of the selected station, or nil.
    public var selectedID: UUID? {
        guard let text = defaults.string(forKey: Self.selectedIDKey) else { return nil }
        return UUID(uuidString: text)
    }

    /// The selected station, or nil.
    public var selected: Station? {
        guard let id = selectedID else { return nil }
        return stations.first { $0.id == id }
    }

    /// Adds the station at the end. Throws StationError.listFull at 20 stations.
    public func add(_ station: Station) throws {
        var list = stations
        guard list.count < Self.maximumCount else {
            throw StationError.listFull
        }
        list.append(station)
        Self.save(list, defaults: defaults)
    }

    /// Replaces the station with the same id. An unknown id changes nothing.
    public func update(_ station: Station) {
        var list = stations
        guard let index = list.firstIndex(where: { $0.id == station.id }) else { return }
        list[index] = station
        Self.save(list, defaults: defaults)
    }

    /// ADR 0048 item 10: removes the station and gives its position and selection for Undo.
    /// If it is the selected station, no station is selected.
    public func deleteForUndo(id: UUID) -> StationDeletion? {
        var list = stations
        guard let index = list.firstIndex(where: { $0.id == id }) else { return nil }
        let deletion = StationDeletion(station: list.remove(at: index), index: index, wasSelected: selectedID == id)
        Self.save(list, defaults: defaults)
        if deletion.wasSelected {
            defaults.removeObject(forKey: Self.selectedIDKey)
        }
        return deletion
    }

    /// ADR 0048 item 10: restores the station and its selection. An existing id changes nothing.
    public func restore(_ deletion: StationDeletion) {
        var list = stations
        guard !list.contains(where: { $0.id == deletion.station.id }) else { return }
        list.insert(deletion.station, at: max(0, min(deletion.index, list.count)))
        Self.save(list, defaults: defaults)
        if deletion.wasSelected {
            select(id: deletion.station.id)
        }
    }

    /// Selects the station. An unknown id changes nothing.
    public func select(id: UUID) {
        guard stations.contains(where: { $0.id == id }) else { return }
        defaults.set(id.uuidString, forKey: Self.selectedIDKey)
    }

    /// Writes the list as JSON.
    private static func save(_ stations: [Station], defaults: UserDefaults) {
        let data = (try? JSONEncoder().encode(stations)) ?? Data()
        defaults.set(data, forKey: stationsKey)
    }
}
