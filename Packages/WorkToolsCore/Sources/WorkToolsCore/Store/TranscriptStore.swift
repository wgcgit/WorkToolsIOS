import Foundation

public protocol TranscriptStore {
    func all() throws -> [Transcript]
    func save(_ transcript: Transcript) throws
    func delete(id: UUID) throws
    func clear() throws
}

public final class InMemoryTranscriptStore: TranscriptStore {
    private var items: [UUID: Transcript] = [:]

    public init() {}

    public func all() throws -> [Transcript] {
        items.values.sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ transcript: Transcript) throws {
        var t = transcript
        t.updatedAt = Date()
        items[t.id] = t
    }

    public func delete(id: UUID) throws {
        items.removeValue(forKey: id)
    }

    public func clear() throws {
        items.removeAll()
    }
}

public final class JSONFileTranscriptStore: TranscriptStore {
    private let url: URL
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public init(url: URL) {
        self.url = url
    }

    public func all() throws -> [Transcript] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try decoder.decode([Transcript].self, from: data)
            .sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ transcript: Transcript) throws {
        var items = try all()
        var t = transcript
        t.updatedAt = Date()
        if let idx = items.firstIndex(where: { $0.id == t.id }) {
            items[idx] = t
        } else {
            items.append(t)
        }
        try write(items)
    }

    public func delete(id: UUID) throws {
        try write(try all().filter { $0.id != id })
    }

    public func clear() throws {
        try write([])
    }

    private func write(_ items: [Transcript]) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try encoder.encode(items)
        try data.write(to: url, options: .atomic)
    }
}
