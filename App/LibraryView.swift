import SpacesCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct LibraryView: View {
    @ObservedObject var library: SpaceLibrary
    @Environment(\.locale) private var locale
    @State private var selection: Destination? = .overview
    @State private var compactColumn: NavigationSplitViewColumn = .detail
    @State private var query = ""
    @State private var editor: EditorRequest?
    @State private var deletion: Space?
    @State private var pendingExport: LibraryExport?
    @State private var showingExporter = false
    @State private var actionError: String?

    var body: some View {
        Group {
            if let graph = library.graph {
                navigation(graph)
            } else {
                ContentUnavailableView {
                    Label("Library Unavailable", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text(library.loadError ?? String(localized: "The local library is unavailable."))
                } actions: {
                    Button("Try Again") { library.reload() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .sheet(item: $editor) { request in
            if let graph = library.graph {
                SpaceEditor(request: request, graph: graph, locale: locale) { draft in
                    let saved = try library.save(draft, editing: request.spaceID)
                    query = ""
                    select(saved.id)
                }
            }
        }
        .confirmationDialog("Delete this space?", isPresented: deletionPresented, titleVisibility: .visible,
                            presenting: deletion) { space in
            Button("Delete Space", role: .destructive) { remove(space) }
            Button("Cancel", role: .cancel) {}
        } message: { space in
            if let graph = library.graph, !graph.children(of: space.id).isEmpty {
                Text("“\(space.name)” and every space inside it will be permanently deleted.")
            } else {
                Text("“\(space.name)” will be permanently deleted.")
            }
        }
        .fileExporter(isPresented: $showingExporter, document: pendingExport, contentTypes: [.json],
                      defaultFilename: String(localized: "Spaces Library"), onCompletion: { result in
            pendingExport = nil
            if case .failure(let error) = result {
                if (error as? CocoaError)?.code != .userCancelled {
                    actionError = String(localized: "The library could not be exported to that location.")
                }
            }
        }, onCancellation: { pendingExport = nil })
        .alert("Action Couldn’t Be Completed", isPresented: errorPresented, presenting: actionError) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private func navigation(_ graph: SpaceGraph) -> some View {
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            sidebar(graph)
                .navigationTitle("Spaces")
                .navigationSplitViewColumnWidth(min: 210, ideal: 260, max: 360)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button { editor = .newProperty() } label: { Label("Add Property", systemImage: "plus") }
                            .help("Add Property")
                    }
                }
        } detail: {
            if case .space(let id) = selection, let space = graph[id] {
                SpaceDetailPage(space: space, graph: graph, open: select,
                                add: { editor = .newChild(of: space) })
                    .navigationTitle(space.name)
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Menu {
                                Button { editor = .edit(space) } label: { Label("Edit Space", systemImage: "pencil") }
                                Button { editor = .newChild(of: space) } label: { Label("Add Space", systemImage: "plus") }
                                Divider()
                                Button(role: .destructive) { deletion = space } label: {
                                    Label("Delete Space", systemImage: "trash")
                                }
                            } label: { Label("Space Actions", systemImage: "ellipsis.circle") }
                        }
                    }
            } else {
                OverviewPage(graph: graph, open: select, add: { editor = .newProperty() })
                    .navigationTitle("Overview")
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Button(action: export) { Label("Export Library…", systemImage: "square.and.arrow.up") }
                                .disabled(graph.count == 0)
                                .help("Export Library…")
                        }
                    }
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private func sidebar(_ graph: SpaceGraph) -> some View {
        List(selection: $selection) {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                NavigationLink(value: Destination.overview) { Label("Overview", systemImage: "square.grid.2x2") }
                if !graph.properties.isEmpty {
                    Section("Properties") {
                        OutlineGroup(graph.properties.map { SpaceBranch(space: $0, graph: graph) }, children: \.children) { branch in
                            NavigationLink(value: Destination.space(branch.id)) {
                                Label { Text(branch.space.name) } icon: { Image(systemName: branch.space.kind.symbol) }
                            }
                        }
                    }
                }
            } else {
                let matches = graph.search(query)
                if matches.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    Section("Search Results") {
                        ForEach(matches) { space in
                            NavigationLink(value: Destination.space(space.id)) {
                                Label {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(space.name)
                                        let parentPath = graph.path(to: space.id).dropLast().map(\.name).joined(separator: " › ")
                                        if !parentPath.isEmpty {
                                            Text(parentPath).font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                } icon: { Image(systemName: space.kind.symbol) }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $query, prompt: "Search spaces and contents")
    }

    private func select(_ id: UUID) {
        selection = .space(id)
        compactColumn = .detail
    }

    private func remove(_ space: Space) {
        do {
            try library.remove(space.id)
            selection = space.parentID.map(Destination.space) ?? .overview
        } catch {
            actionError = SpaceLibrary.message(for: error, fallback: "The space could not be deleted. Your library is unchanged.")
        }
    }

    private func export() {
        do {
            pendingExport = try library.makeExport()
            showingExporter = true
        } catch {
            actionError = SpaceLibrary.message(for: error, fallback: "The export could not be prepared.")
        }
    }

    private var deletionPresented: Binding<Bool> {
        Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } })
    }

    private var errorPresented: Binding<Bool> {
        Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })
    }

    private enum Destination: Hashable { case overview, space(UUID) }

    private struct SpaceBranch: Identifiable {
        let space: Space
        let children: [SpaceBranch]?
        var id: UUID { space.id }

        init(space: Space, graph: SpaceGraph) {
            self.space = space
            let descendants = graph.children(of: space.id).map { SpaceBranch(space: $0, graph: graph) }
            children = descendants.isEmpty ? nil : descendants
        }
    }
}
