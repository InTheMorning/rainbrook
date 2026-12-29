import Foundation

struct AudioCacheFiles {
    struct Index: Codable {
        let address: String
        let length: Int
        let segmentSize: Int
        var contentType: String?
        var etag: String?
        var lastModified: String?
        var loaded: [Range<Int>] = []
        var playedAt: Date
        var removeAfterUse: Bool? = nil
    }

    let folder: URL
    let segmentSize: Int
    private let manager = FileManager.default

    func indexes() -> [Index] {
        let folders = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return folders.compactMap { entry in
            guard let data = try? Data(contentsOf: entry.appendingPathComponent("entry.json")),
                  var index = try? JSONDecoder().decode(Index.self, from: data),
                  let url = URL(string: index.address), AudioCache.accepts(url),
                  entry.lastPathComponent == CoverDiskCache.key(url),
                  index.length > 0, index.segmentSize == segmentSize,
                  index.loaded.allSatisfy({ $0.lowerBound >= 0 && $0.upperBound <= index.length }) else {
                return nil
            }
            index.loaded = existingBytes(url, in: index.loaded)
            return index
        }
    }

    func existingBytes(_ url: URL, in ranges: [Range<Int>]) -> [Range<Int>] {
        var sizes: [Int: Int] = [:]
        var present = IndexSet()
        for range in ranges {
            var offset = range.lowerBound
            while offset < range.upperBound {
                let number = offset / segmentSize
                let base = number * segmentSize
                let end = offset + min(segmentSize - (offset - base), range.upperBound - offset)
                let size = sizes[number] ?? segmentLength(url, number: number)
                sizes[number] = size
                let available = base + min(size, end - base)
                if available > offset { present.insert(integersIn: offset..<available) }
                offset = end
            }
        }
        return Array(present.rangeView)
    }

    func save(_ index: Index, for url: URL) throws {
        let directory = entryFolder(url)
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("entry.json")
        #if canImport(Darwin)
        try JSONEncoder().encode(index).write(to: file, options: [
            .atomic, .completeFileProtectionUntilFirstUserAuthentication
        ])
        #else
        try JSONEncoder().encode(index).write(to: file, options: .atomic)
        #endif
    }

    func write(_ data: Data, to url: URL, at offset: Int) throws {
        try manager.createDirectory(at: entryFolder(url), withIntermediateDirectories: true)
        let file = segmentURL(url, number: offset / segmentSize)
        if !manager.fileExists(atPath: file.path) {
            #if canImport(Darwin)
            let attributes: [FileAttributeKey: Any] = [
                .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
            ]
            #else
            let attributes: [FileAttributeKey: Any] = [:]
            #endif
            guard manager.createFile(atPath: file.path, contents: nil, attributes: attributes) else {
                throw CocoaError(.fileWriteUnknown)
            }
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(offset % segmentSize))
        try handle.write(contentsOf: data)
    }

    func read(_ url: URL, range: Range<Int>) throws -> Data {
        let handle = try FileHandle(forReadingFrom: segmentURL(url, number: range.lowerBound / segmentSize))
        defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(range.lowerBound % segmentSize))
        guard let data = try handle.read(upToCount: range.count), data.count == range.count else {
            throw CocoaError(.fileReadUnknown)
        }
        return data
    }

    func removeSegment(_ url: URL, number: Int) throws {
        let file = segmentURL(url, number: number)
        if manager.fileExists(atPath: file.path) { try manager.removeItem(at: file) }
    }

    func remove(_ url: URL) throws {
        let directory = entryFolder(url)
        if manager.fileExists(atPath: directory.path) { try manager.removeItem(at: directory) }
    }

    private func segmentLength(_ url: URL, number: Int) -> Int {
        let attributes = try? manager.attributesOfItem(atPath: segmentURL(url, number: number).path)
        guard attributes?[.type] as? FileAttributeType == .typeRegular else { return 0 }
        return attributes?[.size] as? Int ?? 0
    }

    private func entryFolder(_ url: URL) -> URL {
        folder.appendingPathComponent(CoverDiskCache.key(url), isDirectory: true)
    }

    private func segmentURL(_ url: URL, number: Int) -> URL {
        entryFolder(url).appendingPathComponent("\(number).segment")
    }
}
