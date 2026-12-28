import Foundation

public enum SpaceKind: String, CaseIterable, Codable, Hashable, Sendable {
    case property, floor, room, zone, storage

    public func canContain(_ child: Self) -> Bool {
        switch self {
        case .property: return child != .property
        case .floor: return child == .room || child == .zone || child == .storage
        case .room, .zone: return child == .zone || child == .storage
        case .storage: return child == .storage
        }
    }
}

public struct Space: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let kind: SpaceKind
    public let parentID: UUID?
    public let purpose: String?
    public let contents: [String]
    public let notes: String?
    public let dimensions: SpaceDimensions?
    public let createdAt: Date
    public let updatedAt: Date

    init(id: UUID, draft: SpaceDraft, createdAt: Date, updatedAt: Date) {
        self.id = id
        name = draft.name
        kind = draft.kind
        parentID = draft.parentID
        purpose = draft.purpose
        contents = draft.contents
        notes = draft.notes
        dimensions = draft.dimensions
        self.createdAt = Date(timeIntervalSince1970: floor(createdAt.timeIntervalSince1970))
        self.updatedAt = Date(timeIntervalSince1970: floor(updatedAt.timeIntervalSince1970))
    }
}

public struct SpaceDraft: Equatable, Sendable {
    public var name: String
    public var kind: SpaceKind
    public var parentID: UUID?
    public var purpose: String?
    public var contents: [String]
    public var notes: String?
    public var dimensions: SpaceDimensions?

    public init(name: String = "", kind: SpaceKind, parentID: UUID? = nil,
                purpose: String? = nil, contents: [String] = [], notes: String? = nil,
                dimensions: SpaceDimensions? = nil) {
        self.name = name
        self.kind = kind
        self.parentID = parentID
        self.purpose = purpose
        self.contents = contents
        self.notes = notes
        self.dimensions = dimensions
    }

    public init(_ space: Space) {
        self.init(name: space.name, kind: space.kind, parentID: space.parentID,
                  purpose: space.purpose, contents: space.contents, notes: space.notes, dimensions: space.dimensions)
    }

    func normalized() -> Self {
        var copy = self
        copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.purpose = Self.nonEmpty(purpose)
        copy.notes = Self.nonEmpty(notes)
        if copy.dimensions?.isEmpty == true { copy.dimensions = nil }
        var seen: Set<String> = []
        copy.contents = contents.compactMap { Self.nonEmpty($0) }.filter { seen.insert($0).inserted }
        return copy
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
