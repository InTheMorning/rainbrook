import Foundation
import MusicIndexFFI

func libraryFixture(releases: [LibraryRelease] = [], singleTracks: [LibraryTrack] = [], follows: [Follow] = []) -> LibraryView {
    let model = MusicIndexFFI.LibraryModel()
    for release in releases { _ = try! model.update(event: .addRelease(release: release)) }
    for track in singleTracks { _ = try! model.update(event: .addTrack(track: track)) }
    for follow in follows { _ = try! model.update(event: .follow(follow: follow)) }
    return model.view()
}
