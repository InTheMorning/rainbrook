import Foundation

/// A count with its word: the singular word for a count of 1, else the plural word. This is the rule of `noun` in
/// musicindex-lib `api/src/boost/status_text.rs` (lib c0f36ff). Use the lib text where the lib gives one.
public enum CountText {
    public static func count<N: BinaryInteger>(_ count: N, _ singular: String, _ plural: String) -> String {
        "\(count) \(word(isOne: count == 1, singular, plural))"
    }

    public static func word(isOne: Bool, _ singular: String, _ plural: String) -> String {
        isOne ? singular : plural
    }

    public static func sats<N: BinaryInteger>(_ sats: N) -> String {
        count(sats, "sat", "sats")
    }
}
