import Foundation

public enum SpaceGraphError: Error, Equatable, Sendable {
    case blankName
    case missingSpace
    case missingParent
    case invalidParent
    case invalidChild
    case cycle
    case duplicateID
}

public struct SpaceGraph: Equatable, Sendable {
    private var records: [UUID: Space] = [:]
    private var childIDs: [UUID?: Set<UUID>] = [:]

    public init() {}

    init(validating spaces: [Space]) throws {
        for space in spaces {
            guard records[space.id] == nil else { throw SpaceGraphError.duplicateID }
            guard !SpaceDraft(space).normalized().name.isEmpty else { throw SpaceGraphError.blankName }
            store(space)
        }
        for space in spaces {
            try validateParent(kind: space.kind, parentID: space.parentID)
        }
        var checked: Set<UUID> = []
        for space in spaces where !checked.contains(space.id) {
            var path: Set<UUID> = []
            var cursor: UUID? = space.id
            while let id = cursor, !checked.contains(id) {
                guard path.insert(id).inserted else { throw SpaceGraphError.cycle }
                cursor = records[id]?.parentID
            }
            checked.formUnion(path)
        }
    }

    public var spaces: [Space] { records.values.sorted(by: Self.nameOrder) }
    public var count: Int { records.count }
    public var properties: [Space] { children(of: nil) }

    public subscript(id: UUID) -> Space? { records[id] }

    public func children(of parentID: UUID?) -> [Space] {
        (childIDs[parentID] ?? []).compactMap { records[$0] }.sorted(by: Self.nameOrder)
    }

    public func path(to id: UUID) -> [Space] {
        var path: [Space] = []
        var current = records[id]
        while let space = current {
            path.append(space)
            current = space.parentID.flatMap { records[$0] }
        }
        return path.reversed()
    }

    public func descendantIDs(of id: UUID) -> Set<UUID> {
        var descendants: Set<UUID> = []
        var pending = Array(childIDs[id] ?? [])
        while let next = pending.popLast() {
            descendants.insert(next)
            pending.append(contentsOf: childIDs[next] ?? [])
        }
        return descendants
    }

    public func parentCandidates(for kind: SpaceKind, moving id: UUID? = nil) -> [Space] {
        var disallowed: Set<UUID> = []
        if let id {
            disallowed = descendantIDs(of: id)
            disallowed.insert(id)
        }
        return spaces.filter { $0.kind.canContain(kind) && !disallowed.contains($0.id) }
    }

    public func search(_ query: String) -> [Space] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return [] }
        return spaces.filter { space in
            let searchable = path(to: space.id).map(\.name) + space.contents + [space.purpose, space.notes].compactMap { $0 }
            return terms.allSatisfy { term in
                searchable.contains { $0.localizedStandardContains(term) }
            }
        }
    }

    @discardableResult
    public mutating func insert(_ draft: SpaceDraft, at date: Date = .now) throws -> Space {
        let id = UUID()
        let draft = try checked(draft, id: id)
        let space = Space(id: id, draft: draft, createdAt: date, updatedAt: date)
        store(space)
        return space
    }

    @discardableResult
    public mutating func update(_ id: UUID, with draft: SpaceDraft, at date: Date = .now) throws -> Space {
        guard let previous = records[id] else { throw SpaceGraphError.missingSpace }
        let draft = try checked(draft, id: id)
        guard SpaceDraft(previous) != draft else { return previous }
        let space = Space(id: id, draft: draft, createdAt: previous.createdAt, updatedAt: date)
        if previous.parentID != space.parentID { detach(previous) }
        store(space)
        return space
    }

    public mutating func remove(_ id: UUID) throws {
        guard let space = records[id] else { throw SpaceGraphError.missingSpace }
        let subtree = descendantIDs(of: id).union([id])
        detach(space)
        for removedID in subtree {
            records.removeValue(forKey: removedID)
            childIDs.removeValue(forKey: removedID)
        }
    }

    private mutating func store(_ space: Space) {
        records[space.id] = space
        childIDs[space.parentID, default: []].insert(space.id)
    }

    private mutating func detach(_ space: Space) {
        childIDs[space.parentID]?.remove(space.id)
        if childIDs[space.parentID]?.isEmpty == true { childIDs.removeValue(forKey: space.parentID) }
    }

    private func checked(_ input: SpaceDraft, id: UUID) throws -> SpaceDraft {
        let draft = input.normalized()
        guard !draft.name.isEmpty else { throw SpaceGraphError.blankName }
        try validateParent(kind: draft.kind, parentID: draft.parentID)
        if let parentID = draft.parentID, path(to: parentID).contains(where: { $0.id == id }) {
            throw SpaceGraphError.cycle
        }
        guard children(of: id).allSatisfy({ draft.kind.canContain($0.kind) }) else {
            throw SpaceGraphError.invalidChild
        }
        return draft
    }

    private func validateParent(kind: SpaceKind, parentID: UUID?) throws {
        if kind == .property {
            guard parentID == nil else { throw SpaceGraphError.invalidParent }
        } else {
            guard let parentID, let parent = records[parentID] else { throw SpaceGraphError.missingParent }
            guard parent.kind.canContain(kind) else { throw SpaceGraphError.invalidParent }
        }
    }

    private static func nameOrder(_ first: Space, _ second: Space) -> Bool {
        let comparison = first.name.localizedStandardCompare(second.name)
        if comparison == .orderedSame { return first.id.uuidString < second.id.uuidString }
        return comparison == .orderedAscending
    }
}
