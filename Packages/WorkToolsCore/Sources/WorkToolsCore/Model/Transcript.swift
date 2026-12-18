import Foundation

public struct Transcript: Codable, Identifiable, Equatable {
    public var id: UUID
    public var title: String
    public var sourceName: String
    public var sourceDuration: TimeInterval
    public var text: String
    public var issues: [TermIssue]
    public var segments: [String]
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        sourceName: String,
        sourceDuration: TimeInterval,
        text: String,
        issues: [TermIssue] = [],
        segments: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.sourceName = sourceName
        self.sourceDuration = sourceDuration
        self.text = text
        self.issues = issues
        self.segments = segments
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
