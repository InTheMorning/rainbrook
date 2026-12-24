import Foundation
import MusicIndexFFI

func libraryFixture(releases: [LibraryRelease] = [], singleTracks: [LibraryTrack] = [], follows: [Follow] = []) -> LibraryView {
    let model = MusicIndexFFI.LibraryModel()
    for release in releases { _ = try! model.update(event: .addRelease(release: release)) }
    for track in singleTracks { _ = try! model.update(event: .addTrack(track: track)) }
    for follow in follows { _ = try! model.update(event: .follow(follow: follow)) }
    return model.view(language: "en")
}

/// musicindex ADR 0150 R-SOURCEORDER-3 item 4: a stored record with no candidates reads with one candidate with no
/// type from its audio URL, and the crate writes that candidate. This gives the stored JSON that the crate writes for
/// an earlier file. A download job also gets `source` 0.
func addingStoredCandidates(_ value: Any) -> Any {
    if let array = value as? [Any] { return array.map(addingStoredCandidates) as NSArray }
    guard let dictionary = value as? [String: Any] else { return value }
    var result = dictionary.mapValues(addingStoredCandidates)
    if let url = dictionary["audioURL"] as? String, dictionary["candidates"] == nil {
        result["candidates"] = [["kind": "enclosure", "mimeType": NSNull(), "sources": [url]]] as NSArray
    }
    if let job = dictionary["job"] as? [String: Any], job["source"] == nil, var stored = result["job"] as? [String: Any] {
        stored["source"] = 0
        result["job"] = stored as NSDictionary
    }
    return result as NSDictionary
}
