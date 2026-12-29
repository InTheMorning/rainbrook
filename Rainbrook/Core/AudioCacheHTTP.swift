import Dispatch
import Foundation

public protocol AudioCacheConnection: AnyObject {
    /// Calls `completion` on the cache queue.
    func send(_ data: Data, completion: @escaping @Sendable (Bool) -> Void)
    func close(afterError: Bool)
}

func audioByteNumber(_ text: Substring) -> Int? {
    guard !text.isEmpty, text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
    return Int(text)
}

enum AudioCacheByteRange {
    case whole
    case from(Int, through: Int?)
    case suffix(Int)
    case invalid

    init(_ header: String) {
        let value = header.trimmingCharacters(in: .whitespaces)
        self = .invalid
        guard value.lowercased().hasPrefix("bytes=") else { return }
        let bounds = value.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard bounds.count == 2 else { return }
        if bounds[0].isEmpty {
            if let count = audioByteNumber(bounds[1]), count > 0 { self = .suffix(count) }
        } else if let start = audioByteNumber(bounds[0]) {
            if bounds[1].isEmpty {
                self = .from(start, through: nil)
            } else if let end = audioByteNumber(bounds[1]), end >= start {
                self = .from(start, through: end)
            }
        }
    }

    func resolve(_ length: Int) -> Range<Int>? {
        switch self {
        case .whole: return 0..<length
        case .from(let start, let last):
            guard start < length else { return nil }
            return start..<(min(last ?? length - 1, length - 1) + 1)
        case .suffix(let count): return (length - min(count, length))..<length
        case .invalid: return nil
        }
    }

    var isPartial: Bool {
        if case .whole = self { return false }
        return true
    }
}

public final class AudioCacheServerCore: @unchecked Sendable {
    private struct Request {
        let url: URL
        let generation: UInt64
        let headOnly: Bool
        let range: AudioCacheByteRange
    }

    private final class Exchange {
        let id: UInt64
        let connection: any AudioCacheConnection
        var header = Data()
        var request: Request?
        var watch: UInt64?
        var offset: Int?
        var sentHeader = false
        var sending = false
        var finishing = false
        var servicePending = false

        init(id: UInt64, connection: any AudioCacheConnection) {
            self.id = id
            self.connection = connection
        }
    }

    private let cache: AudioCache
    private let secret: String
    private var routes: [String: URL] = [:]
    private var exchanges: [ObjectIdentifier: Exchange] = [:]
    private var lastID: UInt64 = 0
    private static let headerLimit = 16 << 10
    private static let headerEnd = Data([13, 10, 13, 10])

    public init(cache: AudioCache, secret: String) {
        self.cache = cache
        self.secret = Self.pathComponent(secret)
    }

    public func path(for url: URL) -> String? {
        cache.onQueue {
            guard AudioCache.accepts(url), let generation = cache.routeGeneration(for: url) else { return nil }
            let key = CoverDiskCache.key(url)
            routes[key] = url
            return path(url, key: key, generation: generation)
        }
    }

    public func opened(_ connection: any AudioCacheConnection) {
        dispatchPrecondition(condition: .onQueue(cache.queue))
        let key = ObjectIdentifier(connection)
        guard exchanges[key] == nil else { return }
        lastID += 1
        exchanges[key] = Exchange(id: lastID, connection: connection)
    }

    public func received(_ data: Data, from connection: any AudioCacheConnection) {
        dispatchPrecondition(condition: .onQueue(cache.queue))
        let key = ObjectIdentifier(connection)
        guard let exchange = exchanges[key], exchange.request == nil, !exchange.sending else { return }
        exchange.header.append(data.prefix(Self.headerLimit + 1 - exchange.header.count))
        if let end = exchange.header.range(of: Self.headerEnd), end.upperBound <= Self.headerLimit {
            let header = exchange.header.prefix(upTo: end.lowerBound)
            exchange.header = Data()
            parse(header, key: key, exchange: exchange)
        } else if exchange.header.count > Self.headerLimit {
            finish(key, error: true)
        }
    }

    public func closed(_ connection: any AudioCacheConnection) {
        dispatchPrecondition(condition: .onQueue(cache.queue))
        removeExchange(ObjectIdentifier(connection))
    }

    private static func pathComponent(_ text: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }

    private func path(_ url: URL, key: String, generation: UInt64) -> String {
        let ext = url.pathExtension
        let name = ext.isEmpty ? "audio" : "audio." + Self.pathComponent(ext)
        return "/\(secret)/\(key)/\(generation)/\(name)"
    }

    private func parse(_ header: Data, key: ObjectIdentifier, exchange: Exchange) {
        guard let text = String(data: header, encoding: .utf8) else {
            reply(key, exchange, "400 Bad Request")
            return
        }
        let lines = text.components(separatedBy: "\r\n")
        let first = lines[0].split(separator: " ")
        guard first.count == 3, first[2] == "HTTP/1.1" || first[2] == "HTTP/1.0" else {
            reply(key, exchange, "400 Bad Request")
            return
        }
        let parts = first[1].split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 5, parts[1] == secret, let url = routes[String(parts[2])],
              let state = cache.responseState(for: url),
              first[1] == path(url, key: String(parts[2]), generation: state.generation) else {
            reply(key, exchange, "404 Not Found")
            return
        }
        guard first[0] == "GET" || first[0] == "HEAD" else {
            reply(key, exchange, "405 Method Not Allowed", fields: "Allow: GET, HEAD\r\n")
            return
        }
        var range = AudioCacheByteRange.whole
        for line in lines.dropFirst() {
            let pair = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            if pair.count == 2 && pair[0].lowercased() == "range" {
                range = range.isPartial ? .invalid : AudioCacheByteRange(String(pair[1]))
            }
        }
        let headOnly = first[0] == "HEAD"
        exchange.request = Request(url: url, generation: state.generation, headOnly: headOnly, range: range)
        let id = exchange.id
        exchange.watch = cache.watch(url, range: headOnly ? nil : range) { [weak self] in
            self?.scheduleService(key, id: id)
        }
        serve(key, exchange)
    }

    private func scheduleService(_ key: ObjectIdentifier, id: UInt64) {
        guard let exchange = exchanges[key], exchange.id == id, !exchange.servicePending else { return }
        exchange.servicePending = true
        cache.queue.async { [weak self] in
            guard let self, let exchange = self.exchanges[key], exchange.id == id else { return }
            exchange.servicePending = false
            self.serve(key, exchange)
        }
    }

    private func serve(_ key: ObjectIdentifier, _ exchange: Exchange) {
        guard let request = exchange.request else { return }
        guard let state = cache.responseState(for: request.url), state.generation == request.generation else {
            finish(key, error: true)
            return
        }
        guard !exchange.finishing else { return }
        if state.direct {
            if exchange.sentHeader {
                finish(key, error: true)
            } else {
                reply(key, exchange, "307 Temporary Redirect", fields: "Location: \(request.url.absoluteString)\r\n")
            }
            return
        }
        guard !exchange.sending, let length = state.length else { return }
        let contentType = "Content-Type: \(state.type ?? "application/octet-stream")\r\n"
        guard let range = request.range.resolve(length) else {
            reply(key, exchange, "416 Range Not Satisfiable",
                  fields: contentType + "Content-Range: bytes */\(length)\r\n")
            return
        }
        let offset = exchange.offset ?? range.lowerBound
        let count = min(cache.available(request.url, from: offset), range.upperBound - offset, 65536)
        if !exchange.sentHeader {
            if !request.headOnly && count == 0 { return }
            let status = request.range.isPartial ? "206 Partial Content" : "200 OK"
            var fields = contentType
            if request.range.isPartial {
                fields += "Content-Range: bytes \(offset)-\(range.upperBound - 1)/\(length)\r\n"
            }
            reply(key, exchange, status, length: range.count, fields: fields, final: request.headOnly)
        } else if offset == range.upperBound {
            finish(key, error: false)
        } else if count > 0, let bytes = try? cache.read(request.url, generation: request.generation,
                                                         range: offset..<(offset + count)) {
            send(bytes, key, exchange, nextOffset: offset + count, final: false)
        }
    }

    private func reply(_ key: ObjectIdentifier, _ exchange: Exchange, _ status: String,
                       length: Int = 0, fields: String = "", final: Bool = true) {
        let header = "HTTP/1.1 \(status)\r\n\(fields)Accept-Ranges: bytes\r\n" +
            "Content-Length: \(length)\r\nConnection: close\r\n\r\n"
        exchange.sentHeader = true
        send(Data(header.utf8), key, exchange, nextOffset: nil, final: final)
    }

    private func send(_ data: Data, _ key: ObjectIdentifier, _ exchange: Exchange, nextOffset: Int?, final: Bool) {
        exchange.sending = true
        exchange.finishing = final
        let id = exchange.id
        exchange.connection.send(data) { [weak self] success in
            self?.cache.queue.async { [weak self] in
                guard let self, let exchange = self.exchanges[key], exchange.id == id else { return }
                if final || !success {
                    self.finish(key, error: !success)
                    return
                }
                exchange.sending = false
                if let nextOffset, let request = exchange.request, let watch = exchange.watch {
                    exchange.offset = nextOffset
                    self.cache.advance(request.url, watch: watch, to: nextOffset)
                }
                self.serve(key, exchange)
            }
        }
    }

    private func finish(_ key: ObjectIdentifier, error: Bool) {
        removeExchange(key)?.connection.close(afterError: error)
    }

    @discardableResult
    private func removeExchange(_ key: ObjectIdentifier) -> Exchange? {
        let exchange = exchanges.removeValue(forKey: key)
        if let exchange, let request = exchange.request, let watch = exchange.watch {
            cache.unwatch(request.url, id: watch)
        }
        return exchange
    }
}
