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
    let locale: Locale
    let save: (SpaceDraft) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SpaceDraft
    @State private var categoryText: String
    @State private var width: DimensionInput
    @State private var depth: DimensionInput
    @State private var height: DimensionInput
    @State private var showingMeasurements: Bool
    @State private var errorMessage: String?

    init(request: EditorRequest, graph: SpaceGraph, locale: Locale, save: @escaping (SpaceDraft) throws -> Void) {
        self.request = request
        self.graph = graph
        self.locale = locale
        self.save = save
        let draft = request.draft
        _draft = State(initialValue: draft)
        _categoryText = State(initialValue: draft.contents.joined(separator: "\n"))
        _width = State(initialValue: DimensionInput(draft.dimensions?.width, locale: locale))
        _depth = State(initialValue: DimensionInput(draft.dimensions?.depth, locale: locale))
        _height = State(initialValue: DimensionInput(draft.dimensions?.height, locale: locale))
        _showingMeasurements = State(initialValue: draft.dimensions?.isEmpty == false)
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
                    DisclosureGroup("Measurements", isExpanded: $showingMeasurements) {
                        DimensionEditorRow(title: "Width", input: $width, locale: locale)
                        DimensionEditorRow(title: "Depth", input: $depth, locale: locale)
                        DimensionEditorRow(title: "Height", input: $height, locale: locale)
                    }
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
                                  (draft.kind != .property && draft.parentID == nil) || dimensions == nil)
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

    private var dimensions: SpaceDimensions? {
        let widthValue = width.measurement(locale: locale)
        let depthValue = depth.measurement(locale: locale)
        let heightValue = height.measurement(locale: locale)
        guard (!width.hasValue || widthValue != nil), (!depth.hasValue || depthValue != nil),
              (!height.hasValue || heightValue != nil) else { return nil }
        return SpaceDimensions(width: widthValue, depth: depthValue, height: heightValue)
    }

    private func commit() {
        guard let dimensions else { return }
        var candidate = draft
        candidate.contents = categoryText.split(whereSeparator: \.isNewline).map(String.init)
        candidate.dimensions = dimensions.isEmpty ? nil : dimensions
        do {
            try save(candidate)
            dismiss()
        } catch {
            errorMessage = SpaceLibrary.message(for: error, fallback: "The space could not be saved. Your library is unchanged.")
        }
    }
}

private struct DimensionInput {
    var text: String {
        didSet { if text != oldValue { confidence = .estimated } }
    }
    var unit: SpaceLengthUnit {
        didSet { if unit != oldValue { confidence = .estimated } }
    }
    var confidence: MeasurementConfidence

    init(_ measurement: SpaceMeasurement?, locale: Locale) {
        text = measurement?.formattedValue(locale: locale) ?? ""
        unit = measurement?.unit ?? (locale.measurementSystem == .us ? .inches : .centimeters)
        confidence = measurement?.confidence ?? .estimated
    }

    var hasValue: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func measurement(locale: Locale) -> SpaceMeasurement? {
        SpaceMeasurement(localizedValue: text, unit: unit, confidence: confidence, locale: locale)
    }
}

private struct DimensionEditorRow: View {
    let title: LocalizedStringKey
    @Binding var input: DimensionInput
    let locale: Locale

    var body: some View {
        LabeledContent {
            TextField("Unknown", text: $input.text)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
                .multilineTextAlignment(.trailing)
                .accessibilityLabel(Text(title))
        } label: {
            Text(title)
        }
        if input.hasValue {
            Picker("Unit", selection: $input.unit) {
                ForEach(SpaceLengthUnit.allCases, id: \.self) { unit in Text(verbatim: unit.symbol).tag(unit) }
            }
            .pickerStyle(.menu)
            .accessibilityHint(Text(title))
            Picker("Confidence", selection: $input.confidence) {
                ForEach(MeasurementConfidence.allCases, id: \.self) { confidence in
                    Text(confidence.title).tag(confidence)
                }
            }
            .pickerStyle(.menu)
            .accessibilityHint(Text(title))
            if input.measurement(locale: locale) == nil {
                Text("Enter a positive number without thousands separators.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
