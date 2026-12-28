# Spaces

Spaces is a native SwiftUI app for keeping track of physical environments. Start with a property, add rooms or storage areas directly, and add floors, zones, or nested storage wherever they help. A space needs only a name and a place in the hierarchy. You can describe its purpose, add notes, and record broad categories of contents.

![Spaces on macOS with a property, bedroom, and zone in the sidebar and the selected zone open beside it](https://raw.githubusercontent.com/iandorsey00/spaces/refs/heads/spaces/docs/screenshots/spaces-macos.png)

[Open the macOS screenshot](https://github.com/iandorsey00/spaces/blob/spaces/docs/screenshots/spaces-macos.png)

## Run on an Apple device

Open `Spaces.xcodeproj` in Xcode 16 or later and run the **Spaces** scheme on My Mac, an iPhone simulator, or an iPad simulator. The app targets macOS 14 and iOS/iPadOS 17 or later. For an attached device, select an Apple development team in **Signing & Capabilities**. Change the default bundle identifier if your team needs its own.

Use **Add Property** on the Overview, then open that property and use **Add Space**. To rename or move an existing space, open **Space Actions → Edit Space** and change its name or parent. Search from the sidebar by space name, location, contents, purpose, or notes. **Export Library** on the Overview writes a readable JSON file to a location you select.

In the **Measurements** section of the space editor, type a number in the box beside **Width**, **Depth**, or **Height** to reveal that dimension’s unit and confidence pickers. A blank box means the measurement is unknown. New values start as **Estimated**. Mark a value **Verified** once you’ve checked it. Editing its value or changing its unit returns it to **Estimated**.

English and Simplified Chinese follow the system’s per-app language. Spaces trims surrounding whitespace and combines duplicate contents categories on save.

## Build and test

The shared core has no external dependencies. Run `swift test` from the project root on macOS or Linux with Swift 5.9 or later. From macOS, these commands build without provisioning for initial checks.

```sh
xcodebuild -project Spaces.xcodeproj -scheme Spaces -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Spaces.xcodeproj -scheme Spaces -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

For a native smoke test, run the app with fictional data. Add a property, a room, nested storage, and a contents category. Move the storage, search for the category, and verify the new path. Quit and reopen to check persistence. Export the library, cancel a delete, then confirm the delete and verify its subtree is gone. Repeat on iPhone and iPad and check the Simplified Chinese interface, VoiceOver navigation, and large text.

For measurements, give a synthetic shelf a verified width of 48 inches and an estimated depth of 60 centimeters. Leave height blank. Reopen the app, confirm the two measurements and the unknown height, then change the width to 47.125 inches and clear the depth. Check that width returns to Estimated and the export contains only the width with its numeric value, unit, and confidence.

The Linux workspace ran the shared-core tests and checked the source, project configuration, and resources. Building and running the Apple app and verifying the native smoke test require Xcode.

[Architecture and roadmap](docs/architecture.md)

The previous MiniAssets project is available in the [MiniAssets archive](https://github.com/iandorsey00/spaces/tree/archive/miniassets).
