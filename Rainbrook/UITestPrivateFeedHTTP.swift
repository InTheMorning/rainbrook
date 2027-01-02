#if os(iOS) && DEBUG
import UIKit
import RainbrookCore

/// The answer for the private feed of the UI test data, with the launch argument
/// `UITestLaunchData.privateFeedUpdateArgument`.
/// The feed then has only a new track, so a refresh removes each earlier track. The app refreshes the feed one time,
/// when the Library opens. Thus the answer waits until the test puts the app in the background.
struct UITestPrivateFeedHTTP: PrivateFeedHTTP {
    func get(_ url: URL, headers: [String: String]) async throws -> PrivateFeedHTTPResponse {
        let background = NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification)
        for await _ in background { break }
        return PrivateFeedHTTPResponse(status: 200, body: Data(Self.feed.utf8))
    }

    private static let feed = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:podcast="https://podcastindex.org/namespace/1.0"><channel>
        <title>Private Test Release</title><podcast:medium>music</podcast:medium>
        <item><title>New Private Track</title><guid>new-private-track</guid>
        <enclosure url="https://private.invalid/new-track.mp3" type="audio/mpeg" length="1"/></item>
        </channel></rss>
        """
}
#endif
