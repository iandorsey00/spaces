import SpacesCore
import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

extension SpaceKind {
    var title: LocalizedStringKey {
        switch self {
        case .property: "Property"
        case .floor: "Floor"
        case .room: "Room"
        case .zone: "Zone"
        case .storage: "Storage"
        }
    }

    var symbol: String {
        switch self {
        case .property: "house"
        case .floor: "square.stack"
        case .room: "door.left.hand.closed"
        case .zone: "square.dashed"
        case .storage: "archivebox"
        }
    }
}

extension MeasurementConfidence {
    var title: LocalizedStringKey {
        switch self {
        case .estimated: "Estimated"
        case .verified: "Verified"
        }
    }
}

enum SpaceAppearance {
    static var background: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }

    static var panel: Color {
        #if os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #else
        Color(uiColor: .secondarySystemGroupedBackground)
        #endif
    }
}

struct SpaceGlyph: View {
    let symbol: String
    var large = false
    @ScaledMetric(relativeTo: .body) private var normalSize = 36.0
    @ScaledMetric(relativeTo: .title2) private var largeSize = 56.0

    var body: some View {
        Image(systemName: symbol)
            .font(large ? .title2 : .body.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .frame(width: large ? largeSize : normalSize, height: large ? largeSize : normalSize)
            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: large ? 16 : 10))
            .accessibilityHidden(true)
    }
}

struct LibraryPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) { content }
                .frame(maxWidth: 840)
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
                .frame(maxWidth: .infinity)
        }
        .background(SpaceAppearance.background)
    }
}

struct SpacePanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SpaceAppearance.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.primary.opacity(0.07)) }
    }
}

struct SpaceLinkRow: View {
    let space: Space
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SpaceGlyph(symbol: space.kind.symbol)
                VStack(alignment: .leading, spacing: 3) {
                    Text(space.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                    Text(space.kind.title).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 5)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
