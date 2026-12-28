import Foundation

public enum SpaceArchiveError: Error, Equatable, Sendable {
    case invalidFormat
    case unsupportedVersion(Int)
}

public enum SpaceArchive {
    public static let format = "spaces.library"
    public static let schemaVersion = 2

    public static func encode(_ graph: SpaceGraph, exportedAt: Date? = nil) throws -> Data {
        let spaces = graph.spaces.sorted { $0.id.uuidString < $1.id.uuidString }
        let paths = exportedAt.map { _ in
            Dictionary(uniqueKeysWithValues: spaces.map { space in
                (space.id.uuidString, graph.path(to: space.id).map(\.name))
            })
        }
        let document = Document(format: format, schemaVersion: schemaVersion, spaces: spaces,
                                exportedAt: exportedAt, locationPaths: paths)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(document)
    }

    public static func decode(_ data: Data) throws -> SpaceGraph {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let header = try decoder.decode(Header.self, from: data)
        guard header.format == format else { throw SpaceArchiveError.invalidFormat }
        guard (1...schemaVersion).contains(header.schemaVersion) else {
            throw SpaceArchiveError.unsupportedVersion(header.schemaVersion)
        }
        let document = try decoder.decode(Document.self, from: data)
        return try SpaceGraph(validating: document.spaces)
    }

    private struct Header: Decodable {
        let format: String
        let schemaVersion: Int
    }

    private struct Document: Codable {
        let format: String
        let schemaVersion: Int
        let spaces: [Space]
        let exportedAt: Date?
        let locationPaths: [String: [String]]?
    }
}

/// A single application instance owns writes to its library. Each write replaces the file atomically.
public struct LocalSpaceRepository: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public func load() throws -> SpaceGraph {
        do {
            return try SpaceArchive.decode(Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return SpaceGraph()
        }
    }

    public func save(_ graph: SpaceGraph) throws {
        let data = try SpaceArchive.encode(graph)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
