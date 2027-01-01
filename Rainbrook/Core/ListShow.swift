import MusicIndexFFI

extension ListShow: RawRepresentable, CaseIterable {
    public static var allCases: [Self] { [.allReleases, .downloadedOnly, .privateFeedsOnly] }

    public var rawValue: String {
        switch self {
        case .allReleases: "all"
        case .downloadedOnly: "downloadedOnly"
        case .privateFeedsOnly: "privateOnly"
        }
    }

    public init?(rawValue: String) {
        guard let value = Self.allCases.first(where: { $0.rawValue == rawValue }) else { return nil }
        self = value
    }
}
