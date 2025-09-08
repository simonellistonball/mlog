//
//  MetricType.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Enumeration of supported metric types
public enum MetricType: String, Codable, CaseIterable {
    case numeric = "NUMERIC"
    case scale = "SCALE"
    case boolean = "BOOLEAN"
    case text = "TEXT"
    case duration = "DURATION"
    case photo = "PHOTO"
    
    // MARK: - Display Properties
    
    /// Human-readable name for the metric type
    public var displayName: String {
        switch self {
        case .numeric:
            return "Number"
        case .scale:
            return "Scale (1-10)"
        case .boolean:
            return "Yes/No"
        case .text:
            return "Text"
        case .duration:
            return "Duration"
        case .photo:
            return "Photo"
        }
    }
    
    /// Description of what this metric type is used for
    public var description: String {
        switch self {
        case .numeric:
            return "Track quantities like steps, glasses of water, or weight"
        case .scale:
            return "Rate something on a scale, like mood or energy level"
        case .boolean:
            return "Simple yes/no tracking like exercise or medication"
        case .text:
            return "Free-form text notes or observations"
        case .duration:
            return "Track time spent on activities like sleep or meditation"
        case .photo:
            return "Visual tracking with photos or images"
        }
    }
    
    /// SF Symbol icon name for the metric type
    public var iconName: String {
        switch self {
        case .numeric:
            return "number.circle"
        case .scale:
            return "slider.horizontal.3"
        case .boolean:
            return "checkmark.circle"
        case .text:
            return "text.alignleft"
        case .duration:
            return "stopwatch"
        case .photo:
            return "camera"
        }
    }
    
    // MARK: - Validation Properties
    
    /// Default configuration for this metric type
    public func defaultConfiguration() -> MetricConfiguration {
        switch self {
        case .numeric:
            return NumericConfiguration()
        case .scale:
            return ScaleConfiguration()
        case .boolean:
            return BooleanConfiguration()
        case .text:
            return TextConfiguration()
        case .duration:
            return DurationConfiguration()
        case .photo:
            return PhotoConfiguration()
        }
    }
    
    /// Whether this metric type supports numeric analysis
    public var supportsNumericAnalysis: Bool {
        switch self {
        case .numeric, .scale, .duration:
            return true
        case .boolean, .text, .photo:
            return false
        }
    }
    
    /// Whether this metric type supports trend analysis
    public var supportsTrendAnalysis: Bool {
        return supportsNumericAnalysis
    }
    
    /// Whether values for this type can be averaged
    public var supportsAveraging: Bool {
        switch self {
        case .numeric, .scale:
            return true
        case .boolean, .text, .duration, .photo:
            return false
        }
    }
}

// MARK: - Metric Configuration Protocol

/// Base protocol for all metric configurations
public protocol MetricConfiguration: Codable, Equatable {
    /// Validate a value against this configuration
    func validateValue(_ value: Any) throws
    
    /// Get the default value for this configuration
    func defaultValue() -> Any
    
    /// Convert value to display string
    func displayString(for value: Any) -> String
    
    /// Configuration type identifier
    var configType: MetricType { get }
}

// MARK: - Numeric Configuration

/// Configuration for numeric metrics
public struct NumericConfiguration: MetricConfiguration {
    public let configType = MetricType.numeric
    
    /// Unit of measurement (e.g., "glasses", "steps", "kg")
    public let unit: String
    
    /// Minimum allowed value (optional)
    public let minimumValue: Double?
    
    /// Maximum allowed value (optional)
    public let maximumValue: Double?
    
    /// Whether decimal values are allowed
    public let allowsDecimals: Bool
    
    /// Number of decimal places (if decimals allowed)
    public let decimalPlaces: Int
    
    public init(
        unit: String = "",
        minimumValue: Double? = nil,
        maximumValue: Double? = nil,
        allowsDecimals: Bool = false,
        decimalPlaces: Int = 1
    ) {
        self.unit = unit
        self.minimumValue = minimumValue
        self.maximumValue = maximumValue
        self.allowsDecimals = allowsDecimals
        self.decimalPlaces = max(0, min(decimalPlaces, 3)) // Limit to 3 decimal places
    }
    
    public func validateValue(_ value: Any) throws {
        guard let numericValue = value as? Double else {
            throw ValidationError.invalidType("Expected numeric value")
        }
        
        if let min = minimumValue, numericValue < min {
            throw ValidationError.valueBelowMinimum(min)
        }
        
        if let max = maximumValue, numericValue > max {
            throw ValidationError.valueAboveMaximum(max)
        }
        
        if !allowsDecimals && numericValue != floor(numericValue) {
            throw ValidationError.decimalsNotAllowed
        }
    }
    
    public func defaultValue() -> Any {
        return minimumValue ?? 0.0
    }
    
    public func displayString(for value: Any) -> String {
        guard let numericValue = value as? Double else {
            return "Invalid"
        }
        
        let formatString = allowsDecimals ? "%.\(decimalPlaces)f" : "%.0f"
        let valueString = String(format: formatString, numericValue)
        
        return unit.isEmpty ? valueString : "\(valueString) \(unit)"
    }
}

// MARK: - Scale Configuration

/// Configuration for scale metrics (1-10, etc.)
public struct ScaleConfiguration: MetricConfiguration {
    public let configType = MetricType.scale
    
    /// Minimum scale value
    public let minimumValue: Int
    
    /// Maximum scale value
    public let maximumValue: Int
    
    /// Optional labels for scale points
    public let labels: [String]?
    
    /// Whether to show numeric values alongside labels
    public let showNumericValues: Bool
    
    public init(
        minimumValue: Int = 1,
        maximumValue: Int = 10,
        labels: [String]? = nil,
        showNumericValues: Bool = true
    ) {
        self.minimumValue = minimumValue
        self.maximumValue = max(minimumValue + 1, maximumValue) // Ensure max > min
        self.labels = labels
        self.showNumericValues = showNumericValues
        
        // Validate labels count matches scale range
        if let labels = labels {
            let expectedCount = maximumValue - minimumValue + 1
            assert(labels.count == expectedCount, "Labels count must match scale range")
        }
    }
    
    public func validateValue(_ value: Any) throws {
        guard let intValue = value as? Int else {
            throw ValidationError.invalidType("Expected integer value")
        }
        
        guard intValue >= minimumValue && intValue <= maximumValue else {
            throw ValidationError.valueOutOfRange(minimumValue, maximumValue)
        }
    }
    
    public func defaultValue() -> Any {
        // Default to middle of scale, or minimum if only 2 values
        let range = maximumValue - minimumValue
        return range <= 1 ? minimumValue : minimumValue + (range / 2)
    }
    
    public func displayString(for value: Any) -> String {
        guard let intValue = value as? Int,
              intValue >= minimumValue && intValue <= maximumValue else {
            return "Invalid"
        }
        
        if let labels = labels, !labels.isEmpty {
            let index = intValue - minimumValue
            let label = labels[safe: index] ?? "Unknown"
            return showNumericValues ? "\(intValue) - \(label)" : label
        } else {
            return "\(intValue)"
        }
    }
    
    /// Get label for a specific value
    public func labelForValue(_ value: Int) -> String? {
        guard value >= minimumValue && value <= maximumValue else {
            return nil
        }
        
        if let labels = labels, !labels.isEmpty {
            let index = value - minimumValue
            return labels[safe: index]
        }
        
        return nil
    }
}

// MARK: - Boolean Configuration

/// Configuration for boolean metrics
public struct BooleanConfiguration: MetricConfiguration {
    public let configType = MetricType.boolean
    
    /// Label for true value
    public let trueLabel: String
    
    /// Label for false value
    public let falseLabel: String
    
    public init(trueLabel: String = "Yes", falseLabel: String = "No") {
        self.trueLabel = trueLabel
        self.falseLabel = falseLabel
    }
    
    public func validateValue(_ value: Any) throws {
        guard value is Bool else {
            throw ValidationError.invalidType("Expected boolean value")
        }
    }
    
    public func defaultValue() -> Any {
        return false
    }
    
    public func displayString(for value: Any) -> String {
        guard let boolValue = value as? Bool else {
            return "Invalid"
        }
        
        return boolValue ? trueLabel : falseLabel
    }
}

// MARK: - Text Configuration

/// Configuration for text metrics
public struct TextConfiguration: MetricConfiguration {
    public let configType = MetricType.text
    
    /// Maximum character length (0 = unlimited)
    public let maxLength: Int
    
    /// Minimum character length
    public let minimumLength: Int
    
    /// Maximum character length (same as maxLength for compatibility)
    public var maximumLength: Int { maxLength }
    
    /// Whether multiline text is allowed
    public let allowsMultiline: Bool
    
    /// Placeholder text
    public let placeholder: String
    
    /// Optional validation pattern (regex)
    public let validationPattern: String?
    
    public init(
        maxLength: Int = 0,
        minimumLength: Int = 0,
        allowsMultiline: Bool = true,
        placeholder: String = "Enter text...",
        validationPattern: String? = nil
    ) {
        self.maxLength = max(0, maxLength)
        self.minimumLength = max(0, minimumLength)
        self.allowsMultiline = allowsMultiline
        self.placeholder = placeholder
        self.validationPattern = validationPattern
    }
    
    public func validateValue(_ value: Any) throws {
        guard let stringValue = value as? String else {
            throw ValidationError.invalidType("Expected string value")
        }
        
        if maxLength > 0 && stringValue.count > maxLength {
            throw ValidationError.textTooLong(maxLength)
        }
        
        if !allowsMultiline && stringValue.contains("\n") {
            throw ValidationError.multilineNotAllowed
        }
    }
    
    public func defaultValue() -> Any {
        return ""
    }
    
    public func displayString(for value: Any) -> String {
        guard let stringValue = value as? String else {
            return "Invalid"
        }
        
        if stringValue.isEmpty {
            return "(empty)"
        }
        
        // Truncate for display if too long
        let displayLength = 50
        if stringValue.count > displayLength {
            return String(stringValue.prefix(displayLength)) + "..."
        }
        
        return stringValue
    }
}

// MARK: - Duration Configuration

/// Configuration for duration metrics
public struct DurationConfiguration: MetricConfiguration {
    public let configType = MetricType.duration
    
    /// Duration unit
    public let unit: DurationUnit
    
    /// Minimum duration in seconds
    public let minimumDuration: TimeInterval?
    
    /// Maximum duration in seconds
    public let maximumDuration: TimeInterval?
    
    public enum DurationUnit: String, Codable, CaseIterable {
        case seconds = "seconds"
        case minutes = "minutes"
        case hours = "hours"
        
        var secondsMultiplier: TimeInterval {
            switch self {
            case .seconds: return 1
            case .minutes: return 60
            case .hours: return 3600
            }
        }
        
        var displayName: String {
            switch self {
            case .seconds: return "sec"
            case .minutes: return "min"
            case .hours: return "hrs"
            }
        }
    }
    
    public init(
        unit: DurationUnit = .minutes,
        minimumDuration: TimeInterval? = nil,
        maximumDuration: TimeInterval? = nil
    ) {
        self.unit = unit
        self.minimumDuration = minimumDuration
        self.maximumDuration = maximumDuration
    }
    
    public func validateValue(_ value: Any) throws {
        guard let timeInterval = value as? TimeInterval else {
            throw ValidationError.invalidType("Expected time interval value")
        }
        
        if let min = minimumDuration, timeInterval < min {
            throw ValidationError.durationBelowMinimum(min)
        }
        
        if let max = maximumDuration, timeInterval > max {
            throw ValidationError.durationAboveMaximum(max)
        }
    }
    
    public func defaultValue() -> Any {
        return minimumDuration ?? 0.0
    }
    
    public func displayString(for value: Any) -> String {
        guard let timeInterval = value as? TimeInterval else {
            return "Invalid"
        }
        
        let displayValue = timeInterval / unit.secondsMultiplier
        return String(format: "%.1f %@", displayValue, unit.displayName)
    }
}

// MARK: - Photo Configuration

/// Configuration for photo metrics
public struct PhotoConfiguration: MetricConfiguration {
    public let configType = MetricType.photo
    
    /// Maximum number of photos per entry
    public let maxPhotos: Int
    
    /// Whether photo annotations are allowed
    public let allowsAnnotations: Bool
    
    public init(maxPhotos: Int = 1, allowsAnnotations: Bool = false) {
        self.maxPhotos = max(1, maxPhotos)
        self.allowsAnnotations = allowsAnnotations
    }
    
    public func validateValue(_ value: Any) throws {
        // Photo validation would be implemented based on actual photo storage mechanism
        // For now, just validate it's a string (URL or path)
        guard value is String else {
            throw ValidationError.invalidType("Expected photo path or URL")
        }
    }
    
    public func defaultValue() -> Any {
        return ""
    }
    
    public func displayString(for value: Any) -> String {
        guard let photoPath = value as? String, !photoPath.isEmpty else {
            return "No photo"
        }
        
        return "Photo attached"
    }
}

// MARK: - Validation Errors

public enum ValidationError: LocalizedError {
    case invalidType(String)
    case valueBelowMinimum(Double)
    case valueAboveMaximum(Double)
    case valueOutOfRange(Int, Int)
    case decimalsNotAllowed
    case textTooLong(Int)
    case multilineNotAllowed
    case durationBelowMinimum(TimeInterval)
    case durationAboveMaximum(TimeInterval)
    
    public var errorDescription: String? {
        switch self {
        case .invalidType(let message):
            return message
        case .valueBelowMinimum(let min):
            return "Value must be at least \(min)"
        case .valueAboveMaximum(let max):
            return "Value must not exceed \(max)"
        case .valueOutOfRange(let min, let max):
            return "Value must be between \(min) and \(max)"
        case .decimalsNotAllowed:
            return "Decimal values are not allowed"
        case .textTooLong(let max):
            return "Text cannot exceed \(max) characters"
        case .multilineNotAllowed:
            return "Multiline text is not allowed"
        case .durationBelowMinimum(let min):
            return "Duration must be at least \(min) seconds"
        case .durationAboveMaximum(let max):
            return "Duration cannot exceed \(max) seconds"
        }
    }
}

// MARK: - Array Extension

private extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}