# Spaces

Spaces is a native SwiftUI app for keeping track of physical environments. Start with a property, add rooms or storage areas directly, and add floors, zones, or nested storage wherever they help. A space needs only a name and a place in the hierarchy. You can describe its purpose, add notes, and record broad categories of contents.

## Run on an Apple device

Open `Spaces.xcodeproj` in Xcode 16 or later and run the **Spaces** scheme on My Mac, an iPhone simulator, or an iPad simulator. The app targets macOS 14 and iOS/iPadOS 17 or later. For an attached device, select an Apple development team in **Signing & Capabilities**. Change the default bundle identifier if your team needs its own.

Use **Add Property** on the Overview, then open that property and use **Add Space**. To rename or move an existing space, open **Space Actions → Edit Space** and change its name or parent. Search from the sidebar by space name, location, contents, purpose, or notes. **Export Library** on the Overview writes a readable JSON file to a location you select.

English and Simplified Chinese follow the system’s per-app language. Spaces trims surrounding whitespace and combines duplicate contents categories on save.

## Build and test

The shared core has no external dependencies. Run `swift test` from the project root on macOS or Linux with Swift 5.9 or later. From macOS, these commands build without provisioning for initial checks.

```sh
xcodebuild -project Spaces.xcodeproj -scheme Spaces -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Spaces.xcodeproj -scheme Spaces -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

For a native smoke test, run the app with fictional data. Add a property, a room, nested storage, and a contents category. Move the storage, search for the category, and verify the new path. Quit and reopen to check persistence. Export the library, cancel a delete, then confirm the delete and verify its subtree is gone. Repeat on iPhone and iPad and check the Simplified Chinese interface, VoiceOver navigation, and large text.

The Linux workspace ran the shared-core tests and checked the source, project configuration, and resources. Building and running the Apple app and verifying the native smoke test require Xcode.

[Architecture and roadmap](docs/architecture.md)
