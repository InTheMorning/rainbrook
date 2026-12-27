#if os(iOS)
import Foundation
import Security
import RainbrookCore

/// Stores one secret text in the Keychain: the wallet connection URI, or the push registration.
/// ADR 0007 §Storage and musicindex ADR 0172 R-PUSH-5 item 10 name these rules.
/// Each Keychain call runs in a dispatch queue block, off the main thread.
final class KeychainSecretStore: SecretStore {
    private enum UpdateResult: Equatable {
        case updated
        case notFound
    }

    private static let walletService = "org.musicindex.rainbrook.nwc"
    static let pushService = "org.musicindex.rainbrook.push"

    private let service: String
    private let account: String
    /// One queue for all instances, so the deletion at a new installation runs before each read.
    private static let queue = DispatchQueue(label: "org.musicindex.rainbrook.keychain")

    init(service: String = KeychainSecretStore.walletService, account: String = "default") {
        self.service = service
        self.account = account
    }

    func read() async throws -> String? {
        guard let data = try await copyData() else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func write(_ value: String) async throws {
        let data = Data(value.utf8)
        if try await updateItem(with: data) == .notFound { try await addItem(with: data) }
        if service == Self.walletService { WalletCleanup.standard.finish() }
    }

    func delete() async throws {
        try await deleteItem()
    }

    /// ADR 0007 §Storage: deletes the wallet connection that an earlier installation left.
    /// Call it at the start, before a model reads the wallet. The caller does not wait.
    func deleteAtNewInstallation() {
        guard WalletCleanup.standard.isDue() else { return }
        let query = searchQuery()
        Self.queue.async {
            let status = SecItemDelete(query as CFDictionary)
            if status == errSecSuccess || status == errSecItemNotFound { WalletCleanup.standard.finish() }
        }
    }

    // MARK: - Keychain calls, each in its own dispatch queue block

    private func copyData() async throws -> Data? {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data?, Error>) in
            Self.queue.async {
                var item: CFTypeRef?
                let status = SecItemCopyMatching(self.searchQuery(returningData: true) as CFDictionary, &item)
                switch status {
                case errSecSuccess: continuation.resume(returning: item as? Data)
                case errSecItemNotFound: continuation.resume(returning: nil)
                default: continuation.resume(throwing: KeychainError(status: status))
                }
            }
        }
    }

    private func updateItem(with data: Data) async throws -> UpdateResult {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<UpdateResult, Error>) in
            Self.queue.async {
                let status = SecItemUpdate(self.searchQuery() as CFDictionary, [kSecValueData as String: data] as CFDictionary)
                switch status {
                case errSecSuccess: continuation.resume(returning: .updated)
                case errSecItemNotFound: continuation.resume(returning: .notFound)
                default: continuation.resume(throwing: KeychainError(status: status))
                }
            }
        }
    }

    private func addItem(with data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Self.queue.async {
                var query = self.searchQuery()
                query[kSecValueData as String] = data
                query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                let status = SecItemAdd(query as CFDictionary, nil)
                switch status {
                case errSecSuccess: continuation.resume()
                default: continuation.resume(throwing: KeychainError(status: status))
                }
            }
        }
    }

    private func deleteItem() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Self.queue.async {
                let status = SecItemDelete(self.searchQuery() as CFDictionary)
                switch status {
                case errSecSuccess, errSecItemNotFound: continuation.resume()
                default: continuation.resume(throwing: KeychainError(status: status))
                }
            }
        }
    }

    /// The query that finds the one item this store owns.
    /// The item is a local, non-synchronizable generic password.
    private func searchQuery(returningData: Bool = false) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false
        ]
        if returningData {
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
        }
        return query
    }
}

/// An error from a Keychain call. It holds only the status number. It does not hold the secret.
struct KeychainError: Error, LocalizedError {
    let status: OSStatus

    var errorDescription: String? {
        "The Keychain returned status \(status)." // Log text
    }
}
#endif
