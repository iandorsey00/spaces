import SpacesCore
import SwiftUI

struct OverviewPage: View {
    let graph: SpaceGraph
    let open: (UUID) -> Void
    let add: () -> Void

    var body: some View {
        let properties = graph.properties
        LibraryPage {
            VStack(alignment: .leading, spacing: 14) {
                SpaceGlyph(symbol: "square.grid.2x2", large: true)
                Text("Your Spaces")
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Keep track of where things belong, from rooms to shelves.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 20).fill(
                    LinearGradient(colors: [Color.accentColor.opacity(0.16), SpaceAppearance.panel],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Properties").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                SpacePanel {
                    if properties.isEmpty {
                        Text("Add a property to get started.").foregroundStyle(.secondary)
                    } else {
                        ForEach(properties) { property in
                            if property.id != properties.first?.id { Divider() }
                            SpaceLinkRow(space: property) { open(property.id) }
                        }
                        Divider()
                    }
                    Button(action: add) { Label("Add Property", systemImage: "plus") }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}

struct SpaceDetailPage: View {
    let space: Space
    let graph: SpaceGraph
    let open: (UUID) -> Void
    let add: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        LibraryPage {
            VStack(alignment: .leading, spacing: 12) {
                if let parentID = space.parentID, let parent = graph[parentID] {
                    Button { open(parentID) } label: { Label(parent.name, systemImage: "chevron.up") }
                        .buttonStyle(.borderless)
                        .accessibilityHint("Open the parent space")
                }
                SpaceGlyph(symbol: space.kind.symbol, large: true)
                Text(space.kind.title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                Text(space.name).font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                if let purpose = space.purpose { Text(purpose).foregroundStyle(.secondary).textSelection(.enabled) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 12) {
                Text("Inside this space").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                SpacePanel {
                    let children = graph.children(of: space.id)
                    if children.isEmpty {
                        Text("No spaces inside yet.").foregroundStyle(.secondary)
                    } else {
                        ForEach(children) { child in
                            if child.id != children.first?.id { Divider() }
                            SpaceLinkRow(space: child) { open(child.id) }
                        }
                        Divider()
                    }
                    Button(action: add) { Label("Add Space", systemImage: "plus") }
                        .buttonStyle(.bordered)
                }
            }

            if let dimensions = space.dimensions, !dimensions.isEmpty {
                SpacePanel {
                    Label("Measurements", systemImage: "ruler").font(.headline).accessibilityAddTraits(.isHeader)
                    measurementRow("Width", dimensions.width)
                    measurementRow("Depth", dimensions.depth)
                    measurementRow("Height", dimensions.height)
                }
            }
            if !space.contents.isEmpty {
                SpacePanel {
                    Label("Contents", systemImage: "tray.full").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(space.contents, id: \.self) { category in
                        Text(category).textSelection(.enabled)
                    }
                }
            }
            if let notes = space.notes {
                SpacePanel {
                    Label("Notes", systemImage: "note.text").font(.headline).accessibilityAddTraits(.isHeader)
                    Text(notes).textSelection(.enabled)
                }
            }
        }
    }

    private func measurementRow(_ title: LocalizedStringKey, _ measurement: SpaceMeasurement?) -> some View {
        LabeledContent {
            if let measurement {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: "\(measurement.formattedValue(locale: locale)) \(measurement.unit.symbol)")
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                    Text(measurement.confidence.title).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("Unknown").foregroundStyle(.secondary)
            }
        } label: {
            Text(title)
        }
        .accessibilityElement(children: .combine)
    }
}
