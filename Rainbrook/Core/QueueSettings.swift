import Foundation
import MusicIndexFFI

public enum PlayButtonAction: String, CaseIterable, Sendable {
    case play, playNext, addToQueue

    public var title: String {
        switch self {
        case .play: appText("Play")
        case .playNext: appText("Play Next")
        case .addToQueue: appText("Add to Queue")
        }
    }

    public var symbol: String {
        switch self {
        case .play: "play.fill"
        case .playNext: PageMenuGlyph.symbol(.playNext)
        case .addToQueue: PageMenuGlyph.symbol(.addToQueue)
        }
    }
}

/// ADR 0034 §The end of the queue: stores the selection and moves the earlier switch value.
public struct QueueSettings {
    public static let endActionKey = "rainbrook.queue.endAction"
    public static let playButtonKey = "rainbrook.queue.playButton"
    public static let thenPlayStationKey = "rainbrook.queue.thenPlayStation"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var endAction: QueueEndAction {
        get {
            let stored = defaults.object(forKey: Self.endActionKey).map { ($0 as? String) ?? "" }
            let setting = queueEndActionSetting(
                stored: stored, thenPlayStation: defaults.bool(forKey: Self.thenPlayStationKey)
            )
            if let text = setting.write { defaults.set(text, forKey: Self.endActionKey) }
            if setting.removeThenPlayStation { defaults.removeObject(forKey: Self.thenPlayStationKey) }
            return setting.action
        }
        nonmutating set { defaults.set(queueEndActionText(action: newValue), forKey: Self.endActionKey) }
    }

    public var playButton: PlayButtonAction {
        get { defaults.string(forKey: Self.playButtonKey).flatMap(PlayButtonAction.init(rawValue:)) ?? .play }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.playButtonKey) }
    }
}
