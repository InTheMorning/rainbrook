import MusicIndexFFI

extension RelayTrackDisplay {
    /// A display state for a test. Each field that the test does not give is empty.
    static func fixture(
        artist: String, title: String, artwork: RelayArtwork?, value: RelayValueIdentity? = nil,
        album: String? = nil, songLine: String? = nil, playId: String? = nil, funding: [RelaySupportLink] = [],
        pubDate: RelayPublicationDay? = nil
    ) -> RelayTrackDisplay {
        RelayTrackDisplay(
            artist: artist, title: title, artwork: artwork, value: value, album: album, songLine: songLine,
            playId: playId, funding: funding, pubDate: pubDate
        )
    }
}
