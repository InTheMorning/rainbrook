import Foundation

/// ADR 0036 §Overrides item 2. The episode and the show wait for a later plan.
public enum BoostOverrideTarget: Codable, Hashable, Sendable {
    case release(feedGuid: String)
    case artistName(key: String)
    case artistPublisher(feedGuid: String)
    case station(id: UUID)
}

/// ADR 0036 §Overrides item 1. Use the default means no override.
public enum BoostOverrideChoice: Codable, Equatable, Sendable {
    case amount(Int)
    case never
}

public struct BoostOverride: Codable, Equatable, Sendable {
    public let target: BoostOverrideTarget
    public let name: String
    public let choice: BoostOverrideChoice

    public init(target: BoostOverrideTarget, name: String, choice: BoostOverrideChoice) {
        self.target = target
        self.name = name
        self.choice = choice
    }
}

/// Stores the overrides in UserDefaults. ADR 0036 §Overrides item 10.
public struct BoostOverrides {
    private let defaults: UserDefaults
    private let key = "rainbrook.autoBoost.overrides"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The stored overrides in the sequence that the listener set them. A bad value gives an empty list.
    public var all: [BoostOverride] {
        guard let data = defaults.data(forKey: key),
              let values = try? JSONDecoder().decode([BoostOverride].self, from: data) else { return [] }
        return values.filter(Self.isValid)
    }

    public func choice(for target: BoostOverrideTarget) -> BoostOverrideChoice? {
        all.first { $0.target == target }?.choice
    }

    /// Sets a target choice. Nil removes the override. ADR 0036 §Overrides items 1 and 7.
    @discardableResult
    public func set(_ choice: BoostOverrideChoice?, for target: BoostOverrideTarget, name: String) -> Bool {
        if case .amount(let amount) = choice, !BoostSettings.amountRange.contains(amount) { return false }
        var values = all
        if let index = values.firstIndex(where: { $0.target == target }) {
            if let choice {
                values[index] = BoostOverride(target: target, name: name, choice: choice)
            } else {
                values.remove(at: index)
            }
        } else if let choice {
            values.append(BoostOverride(target: target, name: name, choice: choice))
        }
        guard let data = try? JSONEncoder().encode(values) else { return false }
        defaults.set(data, forKey: key)
        return true
    }

    private static func isValid(_ value: BoostOverride) -> Bool {
        guard case .amount(let amount) = value.choice else { return true }
        return BoostSettings.amountRange.contains(amount)
    }
}

public enum AutoBoostAmount: Equatable, Sendable {
    case amount(Int)
    case notPermitted
    case never(BoostOverrideTarget)
}

extension BoostOverrides {
    /// Selects the most specific permitted override. ADR 0036 §Overrides item 3.
    public func amount(
        permitted: Bool,
        release: BoostOverrideTarget?,
        artist: BoostOverrideTarget?,
        station: BoostOverrideTarget?,
        defaultAmount: Int
    ) -> AutoBoostAmount {
        guard permitted else { return .notPermitted }
        let candidates: [(BoostOverrideTarget?, Int)] = [(release, 0), (artist, 1), (station, 2)]
        for (candidate, position) in candidates {
            guard let target = candidate, Self.matchesPosition(target, at: position) else { continue }
            guard let choice = choice(for: target) else { continue }
            switch choice {
            case .amount(let amount): return .amount(amount)
            case .never: return .never(target)
            }
        }
        return .amount(defaultAmount)
    }

    private static func matchesPosition(_ target: BoostOverrideTarget, at position: Int) -> Bool {
        switch (position, target) {
        case (0, .release): return true
        case (1, .artistName), (1, .artistPublisher): return true
        case (2, .station): return true
        default: return false
        }
    }
}

extension BoostOverrides {
    /// ADR 0036 §Overrides item 11: the release and artist targets of an on-demand track.
    public static func onDemandTargets(
        feedGuid: String, publisherFeedGuid: String?, followedArtistFeeds: [Follow: [String]]
    ) -> (release: BoostOverrideTarget, artist: BoostOverrideTarget?) {
        let release = BoostOverrideTarget.release(feedGuid: feedGuid)
        if let publisherFeedGuid, !publisherFeedGuid.isEmpty {
            return (release, .artistPublisher(feedGuid: publisherFeedGuid))
        }
        let follow = followedArtistFeeds.keys.sorted { $0.key < $1.key }.first {
            $0.kind == .artistName && followedArtistFeeds[$0]?.contains(feedGuid) == true
        }
        return (release, follow.map { .artistName(key: $0.key) })
    }
}
