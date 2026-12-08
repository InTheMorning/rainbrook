import Foundation
import MusicIndexFFI

/// ADR 0042 §Open Points: the node gives the search capabilities.
public struct NodeCapabilities: Decodable, Sendable {
    public let capabilities: [String]
    public let includeParams: IncludeParams?

    public struct IncludeParams: Decodable, Sendable {
        public let feedList: [String]?
        enum CodingKeys: String, CodingKey { case feedList = "feed_list" }
    }

    enum CodingKeys: String, CodingKey { case capabilities, includeParams = "include_params" }
    public var linkFacts: Bool { includeParams?.feedList?.contains("link_facts") == true }

    public var playlistLinks: Bool { capabilities.contains("playlist_links") }

    public static func read(client: MusicIndexClient, now: Double) async -> SearchListOptions {
        let response: NodeCapabilities? = try? await client.document(.nodeCapabilities, now: now)
        let names = Set(response?.capabilities ?? [])
        return SearchListOptions(plan: SearchPlanOptions(
            sendExclusionsOnly: names.contains("search_exclusion_only"),
            searchMedium: names.contains("search_medium"),
            searchRoleFilter: names.contains("search_role_filter")
        ), playlistLinks: response?.playlistLinks ?? false)
    }
}
