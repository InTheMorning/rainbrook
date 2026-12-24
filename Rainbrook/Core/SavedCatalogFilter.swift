import Foundation
import Observation
import MusicIndexFFI

/// Keeps the saved text and the node fields for musicindex ADR 0128.
@MainActor @Observable
public final class SavedCatalogFilter {
    public static let shared = SavedCatalogFilter()
    public static let key = "rainbrook.catalogFilter.text"
    public static let publicPlaylistsKey = "rainbrook.catalogFilter.publicPlaylists"
    public private(set) var text: String
    /// The toggle **Apply to public playlists** (musicindex ADR 0128 R-QUERY-25 item 8). It starts with on.
    public var appliesToPublicPlaylists: Bool {
        didSet { defaults.set(appliesToPublicPlaylists, forKey: Self.publicPlaylistsKey) }
    }
    public private(set) var fields = FilterFields(search: [:], lists: [:])
    private let defaults: UserDefaults
    @ObservationIgnored private var observer: (any NSObjectProtocol)?
    @ObservationIgnored private var subscribers: [UUID: AsyncStream<ListFilter?>.Continuation] = [:]

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        text = Self.storedText(in: defaults)
        appliesToPublicPlaylists = defaults.object(forKey: Self.publicPlaylistsKey) == nil
            || defaults.bool(forKey: Self.publicPlaylistsKey)
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.reload() }
        }
    }

    isolated deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        for subscriber in subscribers.values { subscriber.finish() }
    }

    /// A stored text can have the curved quotes of the iOS keyboard, which the parser does not read.
    private static func storedText(in defaults: UserDefaults) -> String {
        SearchFields.straightQuotes(defaults.string(forKey: key) ?? "")
    }

    /// The toggle shows only when a saved filter exists.
    public var showsPublicPlaylistsToggle: Bool { filter != nil }

    public var filter: ListFilter? { Self.listFilter(text: text, fields: fields) }

    @discardableResult
    public func save(_ text: String) -> SavedFilterCheck {
        let check = savedFilterCheck(text: text, language: appLanguage)
        if check.errors.isEmpty {
            defaults.set(text, forKey: Self.key)
            reload()
        }
        return check
    }

    public nonisolated static func listFilter(text: String, fields: FilterFields) -> ListFilter? {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil
            // The app does not hide explicit items yet, so each list shows them.
            : ListFilter(showExplicit: true, text: text, fields: fields)
    }

    public func setFields(_ fields: FilterFields) {
        guard self.fields != fields else { return }
        let previous = filter
        self.fields = fields
        // A list starts again after each filter event. With no saved filter, new fields must not move the list.
        if filter != previous { publish() }
    }

    public func reload() {
        let stored = Self.storedText(in: defaults)
        guard stored != text else { return }
        text = stored
        publish()
    }

    /// Gives the current filter and the stream of its changes.
    public func subscription() -> (ListFilter?, AsyncStream<ListFilter?>) {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(of: ListFilter?.self)
        subscribers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor [weak self] in self?.subscribers[id] = nil }
        }
        return (filter, stream)
    }

    private func publish() {
        for subscriber in subscribers.values { subscriber.yield(filter) }
    }
}
