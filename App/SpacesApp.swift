import SwiftUI

@main
@MainActor
struct SpacesApp: App {
    @StateObject private var library = SpaceLibrary()

    var body: some Scene {
        #if os(macOS)
        Window("Spaces", id: "library") {
            LibraryView(library: library)
                .frame(minWidth: 640, minHeight: 480)
        }
        .defaultSize(width: 1100, height: 760)
        #else
        WindowGroup {
            LibraryView(library: library)
        }
        #endif
    }
}
