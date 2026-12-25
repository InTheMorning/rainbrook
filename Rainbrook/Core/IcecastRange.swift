import Foundation

/// ADR 0020 §Stream quality: the URL that AVPlayer plays for a stream of an icecast-kh server, such as AzuraCast.
///
/// AVPlayer first asks for the bytes 0 to 1. Icecast-kh answers 206 with a false length for an endless stream. AVPlayer
/// then plays the stream as a file, and its next request does not ask for ICY titles. With an answer of 200, it asks
/// for them. The query item `_hdr` of icecast-kh makes the server ignore the range (`apply_client_tweaks` in `format.c`).
public enum IcecastRange {
    /// The range of the first request of AVPlayer.
    public static let probeRange = "bytes=0-1"
    /// The length that icecast-kh gives for each endless stream.
    private static let falseLength = "1073741823"
    /// The sum of the icecast-kh bits 32 (ignore the range) and 4 (its default, the type `audio/aac` for AAC+).
    private static let queryItem = "_hdr=36"

    /// Gives the URL with the query item when the answer to `probeRange` has the false length. Else gives the same URL.
    public static func playbackURL(_ url: URL, status: Int, contentRange: String?) -> URL {
        guard status == 206, contentRange?.split(separator: "/").last.map(String.init) == falseLength,
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
              parts.queryItems?.contains(where: { $0.name == "_hdr" }) != true else { return url }
        // The query of the station stays as it is, because it can have a signature.
        parts.percentEncodedQuery = [parts.percentEncodedQuery, queryItem]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "&")
        return parts.url ?? url
    }
}
