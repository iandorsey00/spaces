import SpacesCore
import SwiftUI

struct EditorRequest: Identifiable {
    enum Mode { case newProperty, newChild(Space), edit(Space) }

    let id = UUID()
    let mode: Mode

    static func newProperty() -> Self { Self(mode: .newProperty) }
    static func newChild(of parent: Space) -> Self { Self(mode: .newChild(parent)) }
    static func edit(_ space: Space) -> Self { Self(mode: .edit(space)) }

    var spaceID: UUID? {
        if case .edit(let space) = mode { return space.id }
        return nil
    }

    var title: LocalizedStringKey {
        switch mode {
        case .newProperty: "New Property"
        case .newChild: "New Space"
        case .edit: "Edit Space"
        }
    }

    var draft: SpaceDraft {
        switch mode {
        case .newProperty: SpaceDraft(kind: .property)
        case .newChild(let parent):
            SpaceDraft(kind: parent.kind.canContain(.room) ? .room : .storage, parentID: parent.id)
        case .edit(let space): SpaceDraft(space)
        }
    }
}

struct SpaceEditor: View {
    let request: EditorRequest
    let graph: SpaceGraph
    let save: (SpaceDraft) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SpaceDraft
    @State private var categoryText: String
    @State private var errorMessage: String?

    init(request: EditorRequest, graph: SpaceGraph, save: @escaping (SpaceDraft) throws -> Void) {
        self.request = request
        self.graph = graph
        self.save = save
        _draft = State(initialValue: request.draft)
        _categoryText = State(initialValue: request.draft.contents.joined(separator: "\n"))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Space") {
                    TextField("Name", text: $draft.name)
                    if availableKinds.count > 1 {
                        Picker("Type", selection: $draft.kind) {
                            ForEach(availableKinds, id: \.self) { kind in Text(kind.title).tag(kind) }
                        }
                    } else {
                        LabeledContent("Type") { Text(draft.kind.title) }
                    }
                    if case .newChild(let parent) = request.mode {
                        LabeledContent("Parent Space", value: parent.name)
                    } else if request.spaceID != nil, draft.kind != .property {
                        Picker("Parent Space", selection: $draft.parentID) {
                            if draft.parentID == nil { Text("Choose a space").tag(UUID?.none) }
                            ForEach(graph.parentCandidates(for: draft.kind, moving: request.spaceID)) { parent in
                                let path = graph.path(to: parent.id).map(\.name).joined(separator: " › ")
                                Text(path).tag(Optional(parent.id))
                            }
                        }
                    }
                }
                Section("Details") {
                    TextField("Purpose", text: optionalText($draft.purpose), axis: .vertical)
                    TextField("Notes", text: optionalText($draft.notes), axis: .vertical)
                        .lineLimit(2...6)
                }
                Section {
                    TextField("Categories", text: $categoryText, axis: .vertical)
                        .lineLimit(3...8)
                } header: {
                    Text("Contents")
                } footer: {
                    Text("Enter one category per line, such as spare bedding or travel accessories.")
                }
                if let errorMessage {
                    Section { Label(errorMessage, systemImage: "exclamationmark.circle").foregroundStyle(.red) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(request.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: commit)
                        .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                  (draft.kind != .property && draft.parentID == nil))
                }
            }
            .onChange(of: draft.kind) { _, kind in
                if let parentID = draft.parentID, graph[parentID]?.kind.canContain(kind) != true {
                    draft.parentID = nil
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 500, minHeight: 540)
        #endif
    }

    private var availableKinds: [SpaceKind] {
        switch request.mode {
        case .newProperty: return [.property]
        case .newChild(let parent): return SpaceKind.allCases.filter { parent.kind.canContain($0) }
        case .edit(let space):
            if space.kind == .property { return [.property] }
            let children = graph.children(of: space.id)
            return SpaceKind.allCases.filter { kind in
                kind != .property && children.allSatisfy { kind.canContain($0.kind) } &&
                !graph.parentCandidates(for: kind, moving: space.id).isEmpty
            }
        }
    }

    private func optionalText(_ value: Binding<String?>) -> Binding<String> {
        Binding(get: { value.wrappedValue ?? "" }, set: { value.wrappedValue = $0 })
    }

    private func commit() {
        var candidate = draft
        candidate.contents = categoryText.split(whereSeparator: \.isNewline).map(String.init)
        do {
            try save(candidate)
            dismiss()
        } catch {
            errorMessage = SpaceLibrary.message(for: error, fallback: "The space could not be saved. Your library is unchanged.")
        }
    }
}
