#if os(iOS)
import Foundation
import Network
import RainbrookCore

@MainActor
final class AudioCachePlayback {
    static let shared = AudioCachePlayback()
    static let allowsExternalPlaybackForLocalItem = false

    let cache: AudioCache
    private let server: AudioCacheServerCore
    private var listener: NWListener?
    private var listenerID = UUID()
    private var port: NWEndpoint.Port?
    private var previousPort: NWEndpoint.Port?

    private init() {
        let folder = (FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory).appendingPathComponent("AudioCache", isDirectory: true)
        cache = AudioCache(folder: folder, transport: AudioRangeTransport())
        server = AudioCacheServerCore(cache: cache, secret: UUID().uuidString)
        cache.onFileChanged = { MoodbarRecords.standard.remove($0) }
        cache.onDirect = { reason in
            Task { @MainActor in PlaybackDiagnostics.record("Audio cache not used: \(reason)") }
        }
    }

    /// The listener has no port yet, so `itemURL` gives the source.
    var isStarting: Bool { listener != nil && port == nil }

    func start() {
        if listener == nil { listen(on: previousPort ?? .any) }
    }

    func restart() {
        stopListener()
        start()
    }

    func itemURL(for source: URL) -> URL {
        guard let port else {
            PlaybackDiagnostics.record("Audio cache not used: no local server")
            return source
        }
        guard let path = server.path(for: source) else { return source }
        return URL(string: "http://127.0.0.1:\(port.rawValue)\(path)") ?? source
    }

    private func listen(on requestedPort: NWEndpoint.Port) {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: requestedPort)
        guard let listener = try? NWListener(using: parameters) else {
            retryListener(afterFailureOn: requestedPort)
            return
        }
        self.listener = listener
        let id = listenerID
        let queue = cache.queue
        listener.newConnectionHandler = { [server] connection in
            AudioCacheSocket(connection: connection, server: server).start(on: queue)
        }
        listener.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                guard let self, self.listenerID == id else { return }
                switch state {
                case .ready:
                    self.port = self.listener?.port
                    self.previousPort = self.port
                case .failed:
                    let failedPort = self.port
                    self.stopListener()
                    if let failedPort {
                        self.listen(on: failedPort)
                    } else {
                        self.retryListener(afterFailureOn: requestedPort)
                    }
                default:
                    break
                }
            }
        }
        listener.start(queue: queue)
    }

    private func stopListener() {
        listenerID = UUID()
        port = nil
        listener?.cancel()
        listener = nil
    }

    private func retryListener(afterFailureOn requestedPort: NWEndpoint.Port) {
        if requestedPort != .any {
            listen(on: .any)
            return
        }
        let id = listenerID
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard let self, self.listenerID == id, self.listener == nil else { return }
            self.listen(on: .any)
        }
    }
}

private final class AudioCacheSocket: AudioCacheConnection, Sendable {
    private let connection: NWConnection
    private let server: AudioCacheServerCore

    init(connection: NWConnection, server: AudioCacheServerCore) {
        self.connection = connection
        self.server = server
    }

    func start(on queue: DispatchQueue) {
        server.opened(self)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .failed, .cancelled:
                self.server.closed(self)
                self.connection.cancel()
            default:
                break
            }
        }
        connection.start(queue: queue)
        receive()
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, complete, error in
            guard let self else { return }
            if let data { self.server.received(data, from: self) }
            if error != nil || complete {
                self.close(afterError: error != nil)
            } else {
                self.receive()
            }
        }
    }

    func send(_ data: Data, completion: @escaping @Sendable (Bool) -> Void) {
        connection.send(content: data, completion: .contentProcessed { completion($0 == nil) })
    }

    func close(afterError: Bool) {
        if afterError {
            connection.cancel()
        } else {
            connection.send(content: nil, contentContext: .finalMessage, isComplete: true,
                            completion: .contentProcessed { [connection] _ in connection.cancel() })
        }
    }
}

private final class AudioRangeTransport: AudioTransport {
    private let delegate: AudioRangeDelegate
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.timeoutIntervalForRequest = 30
        delegate = AudioRangeDelegate()
        let callbacks = OperationQueue()
        callbacks.maxConcurrentOperationCount = 1
        session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: callbacks)
    }

    func load(_ request: AudioLoadRequest, queue: DispatchQueue,
              receive: @escaping @Sendable (AudioLoadEvent) -> Void) -> any AudioLoadTask {
        var urlRequest = URLRequest(url: request.url, cachePolicy: .reloadIgnoringLocalCacheData)
        urlRequest.httpShouldHandleCookies = false
        urlRequest.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        let end = request.end.map(String.init) ?? ""
        urlRequest.setValue("bytes=\(request.start)-\(end)", forHTTPHeaderField: "Range")
        let task = session.dataTask(with: urlRequest)
        delegate.register(task) { event in queue.sync { receive(event) } }
        task.resume()
        return TaskHandle(task: task)
    }

    private struct TaskHandle: AudioLoadTask {
        let task: URLSessionDataTask
        func cancel() { task.cancel() }
    }
}

private final class AudioRangeDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private typealias Receiver = @Sendable (AudioLoadEvent) -> Void
    private let lock = NSLock()
    private var receivers: [Int: Receiver] = [:]

    func register(_ task: URLSessionTask, receive: @escaping @Sendable (AudioLoadEvent) -> Void) {
        lock.withLock { receivers[task.taskIdentifier] = receive }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        guard let url = request.url, AudioCache.accepts(url) else { completionHandler(nil); return }
        var redirected = request
        redirected.httpShouldHandleCookies = false
        redirected.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        redirected.setValue(task.originalRequest?.value(forHTTPHeaderField: "Range"), forHTTPHeaderField: "Range")
        completionHandler(redirected)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
        guard let response = response as? HTTPURLResponse else { completionHandler(.cancel); return }
        let receive = lock.withLock { receivers[dataTask.taskIdentifier] }
        receive?(.response(AudioLoadResponse(status: response.statusCode,
            contentRange: response.value(forHTTPHeaderField: "Content-Range"),
            contentType: response.value(forHTTPHeaderField: "Content-Type"),
            contentEncoding: response.value(forHTTPHeaderField: "Content-Encoding"),
            etag: response.value(forHTTPHeaderField: "ETag"),
            lastModified: response.value(forHTTPHeaderField: "Last-Modified"),
            contentLength: response.value(forHTTPHeaderField: "Content-Length"),
            acceptRanges: response.value(forHTTPHeaderField: "Accept-Ranges"))))
        // The cache cancels the task of an answer that it does not use.
        completionHandler(response.statusCode == 206 || response.statusCode == 200 ? .allow : .cancel)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let receive = lock.withLock { receivers[dataTask.taskIdentifier] }
        receive?(.data(data))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let receive = lock.withLock { receivers.removeValue(forKey: task.taskIdentifier) }
        if (error as? URLError)?.code == .appTransportSecurityRequiresSecureConnection {
            receive?(.response(AudioLoadResponse(status: 0)))
        }
        receive?(.end(failed: error != nil))
    }
}
#endif
