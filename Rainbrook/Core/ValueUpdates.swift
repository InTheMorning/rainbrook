import Foundation

/// Keeps a value and gives each change of it to all subscribers.
@MainActor
public final class ValueUpdates<Value: Equatable & Sendable> {
    public private(set) var value: Value
    private var subscribers: [UUID: AsyncStream<Value>.Continuation] = [:]
    private var isFinished = false

    public init(_ value: Value) { self.value = value }

    isolated deinit {
        for subscriber in subscribers.values { subscriber.finish() }
    }

    /// An equal value gives no change.
    public func send(_ next: Value) {
        guard next != value else { return }
        value = next
        for subscriber in subscribers.values { subscriber.yield(next) }
    }

    /// Gives the current value and the stream of its changes.
    public func subscription() -> (Value, AsyncStream<Value>) {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self)
        if isFinished {
            continuation.finish()
            return (value, stream)
        }
        subscribers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor [weak self] in self?.subscribers[id] = nil }
        }
        return (value, stream)
    }

    /// Gives the current value and then each change in one stream.
    public func values() -> AsyncStream<Value> {
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self)
        continuation.yield(value)
        if isFinished {
            continuation.finish()
            return stream
        }
        let id = UUID()
        subscribers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor [weak self] in self?.subscribers[id] = nil }
        }
        return stream
    }

    /// Ends each stream. A later subscription ends at once.
    public func finish() {
        isFinished = true
        for subscriber in subscribers.values { subscriber.finish() }
        subscribers.removeAll()
    }

    /// Waits until the value meets the condition. A change that a later change replaces also counts. A cancelled task
    /// stops the wait.
    public func wait(until condition: (Value) -> Bool) async {
        let (value, changes) = subscription()
        if condition(value) { return }
        for await next in changes where condition(next) { return }
    }
}
