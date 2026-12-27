import Foundation
import SpacesCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class SpaceLibrary: ObservableObject {
    @Published private(set) var graph: SpaceGraph?
    @Published private(set) var loadError: String?
    private let repository: LocalSpaceRepository

    init() {
        let url = URL.applicationSupportDirectory.appending(path: "Spaces", directoryHint: .isDirectory)
            .appending(path: "library.json", directoryHint: .notDirectory)
        repository = LocalSpaceRepository(url: url)
        reload()
    }

    func reload() {
        do {
            graph = try repository.load()
            loadError = nil
        } catch {
            graph = nil
            loadError = Self.message(for: error, fallback: "The local library is unavailable. Your existing file has been kept.")
        }
    }

    func save(_ draft: SpaceDraft, editing id: UUID?) throws -> Space {
        try mutate { graph in
            if let id { return try graph.update(id, with: draft) }
            return try graph.insert(draft)
        }
    }

    func remove(_ id: UUID) throws {
        try mutate { try $0.remove(id) }
    }

    func makeExport() throws -> LibraryExport {
        guard let graph else { throw LibraryError.unavailable }
        return try LibraryExport(data: SpaceArchive.encode(graph, exportedAt: .now))
    }

    private func mutate<Result>(_ edit: (inout SpaceGraph) throws -> Result) throws -> Result {
        guard let graph else { throw LibraryError.unavailable }
        var candidate = graph
        let result = try edit(&candidate)
        if candidate != graph {
            try repository.save(candidate)
            self.graph = candidate
        }
        return result
    }

    nonisolated static func message(for error: Error, fallback: LocalizedStringResource) -> String {
        switch error {
        case SpaceGraphError.blankName: return String(localized: "Enter a name for this space.")
        case SpaceGraphError.missingSpace: return String(localized: "This space is no longer in the library.")
        case SpaceGraphError.missingParent: return String(localized: "Choose a parent space.")
        case SpaceGraphError.invalidParent: return String(localized: "This type of space cannot go inside the selected parent.")
        case SpaceGraphError.invalidChild: return String(localized: "Move the spaces inside this one before changing its type.")
        case SpaceGraphError.cycle: return String(localized: "A space cannot be moved inside itself or a space it contains.")
        case SpaceArchiveError.unsupportedVersion(let version):
            return String(localized: "This library uses format version \(version). Open it with a compatible version of Spaces.")
        default: return String(localized: fallback)
        }
    }

    private enum LibraryError: Error { case unavailable }
}

struct LibraryExport: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
