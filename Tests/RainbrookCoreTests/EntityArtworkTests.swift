import Foundation
import XCTest
@testable import RainbrookCore

final class EntityArtworkTests: XCTestCase {
    private let urls = ["https://example.com/c", "https://example.com/a", "https://example.com/b"]

    func testPublisherArtistUsesListedWorksBeforeClaims() {
        for count in [0, 1, 3] {
            let works = urls.prefix(count).map { work($0, state: .confirmed) }
            let listed = Array(works.prefix(2))
            let claims = urls.prefix(count).dropFirst(2).map { work($0, state: .claim) }
            let input = EntityArtworkInput.publisherArtist(ownImage: nil, works: PageWorks(listed: listed, claims: claims))
            check(input, count: count)
        }
        let input = EntityArtworkInput.publisherArtist(
            ownImage: urls[2], works: PageWorks(listed: [work(urls[0], state: .confirmed)], claims: [])
        )
        XCTAssertEqual(input.resolve(), .image(cover(urls[2])))
    }

    func testNamedArtistUsesLinkOrder() {
        for count in [0, 1, 3] {
            let images = urls.prefix(count).map(Optional.some)
            check(EntityArtworkInput.namedArtist(linkImages: images), count: count)
        }
    }

    func testOwnImageAndCandidatesKeepTheExactAddress() {
        let address = " https://example.com/café cover.jpg "
        let expected = EntityCoverArtwork.image(cover(address))
        XCTAssertEqual(EntityArtworkInput.publisherArtist(ownImage: address, works: nil).resolve(), expected)
        let works = PageWorks(listed: [work(address, state: .confirmed)], claims: [])
        XCTAssertEqual(EntityArtworkInput.publisherArtist(ownImage: nil, works: works).resolve(), expected)
        XCTAssertEqual(EntityArtworkInput.namedArtist(linkImages: [address]).resolve(), expected)
    }

    /// Operator decision of 2026-12-25: a group shows full covers in a square, not covers in the logo shape.
    func testGroupOfSinglesHasAGridOfFullCovers() {
        let four = urls + ["https://example.com/d"]
        XCTAssertEqual(EntityArtworkInput.singles(coverURLs: four).resolve(), .grid(four.map { cover($0) }))
        XCTAssertEqual(EntityArtworkInput.singles(coverURLs: urls).resolve(),
                       .grid([cover(urls[0]), cover(urls[1]), cover(urls[2]), cover(urls[0])]))
        XCTAssertEqual(EntityArtworkInput.singles(coverURLs: Array(urls.prefix(2))).resolve(),
                       .grid([cover(urls[0]), cover(urls[1]), cover(urls[1]), cover(urls[0])]))
        XCTAssertEqual(EntityArtworkInput.singles(coverURLs: [urls[0]]).resolve(), .image(cover(urls[0])))
        XCTAssertEqual(EntityArtworkInput.singles(coverURLs: []).resolve(), .placeholder)
    }

    func testLibraryArtistUsesReleaseIDsInLibraryOrder() {
        var releases = ["unrelated": release("unrelated", url: "https://example.com/unrelated")]
        let ids = ["z", "m", "a"]
        for (id, url) in zip(ids, urls) { releases[id] = release(id, url: url) }
        for count in [0, 1, 3] {
            let row = LibraryArtistRow(isExplicit: false, id: "artist", title: "Artist", artworkUrl: nil, kind: .inferred,
                                       route: nil, sortDate: nil, feedGuids: ids, releaseIds: Array(ids.prefix(count)),
                                       singleTrackIds: [])
            check(EntityArtworkInput.libraryArtist(row, releasesByID: releases), count: count)
        }
    }

    func testPersonalPlaylistUsesEntryOrder() {
        for count in [0, 1, 3] {
            let entries = zip(["z", "m", "a"], urls.prefix(count)).map { entry($0.0, url: $0.1) }
            let playlist = PersonalPlaylist(id: "playlist", name: "Playlist", created: 0, entries: entries)
            check(EntityArtworkInput.personalPlaylist(playlist), count: count)
        }
    }

    func testMosaicMapsParsedURLsToOriginalCoversAndSources() {
        let entries = [
            entry("private", url: "https://Example.com:443/releases/..", isPrivate: true),
            entry("duplicate", url: "https://example.com/"),
            entry("public", url: urls[0])
        ]
        let playlist = PersonalPlaylist(id: "playlist", name: "Playlist", created: 0, entries: entries)
        let input = EntityArtworkInput.personalPlaylist(playlist)
        let privateCover = cover("https://Example.com:443/releases/..", source: .privateFeed)
        let publicCover = cover(urls[0])
        XCTAssertEqual(input.resolve(), .mosaic([privateCover, publicCover, publicCover, privateCover]))
    }

    private func check(_ input: EntityArtworkInput, count: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(input.ownImage, file: file, line: line)
        XCTAssertEqual(input.covers, urls.prefix(count).map(Optional.some), file: file, line: line)
        let expected: EntityCoverArtwork
        switch count {
        case 0: expected = .placeholder
        case 1: expected = .image(cover(urls[0]))
        default: expected = .mosaic([cover(urls[0]), cover(urls[1]), cover(urls[2]), cover(urls[0])])
        }
        XCTAssertEqual(input.resolve(), expected, file: file, line: line)
    }

    private func work(_ url: String, state: LinkState) -> PageWork {
        PageWork(isExplicit: false, feedGuid: url, title: "Release", titleIsFallback: false, imageUrl: url, newestItemAt: nil,
                 state: state, rowText: "", dot: .feed, hollow: false, target: .release(feedGuid: url, title: "Release"))
    }

    private func release(_ id: String, url: String) -> LibraryRelease {
        LibraryRelease(group: .music, feedGuid: id, title: "Release", artist: "Artist", typeWord: "Album",
                       artworkURL: URL(string: url), tracks: [])
    }

    private func entry(_ id: String, url: String, isPrivate: Bool = false) -> PersonalPlaylistEntry {
        let source = isPrivate ? #"{"privateFeed":{"_0":{"url":"https://example.com/private"}}}"# : nil
        let track = LibraryTrack(group: .music, feedGuid: isPrivate ? "private:feed" : "feed", trackGuid: id,
                                 title: "Track", artist: "Artist", releaseTitle: "Release", typeWord: "Album",
                                 artworkURL: URL(string: url), audioURL: URL(string: "https://example.com/audio")!,
                                 source: source)
        return PersonalPlaylistEntry(id: id, track: track)
    }

    private func cover(_ url: String, source: CoverSource = .index) -> Cover {
        Cover(url, source: source)!
    }
}
