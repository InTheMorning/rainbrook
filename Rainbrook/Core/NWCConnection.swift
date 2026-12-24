import Foundation
import MusicIndexFFI

/// A parsed and validated Nostr Wallet Connect (NWC) URI.
/// ADR 0007 names the fields that this type must validate and store.
public struct NWCConnection: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public enum ParseError: Error, Equatable, LocalizedError {
        case scheme, publicKey, relay, secret

        public var errorDescription: String? {
            switch self {
            case .scheme:
                return appText("This is not a Nostr Wallet Connect link.")
            case .publicKey:
                return appText("The wallet key in the link is not correct.")
            case .relay:
                return appText("The link must contain a secure relay address (wss).")
            case .secret:
                return appText("The secret in the link is not correct.")
            }
        }
    }

    public let walletPublicKey: String
    public let relays: [URL]
    public let lud16: String?
    /// The canonical URI for storage. It holds the secret, and it gives an equal value when parsed again.
    public let uri: String

    /// musicindex ADR 0123 R-NWC-2 item 1: `parseNwcUri` of musicindex-lib reads the URI.
    public init(uri: String) throws {
        let connection: NwcConnection
        do {
            connection = try parseNwcUri(uri: uri.trimmingCharacters(in: .whitespacesAndNewlines))
        } catch let error as NwcError {
            throw Self.parseError(error)
        }
        let relays = connection.relays.compactMap(URL.init(string:))
        guard relays.count == connection.relays.count, !relays.isEmpty else { throw ParseError.relay }
        self.walletPublicKey = connection.walletPublicKey
        self.relays = relays
        self.lud16 = connection.lud16
        self.uri = connection.uri
    }

    private static func parseError(_ error: NwcError) -> ParseError {
        switch error {
        case .Scheme: .scheme
        case .PublicKey: .publicKey
        case .Relay: .relay
        // The parse gives only the four errors above. The other cases cannot occur here.
        case .Secret, .InvalidEvent, .UnsupportedEncryption, .Unsupported, .Encrypt: .secret
        }
    }

    public var description: String {
        "NWCConnection(walletPublicKey: \(keyPrefix), relays: \(relayHosts))"
    }

    public var debugDescription: String {
        "NWCConnection(walletPublicKey: \(keyPrefix), relays: \(relayHosts), lud16: \(lud16 ?? "nil"))"
    }

    public var customMirror: Mirror {
        Mirror(self, children: ["walletPublicKey": keyPrefix, "relays": relayHosts])
    }

    private var keyPrefix: String {
        String(walletPublicKey.prefix(8))
    }

    private var relayHosts: [String] {
        relays.compactMap(\.host)
    }
}
