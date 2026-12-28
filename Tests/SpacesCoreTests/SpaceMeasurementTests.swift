import Foundation
import SpacesCore
import XCTest

final class SpaceMeasurementTests: XCTestCase {
    func testSaveEditClearAndExportMeasurementsOnASyntheticShelf() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = LocalSpaceRepository(url: directory.appendingPathComponent("library.json"))
        var graph = try repository.load()
        let property = try graph.insert(.init(name: "Juniper House", kind: .property))
        let width = try XCTUnwrap(SpaceMeasurement(value: 48, unit: .inches, confidence: .verified))
        let depth = try XCTUnwrap(SpaceMeasurement(value: 60, unit: .centimeters, confidence: .estimated))
        let shelf = try graph.insert(.init(name: "Entry shelf", kind: .storage, parentID: property.id,
                                          dimensions: .init(width: width, depth: depth)))

        try repository.save(graph)
        graph = try repository.load()
        let reopened = try XCTUnwrap(graph[shelf.id])
        XCTAssertEqual(reopened.dimensions?.width, width)
        XCTAssertEqual(reopened.dimensions?.depth, depth)
        XCTAssertNil(reopened.dimensions?.height)

        let revisedWidth = try XCTUnwrap(SpaceMeasurement(localizedValue: "47.125", unit: .inches,
                                                          confidence: .estimated, locale: Locale(identifier: "en_US")))
        let height = try XCTUnwrap(SpaceMeasurement(value: 22, unit: .centimeters, confidence: .verified))
        var edit = SpaceDraft(reopened)
        edit.dimensions = .init(width: revisedWidth, height: height)
        try graph.update(shelf.id, with: edit)
        try repository.save(graph)
        graph = try repository.load()
        XCTAssertEqual(graph[shelf.id]?.dimensions, edit.dimensions)

        let export = try SpaceArchive.encode(graph, exportedAt: Date(timeIntervalSince1970: 100))
        XCTAssertEqual(try SpaceArchive.decode(export), graph)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: export) as? [String: Any])
        XCTAssertEqual(document["schemaVersion"] as? Int, 2)
        let spaces = try XCTUnwrap(document["spaces"] as? [[String: Any]])
        let entry = try XCTUnwrap(spaces.first { $0["id"] as? String == shelf.id.uuidString })
        let dimensions = try XCTUnwrap(entry["dimensions"] as? [String: [String: Any]])
        let exportedWidth = try XCTUnwrap(dimensions["width"])
        XCTAssertEqual(exportedWidth["value"] as? NSNumber, NSNumber(value: 47.125))
        XCTAssertEqual(exportedWidth["unit"] as? String, "inches")
        XCTAssertEqual(exportedWidth["confidence"] as? String, "estimated")
        XCTAssertEqual(dimensions["height"]?["confidence"] as? String, "verified")
        XCTAssertNil(dimensions["depth"])

        edit.dimensions = SpaceDimensions()
        try graph.update(shelf.id, with: edit)
        try repository.save(graph)
        XCTAssertNil(try repository.load()[shelf.id]?.dimensions)
        let cleared = try SpaceArchive.encode(graph, exportedAt: .now)
        XCTAssertFalse(String(decoding: cleared, as: UTF8.self).contains("\"dimensions\""))
    }

    func testOpeningVersionOneLibraryKeepsUnknownDimensionsAndUpgradesOnSave() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("library.json")
        let repository = LocalSpaceRepository(url: url)
        let original = Data("""
        {
          "format": "spaces.library",
          "schemaVersion": 1,
          "spaces": [{
            "id": "C28D273C-C8C9-47E2-AB5B-07EA3974BE46", "name": "Juniper House", "kind": "property",
            "contents": [], "notes": "Synthetic record", "createdAt": "2026-01-01T00:00:00Z",
            "updatedAt": "2026-01-01T00:00:00Z"
          }]
        }
        """.utf8)
        try original.write(to: url)

        var graph = try repository.load()
        let property = try XCTUnwrap(graph.properties.first)
        XCTAssertNil(property.dimensions)
        XCTAssertEqual(property.notes, "Synthetic record")
        XCTAssertEqual(try Data(contentsOf: url), original)

        var edit = SpaceDraft(property)
        edit.dimensions = .init(height: try XCTUnwrap(SpaceMeasurement(value: 3, unit: .meters, confidence: .estimated)))
        try graph.update(property.id, with: edit)
        try repository.save(graph)
        let updated = try Data(contentsOf: url)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: updated) as? [String: Any])
        XCTAssertEqual(document["schemaVersion"] as? Int, 2)
        XCTAssertEqual(try repository.load()[property.id]?.dimensions, edit.dimensions)
    }

    func testLocalizedDecimalsRoundTripAndRejectPartialInput() throws {
        let expected = Decimal(string: "18.125")
        for (localeID, input) in [("en_US", "18.125"), ("fr_FR", "18,125"), ("ar_SA", "١٨٫١٢٥")] {
            let locale = Locale(identifier: localeID)
            let parsed = try XCTUnwrap(SpaceMeasurement(localizedValue: input, unit: .feet,
                                                       confidence: .estimated, locale: locale))
            XCTAssertEqual(parsed.value, expected)
            XCTAssertEqual(SpaceMeasurement(localizedValue: parsed.formattedValue(locale: locale), unit: .feet,
                                            confidence: .estimated, locale: locale), parsed)
        }
        let american = Locale(identifier: "en_US")
        for input in ["", "0", "-1", "5 ft", "1 2", "18,125", "1.2.3", "∞", "1e3"] {
            XCTAssertNil(SpaceMeasurement(localizedValue: input, unit: .feet, confidence: .verified, locale: american), input)
        }
        XCTAssertNil(SpaceMeasurement(value: .nan, unit: .meters, confidence: .estimated))
    }

    func testArchiveRejectsInvalidMeasurementInsteadOfTreatingItAsUnknown() throws {
        var graph = SpaceGraph()
        let height = try XCTUnwrap(SpaceMeasurement(value: 3, unit: .meters, confidence: .estimated))
        try graph.insert(.init(name: "Juniper House", kind: .property, dimensions: .init(height: height)))
        let data = try SpaceArchive.encode(graph)
        var document = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var spaces = try XCTUnwrap(document["spaces"] as? [[String: Any]])
        var dimensions = try XCTUnwrap(spaces.first?["dimensions"] as? [String: [String: Any]])
        dimensions["height"]?["value"] = 0
        spaces[0]["dimensions"] = dimensions
        document["spaces"] = spaces
        let invalid = try JSONSerialization.data(withJSONObject: document)
        XCTAssertThrowsError(try SpaceArchive.decode(invalid)) { error in
            guard case DecodingError.dataCorrupted(let context) = error else {
                return XCTFail("Unexpected archive error: \(error)")
            }
            XCTAssertEqual(context.codingPath.last?.stringValue, "value")
        }
    }
}
