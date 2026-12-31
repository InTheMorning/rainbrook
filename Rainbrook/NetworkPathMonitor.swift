#if os(iOS)
import Foundation
import Network
import Observation
import RainbrookCore

/// Watches the network path with `NWPathMonitor`.
/// ADR 0008 §Transport: a path change starts a reconnect at once.
final class NetworkPathMonitor: Sendable {
    init() {}

    /// Gives a NetworkPathSummary for each path update. Cancel the consumer task to stop the monitor.
    ///
    /// The monitor starts on a private serial queue. Its `pathUpdateHandler` captures
    /// only the stream's continuation, and holds no other mutable state. The stream's
    /// `onTermination` cancels the monitor.
    func summaries() -> AsyncStream<NetworkPathSummary> {
        let (stream, continuation) = AsyncStream<NetworkPathSummary>.makeStream()
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { path in
            continuation.yield(
                NetworkPathSummary(
                    isSatisfied: path.status == .satisfied,
                    interfaces: path.availableInterfaces.map(\.name),
                    isConstrained: path.isConstrained,
                    isExpensive: path.isExpensive
                )
            )
        }
        continuation.onTermination = { _ in
            monitor.cancel()
        }
        monitor.start(queue: DispatchQueue(label: "org.musicindex.rainbrook.network-path-monitor"))
        return stream
    }
}

/// The network path for the early load of covers (ADR 0049 item 32).
@MainActor
@Observable
final class CoverNetworkPath {
    static let shared = CoverNetworkPath()

    private(set) var isConstrained: Bool?

    private init() {
        Task {
            for await path in NetworkPathMonitor().summaries() {
                isConstrained = path.isConstrained
            }
        }
    }
}
#endif
