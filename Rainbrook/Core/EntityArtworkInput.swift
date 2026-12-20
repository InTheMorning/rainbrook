import Foundation
import MusicIndexFFI

public enum EntityCoverArtwork: Equatable {
    case image(Cover)
    case mosaic([Cover?])
    case placeholder
}

public struct EntityArtworkInput {
    public let ownImage: String?
    private let candidates: [(url: String?, source: CoverSource)]

    public var covers: [String?] { candidates.map(\.url) }

    public static func publisherArtist(ownImage: String?, works: PageWorks?) -> Self {
        let works = (works?.listed ?? []) + (works?.claims ?? [])
        return Self(ownImage: ownImage, candidates: works.map { ($0.imageUrl, .index) })
    }

    public static func namedArtist(linkImages: [URL?]) -> Self {
        Self(ownImage: nil, candidates: linkImages.map { ($0?.absoluteString, .index) })
    }

    public static func libraryArtist(_ row: LibraryArtistRow, releasesByID: [String: LibraryRelease]) -> Self {
        let releases = row.releaseIds.compactMap { releasesByID[$0] }
        return Self(ownImage: row.artworkUrl, candidates: releases.map {
            ($0.artworkUrl, $0.isPrivate ? .privateFeed : .index)
        })
    }

    public static func personalPlaylist(_ playlist: PersonalPlaylist) -> Self {
        Self(ownImage: nil, candidates: playlist.entries.map {
            ($0.track.artworkUrl, $0.track.isPrivate ? .privateFeed : .index)
        })
    }

    public func resolve() -> EntityCoverArtwork {
        switch entityArtwork(ownImage: ownImage, covers: covers) {
        case .image(let url):
            let cover: Cover?
            if ownImage != nil, entityArtwork(ownImage: ownImage, covers: []) == .image(url: url) {
                cover = Cover(URL(string: url), source: .index)
            } else {
                cover = matchingCovers(for: [url])[url]
            }
            return cover.map(EntityCoverArtwork.image) ?? .placeholder
        case .mosaic(let cells):
            let matches = matchingCovers(for: Set(cells))
            return .mosaic(cells.map { matches[$0] })
        case .placeholder:
            return .placeholder
        }
    }

    private func matchingCovers(for urls: Set<String>) -> [String: Cover] {
        var matches: [String: Cover] = [:]
        for candidate in candidates {
            // The binding applies the same URL parser to one cover and to the mosaic cells.
            guard let url = candidate.url,
                  case .image(let parsed) = entityArtwork(ownImage: nil, covers: [url]),
                  urls.contains(parsed), matches[parsed] == nil else { continue }
            let original = URL(string: url.trimmingCharacters(in: .whitespacesAndNewlines))
            matches[parsed] = Cover(original ?? URL(string: parsed), source: candidate.source)
            if matches.count == urls.count { break }
        }
        return matches
    }
}
