import Foundation
import MusicIndexFFI

/// Stores the crate text with the existing UserDefaults keys (ADR 0058).
/// UserDefaults supports access from different threads.
public struct StationStore: @unchecked Sendable {
    private static let stationsKey = "rainbrook.stations"
    private static let selectedIDKey = "rainbrook.selectedStationID"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func read(baseURL: URL, failed: (any Error) -> Void = { _ in }) -> MusicIndexFFI.StationList {
        do {
            let data = defaults.data(forKey: Self.stationsKey) ?? Data("[]".utf8)
            guard let json = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
            return try .read(baseUrl: baseURL.absoluteString, json: json,
                             selected: defaults.string(forKey: Self.selectedIDKey), language: appLanguage)
        } catch {
            failed(error)
            return MusicIndexFFI.StationList(baseUrl: baseURL.absoluteString)
        }
    }

    public func save(_ list: MusicIndexFFI.StationList) {
        defaults.set(Data(list.toJson().utf8), forKey: Self.stationsKey)
        defaults.set(list.view(language: appLanguage).selected, forKey: Self.selectedIDKey)
    }
}
