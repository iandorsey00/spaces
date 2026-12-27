import Foundation
import SpacesCore
import XCTest

final class SpacesCoreTests: XCTestCase {
    func testMovingAndRenamingKeepsIdentityAndUpdatesDescendantPaths() throws {
        var graph = SpaceGraph()
        let property = try graph.insert(.init(name: "Juniper House", kind: .property))
        let room = try graph.insert(.init(name: "Entryway", kind: .room, parentID: property.id))
        let floor = try graph.insert(.init(name: "Upper floor", kind: .floor, parentID: property.id))
        let cabinet = try graph.insert(.init(name: "Hall cabinet", kind: .storage, parentID: room.id))
        let shelf = try graph.insert(.init(name: "Top shelf", kind: .storage, parentID: cabinet.id,
                                           contents: ["Spare bedding"]))

        var draft = SpaceDraft(room)
        draft.name = "Linen room"
        draft.parentID = floor.id
        let moved = try graph.update(room.id, with: draft)

        XCTAssertEqual(moved.id, room.id)
        XCTAssertEqual(moved.createdAt, room.createdAt)
        XCTAssertEqual(graph.path(to: shelf.id).map(\.name),
                       ["Juniper House", "Upper floor", "Linen room", "Hall cabinet", "Top shelf"])
        XCTAssertEqual(graph.search("linen bedding").map(\.id), [shelf.id])
        XCTAssertEqual(graph.children(of: property.id).map(\.id), [floor.id])
    }

    func testInvalidEditsLeaveGraphUnchangedAndSubtreeDeletionKeepsSiblings() throws {
        var graph = SpaceGraph()
        let property = try graph.insert(.init(name: "Juniper House", kind: .property))
        let room = try graph.insert(.init(name: "Kitchen", kind: .room, parentID: property.id))
        let zone = try graph.insert(.init(name: "Coffee station", kind: .zone, parentID: room.id))
        let nested = try graph.insert(.init(name: "Tea station", kind: .zone, parentID: zone.id))
        let pantry = try graph.insert(.init(name: "Pantry", kind: .storage, parentID: property.id))
        let original = graph

        var draft = SpaceDraft(zone)
        draft.parentID = nested.id
        XCTAssertThrowsError(try graph.update(zone.id, with: draft)) {
            XCTAssertEqual($0 as? SpaceGraphError, .cycle)
        }
        XCTAssertFalse(graph.parentCandidates(for: .zone, moving: zone.id).contains { $0.id == nested.id })
        XCTAssertThrowsError(try graph.insert(.init(name: "Cabinet", kind: .storage))) {
            XCTAssertEqual($0 as? SpaceGraphError, .missingParent)
        }
        XCTAssertThrowsError(try graph.insert(.init(name: "Room", kind: .room, parentID: pantry.id))) {
            XCTAssertEqual($0 as? SpaceGraphError, .invalidParent)
        }
        draft = SpaceDraft(room)
        draft.kind = .storage
        XCTAssertThrowsError(try graph.update(room.id, with: draft)) {
            XCTAssertEqual($0 as? SpaceGraphError, .invalidChild)
        }
        XCTAssertThrowsError(try graph.insert(.init(name: " \n ", kind: .property))) {
            XCTAssertEqual($0 as? SpaceGraphError, .blankName)
        }
        XCTAssertEqual(graph, original)
        XCTAssertEqual(graph.descendantIDs(of: room.id), [zone.id, nested.id])

        try graph.remove(room.id)
        XCTAssertEqual(Set(graph.spaces.map(\.id)), [property.id, pantry.id])
        XCTAssertTrue(graph.path(to: nested.id).isEmpty)
    }

    func testLocalPersistenceAndVersionedExportRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("library.json")
        let repository = LocalSpaceRepository(url: url)
        var graph = try repository.load()
        XCTAssertEqual(graph.count, 0)
        let house = try graph.insert(.init(name: "  青松小屋  ", kind: .property, purpose: "  ",
                                           contents: ["备用电缆", " 备用电缆 ", ""], notes: "Bring a step stool"))
        XCTAssertEqual(house.contents, ["备用电缆"])
        XCTAssertNil(house.purpose)
        try repository.save(graph)
        XCTAssertEqual(try LocalSpaceRepository(url: url).load(), graph)
        XCTAssertFalse(try String(contentsOf: url, encoding: .utf8).contains("locationPaths"))

        let export = try SpaceArchive.encode(graph, exportedAt: Date(timeIntervalSince1970: 100))
        XCTAssertEqual(try SpaceArchive.decode(export), graph)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: export) as? [String: Any])
        XCTAssertEqual(object["format"] as? String, "spaces.library")
        XCTAssertEqual(object["schemaVersion"] as? Int, 1)
        let paths = try XCTUnwrap(object["locationPaths"] as? [String: [String]])
        XCTAssertEqual(paths[house.id.uuidString], ["青松小屋"])
    }

    func testDamagedAndFutureLibrariesFailExplicitly() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("library.json")
        let repository = LocalSpaceRepository(url: url)
        let damaged = Data("{\"spaces\":[".utf8)
        try damaged.write(to: url)
        XCTAssertThrowsError(try repository.load())
        XCTAssertEqual(try Data(contentsOf: url), damaged)

        let future = Data(#"{"format":"spaces.library","schemaVersion":2,"data":{"changed":true}}"#.utf8)
        try future.write(to: url)
        XCTAssertThrowsError(try repository.load()) {
            XCTAssertEqual($0 as? SpaceArchiveError, .unsupportedVersion(2))
        }
        XCTAssertEqual(try Data(contentsOf: url), future)
    }

    func testArchiveRejectsOrphansAndCycles() throws {
        var graph = SpaceGraph()
        let property = try graph.insert(.init(name: "Juniper House", kind: .property))
        let zone = try graph.insert(.init(name: "Drop zone", kind: .zone, parentID: property.id))
        let nested = try graph.insert(.init(name: "Keys", kind: .zone, parentID: zone.id))
        let export = try SpaceArchive.encode(graph)
        var archive = try XCTUnwrap(JSONSerialization.jsonObject(with: export) as? [String: Any])
        var spaces = try XCTUnwrap(archive["spaces"] as? [[String: Any]])
        let index = try XCTUnwrap(spaces.firstIndex { $0["id"] as? String == zone.id.uuidString })
        spaces[index]["parentID"] = nested.id.uuidString
        archive["spaces"] = spaces
        XCTAssertThrowsError(try SpaceArchive.decode(JSONSerialization.data(withJSONObject: archive))) {
            XCTAssertEqual($0 as? SpaceGraphError, .cycle)
        }
        spaces[index]["parentID"] = UUID().uuidString
        archive["spaces"] = spaces
        XCTAssertThrowsError(try SpaceArchive.decode(JSONSerialization.data(withJSONObject: archive))) {
            XCTAssertEqual($0 as? SpaceGraphError, .missingParent)
        }
    }
}
