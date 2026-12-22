import Foundation
import MusicIndexFFI

/// Stores the overrides in UserDefaults. ADR 0047 §Overrides item 10.
public struct BoostOverrides {
    private let defaults: UserDefaults
    private let key = "rainbrook.autoBoost.overrides"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// ADR 0058 item 29: remove stored artist overrides and other invalid elements on the first read.
    public var all: [BoostOverride] {
        guard let data = defaults.data(forKey: key),
              let elements = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return [] }
        let decoded = elements.compactMap { element -> BoostOverride? in
            guard JSONSerialization.isValidJSONObject(element),
                  let encoded = try? JSONSerialization.data(withJSONObject: element),
                  let value = try? JSONDecoder().decode(StoredBoostOverride.self, from: encoded) else { return nil }
            return value.binding
        }
        let values = boostValidOverrides(overrides: decoded)
        if values.count != elements.count, let cleaned = try? JSONEncoder().encode(try values.map(StoredBoostOverride.init)) {
            defaults.set(cleaned, forKey: key)
        }
        return values
    }

    public func choice(for target: BoostOverrideTarget) -> BoostOverrideChoice? {
        all.first { $0.target == target }?.choice
    }

    /// Sets a target choice. Nil removes the override. ADR 0047 §Overrides items 1 and 7.
    @discardableResult
    public func set(_ choice: BoostOverrideChoice?, for target: BoostOverrideTarget, name: String) -> Bool {
        guard let values = boostSetOverride(overrides: all, choice: choice, target: target, name: name) else {
            return false
        }
        guard let data = try? JSONEncoder().encode(try values.map(StoredBoostOverride.init)) else { return false }
        defaults.set(data, forKey: key)
        return true
    }

}

extension BoostOverrides {
    public func amount(
        permitted: Bool, release: BoostOverrideTarget?, station: BoostOverrideTarget?, defaultAmount: Int
    ) -> AutoBoostAmount {
        boostOverrideAmount(overrides: all, permitted: permitted, release: release, station: station,
                            defaultAmount: Int64(defaultAmount))
    }

    /// The amount of an on-demand item. ADR 0047 §Where auto-boost applies: **Episodes without songs** is off by default,
    /// and the app has no switch for it. Thus no episode gets an auto-boost.
    /// `libraryMedium` is the medium of the Library track of a private item. The crate gives each private item the group
    /// music, so only the medium tells a private episode from a private track.
    /// The musicindex-lib function that finds the songs of an episode replaces this rule.
    public func onDemandAmount(
        item: QueueItem?, libraryMedium: String?, release: BoostOverrideTarget?, defaultAmount: Int
    ) -> AutoBoostAmount {
        amount(permitted: item.map { Self.isMusic($0, libraryMedium: libraryMedium) } ?? false,
               release: release, station: nil, defaultAmount: defaultAmount)
    }

    private static func isMusic(_ item: QueueItem, libraryMedium: String?) -> Bool {
        guard item.group == .music else { return false }
        guard isPrivateKey(key: item.feedGuid) else { return true }
        return ["music", "musicL"].contains(libraryMedium)
    }

    /// The station override target of a station candidate: the selected station only when it plays
    /// (`BoostShowState.stationPlays`), else no station target. A station that is only selected in the list does not
    /// change the amount of a live item boost. Operator choice of 2026-12-18 in
    /// docs/tasks/boost-task-004-station-override-of-the-station-that-plays.md.
    public static func stationTarget(selectedStationID: String?, stationPlays: Bool) -> BoostOverrideTarget? {
        guard stationPlays, let id = selectedStationID.flatMap(UUID.init(uuidString:)) else { return nil }
        return .station(id: id.uuidString)
    }
}

// These records preserve the UserDefaults JSON form from before the binding change.
private struct StoredBoostOverride: Codable {
    enum Target: Codable {
        case release(feedGuid: String)
        case station(id: UUID)
    }
    enum Choice: Codable {
        case amount(Int64)
        case never
    }
    let target: Target
    let name: String
    let choice: Choice

    init(_ value: BoostOverride) throws {
        switch value.target {
        case .release(let guid): target = .release(feedGuid: guid)
        case .station(let id): 
            guard let uuid = UUID(uuidString: id) else { throw EncodingError.invalidValue(id, .init(codingPath: [], debugDescription: "Invalid station UUID")) }
            target = .station(id: uuid)
        }
        name = value.name
        switch value.choice {
        case .amount(let sats): choice = .amount(sats)
        case .never: choice = .never
        }
    }

    var binding: BoostOverride {
        let bindingTarget: BoostOverrideTarget
        switch target {
        case .release(let guid): bindingTarget = .release(feedGuid: guid)
        case .station(let id): bindingTarget = .station(id: id.uuidString)
        }
        let bindingChoice: BoostOverrideChoice
        switch choice {
        case .amount(let sats): bindingChoice = .amount(sats: sats)
        case .never: bindingChoice = .never
        }
        return BoostOverride(target: bindingTarget, name: name, choice: bindingChoice)
    }
}
