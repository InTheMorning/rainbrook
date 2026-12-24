import Foundation

/// A store for one secret text value.
/// ADR 0007 §Module boundaries names this protocol. The app target supplies the Keychain version.
public protocol SecretStore: Sendable {
    /// Reads the stored value. Returns nil if nothing is stored.
    func read() async throws -> String?
    /// Stores the value. Each write replaces the stored value.
    func write(_ value: String) async throws
    /// Removes the stored value. This call succeeds if nothing is stored.
    func delete() async throws
}

/// Stores and reads the wallet connection, through a `SecretStore`.
public struct WalletStore: Sendable {
    private let secrets: any SecretStore

    public init(secrets: any SecretStore) {
        self.secrets = secrets
    }

    /// Reads the stored connection.
    /// Returns nil if nothing is stored, or if the stored value does not parse.
    public func connection() async throws -> NWCConnection? {
        guard let value = try await secrets.read() else { return nil }
        return try? NWCConnection(uri: value)
    }

    /// Stores the connection URI.
    public func save(_ connection: NWCConnection) async throws {
        try await secrets.write(connection.uri)
    }

    /// Removes the stored connection.
    public func remove() async throws {
        try await secrets.delete()
    }
}

/// Tells if the app must delete the wallet connection of an earlier installation. ADR 0007 §Storage.
///
/// iOS keeps a Keychain item when the user deletes the app. iOS deletes the settings and the files of the app.
public struct WalletCleanup {
    public static let key = "rainbrook.walletCleanup"
    private static let due = "due"
    private static let done = "done"

    private let defaults: UserDefaults
    private let dataFolder: URL

    /// The settings and the data folder of the app.
    public static var standard: WalletCleanup {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return WalletCleanup(defaults: .standard,
                             dataFolder: support.appendingPathComponent("Rainbrook", isDirectory: true))
    }

    public init(defaults: UserDefaults, dataFolder: URL) {
        self.defaults = defaults
        self.dataFolder = dataFolder
    }

    /// Call this before the app writes a setting or a file.
    /// An installation from before this rule has no state, but it has settings or files. Its wallet connection stays.
    public func isDue() -> Bool {
        if let state = defaults.string(forKey: Self.key) { return state == Self.due }
        let isUpdate = FileManager.default.fileExists(atPath: dataFolder.path)
            || defaults.dictionaryRepresentation().keys.contains { $0.hasPrefix("rainbrook.") }
        defaults.set(isUpdate ? Self.done : Self.due, forKey: Self.key)
        return !isUpdate
    }

    /// Call this after the deletion, or after the user connects a wallet.
    /// After a deletion that failed, the state stays, and the next start tries again.
    public func finish() {
        defaults.set(Self.done, forKey: Self.key)
    }
}
