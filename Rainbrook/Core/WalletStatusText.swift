import Foundation

/// The user texts for the Wallet section of Settings.
/// ADR 0007 §Settings and §Connection test name these texts.
public enum WalletStatusText {
    /// The text for a correct connection test.
    public static func connected(_ info: WalletInfo) -> String {
        if let alias = info.alias {
            return appText("Connected to %2$@. %1$lld methods available.", count: info.methods.count, alias)
        }
        return appText("Connected to the wallet. %lld methods available.", count: info.methods.count)
    }

    /// The keysend warning for the wallet. Returns nil if the wallet supports keysend.
    public static func keysendWarning(_ info: WalletInfo) -> String? {
        guard !info.supportsKeysend else { return nil }
        return appText("This wallet does not support keysend. Streaming payments need keysend.")
    }

    /// The text for a Keychain error when the app reads, saves or removes the connection.
    public static let storageFailure = appText("Rainbrook cannot access the wallet connection in the Keychain.")

    /// The text for an error during paste or during the connection test.
    public static func failure(_ error: any Error) -> String {
        if let parseError = error as? NWCConnection.ParseError {
            return parseError.errorDescription ?? appText("This is not a Nostr Wallet Connect link.")
        }
        if let clientError = error as? NWCClient.Error {
            return text(for: clientError)
        }
        return appText("Rainbrook cannot connect to the relay.")
    }

    private static func text(for error: NWCClient.Error) -> String {
        switch error {
        case .noInfoEvent:
            return appText("The wallet did not publish its information. Examine the connection in your wallet.")
        case .unsupportedEncryption:
            return appText("The wallet uses an encryption that Rainbrook does not support.")
        case .relayRejected:
            return appText("The relay did not accept the request.")
        case .walletError(let code, _):
            return appText("The wallet returned the error %@.", code)
        case .invalidResponse:
            return appText("Rainbrook cannot read the response of the wallet.")
        case .timeout:
            return appText("The wallet did not answer in 10 seconds.")
        }
    }
}
