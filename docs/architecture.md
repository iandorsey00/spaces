# Architecture and roadmap

## Hierarchy

`SpacesCore` models properties, floors, rooms, zones, and storage as a single parent-linked graph. Properties are roots. A property can directly contain a room, zone, or storage area, so a floor is optional. A zone can contain a zone, and storage can contain storage. UUIDs identify records, and location paths come from the current hierarchy. Renaming or moving a space updates its path and its descendants’ paths while keeping their identities. The graph rejects missing parents, invalid nesting, duplicate IDs in loaded data, and cycles. A confirmed deletion removes the selected subtree in one write.

MiniAssets at `a6d217ea67531d596822ce6982a01184f965b0fb` informed the parent-linked graph and derived paths through its `LocationNode` model and `buildLocationPath` helper. Spaces has its own code, persistence, and interface. [MiniAssets reference commit](https://github.com/iandorsey00/miniassets/tree/a6d217ea67531d596822ce6982a01184f965b0fb)

## Local data and export

The first release uses Apple Foundation’s `Codable`, `JSONEncoder`, and atomic file replacement. The app holds one editable graph in memory and writes a complete snapshot to `Spaces/library.json` in its sandbox’s Application Support directory. It publishes an edit after the write succeeds. A failed load disables editing and leaves the file available for recovery. This fits a household-sized graph and keeps the persistence format testable in Linux and independent of the UI. The single-file write cost grows with the number of records. Store future photos and plan images as separate local files, referenced by stable identifiers.

The app has no server, account setup, telemetry, or outbound integrations. **Export Library** uses the system file picker. The selected destination can be a shared or cloud location, so store household exports where you intend them to be accessible. OS-managed device backups follow the device’s backup settings.

The JSON format identifier is `spaces.library`, currently at `schemaVersion` 2. The `spaces` array contains IDs, parent IDs, kinds, names, optional purpose and notes, contents categories, and UTC creation and update timestamps. An optional `dimensions` object contains any known `width`, `depth`, and `height`. Each recorded dimension contains a positive decimal `value`, a `unit` (`millimeters`, `centimeters`, `meters`, `inches`, or `feet`), and a `confidence` (`estimated` or `verified`). An omitted dimension means its value is unknown.

Spaces reads version 1 libraries with all dimensions unknown and writes version 2 on the next successful edit. Exports use version 2 and add `exportedAt` and `locationPaths`, a dictionary of display path segments by UUID. Use the UUIDs to join records and the paths for display. Both the local archive and the export can be decoded by the core. An in-app restore workflow is planned.

## Apple persistence and capture review

| Option | Assessment |
| --- | --- |
| Foundation and a local JSON file | Selected for the first release. It supports an atomic local snapshot and a portable export. Synchronization would need an additional backend and conflict handling. |
| SwiftData | A candidate for a larger local store or same-account sync. The iOS 17 SDK exposes `ModelConfiguration.CloudKitDatabase` with `.automatic`, `.none`, and `.private`. That configuration has no shared-database option for a household with multiple Apple accounts. |
| Core Data with `NSPersistentCloudKitContainer` | A candidate for relational local storage and household sharing. Its sharing APIs expose `CKShare`, share updates, and invitation acceptance into a persistent store. Prototype private and shared stores, deletion rules, and offline conflicts with two iCloud accounts before selecting it. |
| Direct CloudKit | Useful if the app needs direct control over record zones and sharing. Apple’s sample demonstrates invitations across accounts and reading accepted records from a shared database. Direct use would also require the app to manage its own local mirror and conflict handling. |

The review used the iOS 17.5 SDK’s SwiftData and RoomPlan declarations and Core Data sharing declarations. Cloud behavior and native device workflows still need verification. [SwiftData SDK interface](https://github.com/xybp888/iOS-SDKs/blob/master/iPhoneOS17.5.sdk/System/Library/Frameworks/SwiftData.framework/Modules/SwiftData.swiftmodule/arm64-apple-ios.swiftinterface) · [Core Data sharing](https://developer.apple.com/documentation/coredata/sharing-core-data-objects-between-icloud-users) · [Apple CloudKit sharing sample](https://github.com/apple/sample-cloudkit-sharing)

## Milestones

1. **Foundation delivered.** A local Apple app project, hierarchy management, searchable notes and contents categories, two interface languages, and versioned JSON export. The next verification step is a build and smoke test on macOS and iOS/iPadOS.
2. **Spatial documentation.** Optional width, depth, and height with units and per-dimension confidence are implemented. Future work includes occupancy, timestamped photo observations, mobile capture and import, and before-and-after comparison.
3. **Floor plans.** Import images, calibrate against a known distance, place markers linked to space UUIDs, and edit simple vector geometry. RoomPlan exposes `RoomCaptureSession.isSupported` and `CapturedRoom` geometry for walls, doors, windows, openings, and objects. Prototype capture on a supported iPhone or iPad and keep a manual workflow available. [RoomPlan SDK interface](https://github.com/xybp888/iOS-SDKs/blob/master/iPhoneOS17.5.sdk/System/Library/Frameworks/RoomPlan.framework/Modules/RoomPlan.swiftmodule/arm64-apple-ios.swiftinterface)
4. **AI context.** Expand the export as the domain grows. Evaluate explicit read-only access, available-storage search, and reviewable organizational proposals.
5. **Sync and recovery.** Evaluate an opt-in iCloud design and two-account household sharing, then verify offline edits, conflict resolution, and backup restore. Choose the sharing and storage design before adding iCloud entitlements.
