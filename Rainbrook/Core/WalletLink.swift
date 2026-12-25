import Foundation

/// A question that the app shows before a wallet link changes the stored connection.
public struct WalletLinkQuestion: Equatable, Sendable {
    public let title: String
    public let message: String
    public let action: String
    /// The answer deletes the stored connection.
    public let replacesWallet: Bool
}

/// The result of a wallet link. A failure has the text for the listener.
public enum WalletLinkResult: Equatable, Sendable {
    case connected
    case cancelled
    /// The app cannot read the link.
    case incorrectLink(String)
    /// The app cannot read or store the connection.
    case failed(String)
}

/// Connects a wallet from a `nostr+walletconnect` link. ADR 0007 §Connection link.
///
/// A different app or a web page can send the link. Thus the app stores nothing before the listener answers each
/// question. No question and no result contains the URI or the secret.
public struct WalletLink: Sendable {
    public static let scheme = "nostr+walletconnect"

    private let store: WalletStore

    public init(store: WalletStore) {
        self.store = store
    }

    public static func accepts(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme
    }

    /// Reads the link, asks the questions and stores the connection.
    /// `ask` shows one question. It gives yes only when the listener selects the action.
    public func open(_ url: URL, ask: @Sendable (WalletLinkQuestion) async -> Bool) async -> WalletLinkResult {
        let connection: NWCConnection
        do {
            connection = try NWCConnection(uri: url.absoluteString)
        } catch {
            return .incorrectLink(WalletStatusText.failure(error))
        }
        guard await ask(Self.connectQuestion(WalletSummary(connection))) else { return .cancelled }
        do {
            if let stored = try await store.connection(), stored != connection {
                guard await ask(Self.replaceQuestion(WalletSummary(stored))) else { return .cancelled }
            }
            try await store.save(connection)
            return .connected
        } catch {
            return .failed(WalletStatusText.storageFailure)
        }
    }

    private static func connectQuestion(_ wallet: WalletSummary) -> WalletLinkQuestion {
        WalletLinkQuestion(
            title: appText("Connect this wallet?"),
            message: appText("A link asks to connect this wallet. Relay: %1$@. Wallet: %2$@…",
                             wallet.relayHost, wallet.walletKeyPrefix),
            action: appText("Connect"),
            replacesWallet: false
        )
    }

    private static func replaceQuestion(_ stored: WalletSummary) -> WalletLinkQuestion {
        WalletLinkQuestion(
            title: appText("Replace the connected wallet?"),
            message: appText("Rainbrook deletes the connection to the wallet %1$@… on %2$@. To connect it again, you need its connection text.",
                             stored.walletKeyPrefix, stored.relayHost),
            action: appText("Replace"),
            replacesWallet: true
        )
    }
}
