import Foundation

public enum SpaceLengthUnit: String, CaseIterable, Codable, Hashable, Sendable {
    case millimeters, centimeters, meters, inches, feet

    public var symbol: String {
        switch self {
        case .millimeters: "mm"
        case .centimeters: "cm"
        case .meters: "m"
        case .inches: "in"
        case .feet: "ft"
        }
    }
}

public enum MeasurementConfidence: String, CaseIterable, Codable, Hashable, Sendable {
    case estimated, verified
}

public struct SpaceMeasurement: Codable, Equatable, Sendable {
    public let value: Decimal
    public let unit: SpaceLengthUnit
    public let confidence: MeasurementConfidence

    public init?(value: Decimal, unit: SpaceLengthUnit, confidence: MeasurementConfidence) {
        guard value.isFinite, value > 0 else { return nil }
        self.value = value
        self.unit = unit
        self.confidence = confidence
    }

    public init?(localizedValue: String, unit: SpaceLengthUnit, confidence: MeasurementConfidence, locale: Locale) {
        let parts = localizedValue.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count <= 2 else { return nil }

        // Foundation's decimal parsers can accept a numeric prefix and silently ignore trailing input.
        var number = ""
        for (index, part) in parts.enumerated() {
            if index > 0 { number.append(".") }
            for digit in part {
                guard digit.unicodeScalars.count == 1,
                      digit.unicodeScalars.first?.properties.numericType == .decimal,
                      let value = digit.wholeNumberValue else { return nil }
                number.append(String(value))
            }
        }
        guard let value = Decimal(string: number, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        self.init(value: value, unit: unit, confidence: confidence)
    }

    public func formattedValue(locale: Locale) -> String {
        value.formatted(.number.locale(locale).grouping(.never).precision(.significantDigits(1...38)))
    }

    private enum CodingKeys: String, CodingKey { case value, unit, confidence }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let value = try container.decode(Decimal.self, forKey: .value)
        let unit = try container.decode(SpaceLengthUnit.self, forKey: .unit)
        let confidence = try container.decode(MeasurementConfidence.self, forKey: .confidence)
        guard let measurement = Self(value: value, unit: unit, confidence: confidence) else {
            throw DecodingError.dataCorruptedError(forKey: .value, in: container,
                                                  debugDescription: "A dimension must have a positive, finite value.")
        }
        self = measurement
    }
}

public struct SpaceDimensions: Codable, Equatable, Sendable {
    public var width: SpaceMeasurement?
    public var depth: SpaceMeasurement?
    public var height: SpaceMeasurement?

    public init(width: SpaceMeasurement? = nil, depth: SpaceMeasurement? = nil,
                height: SpaceMeasurement? = nil) {
        self.width = width
        self.depth = depth
        self.height = height
    }

    public var isEmpty: Bool { width == nil && depth == nil && height == nil }
}
