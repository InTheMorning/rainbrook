import Foundation
import Observation
import MusicIndexFFI

/// Keeps the saved text and the node fields for musicindex ADR 0128.
@MainActor @Observable
public final class SavedCatalogFilter {
    public static let shared = SavedCatalogFilter()
    public static let key = "rainbrook.catalogFilter.text"
    public static let publicPlaylistsKey = "rainbrook.catalogFilter.publicPlaylists"
    public static let showExplicitKey = "rainbrook.showExplicit"
    public private(set) var text: String
    public var showExplicit: Bool {
        get { filter.showExplicit }
        set {
            guard newValue != showExplicit else { return }
            defaults.set(newValue, forKey: Self.showExplicitKey)
            reload()
        }
    }
    public private(set) var filter: ListFilter
    /// The toggle **Apply to public playlists** (musicindex ADR 0128 R-QUERY-25 item 8). It starts with on.
    public var appliesToPublicPlaylists: Bool {
        didSet { defaults.set(appliesToPublicPlaylists, forKey: Self.publicPlaylistsKey) }
    }
    public private(set) var fields = FilterFields(search: [:], lists: [:])
    private let defaults: UserDefaults
    @ObservationIgnored private var observer: (any NSObjectProtocol)?
    @ObservationIgnored private var subscribers: [UUID: AsyncStream<ListFilter>.Continuation] = [:]

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = Self.storedText(in: defaults)
        text = stored
        filter = Self.listFilter(text: stored, fields: FilterFields(search: [:], lists: [:]),
                                 showExplicit: defaults.bool(forKey: Self.showExplicitKey))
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
    public var showsPublicPlaylistsToggle: Bool { !filter.text.isEmpty }

    @discardableResult
    public func save(_ text: String) -> SavedFilterCheck {
        let check = savedFilterCheck(text: text, language: appLanguage)
        if check.errors.isEmpty {
            defaults.set(text, forKey: Self.key)
            reload()
        }
        return check
    }

    private static func listFilter(text: String, fields: FilterFields, showExplicit: Bool) -> ListFilter {
        let isEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return ListFilter(showExplicit: showExplicit, text: isEmpty ? "" : text, fields: fields)
    }

    public func setFields(_ fields: FilterFields) {
        guard self.fields != fields else { return }
        self.fields = fields
        if filter.text.isEmpty {
            let explicitChanged = !showExplicit && Self.explicitFields(fields) != Self.explicitFields(filter.fields)
            let recentFieldsChanged = fields.lists["feeds/recent"] != filter.fields.lists["feeds/recent"]
            guard explicitChanged || recentFieldsChanged else { return }
        }
        updateFilter(showExplicit: showExplicit)
    }

    private static func explicitFields(_ fields: FilterFields) -> FilterFields {
        func supported(_ types: [String: [String]]) -> [String: [String]] {
            types.compactMapValues { $0.contains("not_explicit") ? ["not_explicit"] : nil }
        }
        return FilterFields(search: supported(fields.search), lists: fields.lists.compactMapValues { types in
            let matches = supported(types)
            return matches.isEmpty ? nil : matches
        })
    }

    public func reload() {
        let stored = Self.storedText(in: defaults)
        let show = defaults.bool(forKey: Self.showExplicitKey)
        guard stored != text || show != showExplicit else { return }
        text = stored
        updateFilter(showExplicit: show)
    }

    private func updateFilter(showExplicit: Bool) {
        let next = Self.listFilter(text: text, fields: fields, showExplicit: showExplicit)
        guard next != filter else { return }
        filter = next
        for subscriber in subscribers.values { subscriber.yield(next) }
    }

    /// The reason why a track with this mark does not play, or nil (musicindex ADR 0164 R-EXPLICIT-3 item 7).
    public func playBlock(isExplicit: Bool) -> PlayBlock? {
        MusicIndexFFI.playBlock(isExplicit: isExplicit, showExplicit: showExplicit)
    }

    /// Gives the current filter and the stream of its changes.
    public func subscription() -> (ListFilter, AsyncStream<ListFilter>) {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(of: ListFilter.self)
        subscribers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor [weak self] in self?.subscribers[id] = nil }
        }
        return (filter, stream)
    }
}
