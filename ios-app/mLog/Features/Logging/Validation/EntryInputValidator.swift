//
//  EntryInputValidator.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Comprehensive validator for entry input values across all metric types
public struct EntryInputValidator {
    
    // MARK: - Static Interface
    
    /// Validate an entry value against a metric's configuration
    public static func validate(
        value: Any,
        for metric: GuestMetric,
        allowEmptyText: Bool = false
    ) throws -> EntryValue {
        
        let validator = EntryInputValidator(metric: metric)
        return try validator.validateValue(value, allowEmptyText: allowEmptyText)
    }
    
    /// Validate entry timestamp
    public static func validateTimestamp(_ date: Date) throws {
        let now = Date()
        let maxFutureOffset: TimeInterval = 300 // 5 minutes future tolerance
        let maxPastOffset: TimeInterval = 365 * 24 * 3600 // 1 year past tolerance
        
        if date > now.addingTimeInterval(maxFutureOffset) {
            throw ValidationError.timestampTooFarInFuture(date)
        }
        
        if date < now.addingTimeInterval(-maxPastOffset) {
            throw ValidationError.timestampTooFarInPast(date)
        }
    }
    
    /// Validate entry notes
    public static func validateNotes(_ notes: String?) throws -> String? {
        guard let notes = notes, !notes.isEmpty else { return nil }
        
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard trimmed.count <= Constants.maxNotesLength else {
            throw ValidationError.notesTooLong(trimmed.count, Constants.maxNotesLength)
        }
        
        // Check for potentially harmful content
        if containsHarmfulContent(trimmed) {
            throw ValidationError.notesContainInvalidContent
        }
        
        return trimmed.isEmpty ? nil : trimmed
    }
    
    // MARK: - Instance Interface
    
    private let metric: GuestMetric
    
    /// Initialize validator for a specific metric
    public init(metric: GuestMetric) {
        self.metric = metric
    }
    
    /// Validate a value for this validator's metric
    public func validateValue(_ value: Any, allowEmptyText: Bool = false) throws -> EntryValue {
        // First check if the value type is compatible with the metric type
        try validateValueTypeCompatibility(value, for: metric.type)
        
        // Then validate against the metric's specific configuration
        switch metric.type {
        case .numeric:
            return try validateNumericValue(value)
        case .scale:
            return try validateScaleValue(value)
        case .boolean:
            return try validateBooleanValue(value)
        case .text:
            return try validateTextValue(value, allowEmpty: allowEmptyText)
        case .duration:
            return try validateDurationValue(value)
        case .photo:
            return try validatePhotoValue(value)
        }
    }
    
    /// Check if a value would be valid for this metric without throwing
    public func isValidValue(_ value: Any) -> Bool {
        do {
            _ = try validateValue(value)
            return true
        } catch {
            return false
        }
    }
    
    /// Get validation constraints for this metric as human-readable text
    public func getConstraintsDescription() -> String {
        switch metric.type {
        case .numeric:
            return getNumericConstraintsDescription()
        case .scale:
            return getScaleConstraintsDescription()
        case .boolean:
            return getBooleanConstraintsDescription()
        case .text:
            return getTextConstraintsDescription()
        case .duration:
            return getDurationConstraintsDescription()
        case .photo:
            return getPhotoConstraintsDescription()
        }
    }
    
    // MARK: - Type-Specific Validation
    
    private func validateNumericValue(_ value: Any) throws -> EntryValue {
        guard let config = metric.configuration as? NumericConfiguration else {
            throw ValidationError.invalidMetricConfiguration
        }
        
        let numericValue: Double
        
        if let double = value as? Double {
            numericValue = double
        } else if let int = value as? Int {
            numericValue = Double(int)
        } else if let float = value as? Float {
            numericValue = Double(float)
        } else if let string = value as? String {
            guard let parsed = Double(string) else {
                throw ValidationError.invalidNumericFormat(string)
            }
            numericValue = parsed
        } else {
            throw ValidationError.incompatibleValueType(type(of: value), metric.type)
        }
        
        // Check decimal places if not allowed
        if !config.allowsDecimals && numericValue.truncatingRemainder(dividingBy: 1) != 0 {
            throw ValidationError.decimalsNotAllowed(numericValue)
        }
        
        // Check range constraints
        if let min = config.minimumValue, numericValue < min {
            throw ValidationError.valueBelowMinimum(numericValue, min)
        }
        
        if let max = config.maximumValue, numericValue > max {
            throw ValidationError.valueAboveMaximum(numericValue, max)
        }
        
        // Check for special values
        if numericValue.isNaN {
            throw ValidationError.invalidNumericValue("NaN")
        }
        
        if numericValue.isInfinite {
            throw ValidationError.invalidNumericValue("Infinite")
        }
        
        return .numeric(numericValue)
    }
    
    private func validateScaleValue(_ value: Any) throws -> EntryValue {
        guard let config = metric.configuration as? ScaleConfiguration else {
            throw ValidationError.invalidMetricConfiguration
        }
        
        let intValue: Int
        
        if let int = value as? Int {
            intValue = int
        } else if let double = value as? Double {
            intValue = Int(double)
        } else if let string = value as? String {
            guard let parsed = Int(string) else {
                throw ValidationError.invalidScaleFormat(string)
            }
            intValue = parsed
        } else {
            throw ValidationError.incompatibleValueType(type(of: value), metric.type)
        }
        
        // Check range constraints
        if intValue < config.minimumValue {
            throw ValidationError.scaleBelowMinimum(intValue, config.minimumValue)
        }
        
        if intValue > config.maximumValue {
            throw ValidationError.scaleAboveMaximum(intValue, config.maximumValue)
        }
        
        return .scale(intValue)
    }
    
    private func validateBooleanValue(_ value: Any) throws -> EntryValue {
        let boolValue: Bool
        
        if let bool = value as? Bool {
            boolValue = bool
        } else if let int = value as? Int {
            boolValue = int != 0
        } else if let string = value as? String {
            let lowercased = string.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            switch lowercased {
            case "true", "yes", "1", "y", "t":
                boolValue = true
            case "false", "no", "0", "n", "f":
                boolValue = false
            default:
                throw ValidationError.invalidBooleanFormat(string)
            }
        } else {
            throw ValidationError.incompatibleValueType(type(of: value), metric.type)
        }
        
        return .boolean(boolValue)
    }
    
    private func validateTextValue(_ value: Any, allowEmpty: Bool) throws -> EntryValue {
        guard let config = metric.configuration as? TextConfiguration else {
            throw ValidationError.invalidMetricConfiguration
        }
        
        let textValue: String
        
        if let string = value as? String {
            textValue = string
        } else {
            // Convert other types to string representation
            textValue = String(describing: value)
        }
        
        let trimmed = textValue.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Check empty value
        if trimmed.isEmpty && !allowEmpty {
            throw ValidationError.textValueEmpty
        }
        
        // Check length constraints
        if trimmed.count < config.minimumLength {
            throw ValidationError.textBelowMinimumLength(trimmed.count, config.minimumLength)
        }
        
        if trimmed.count > config.maximumLength {
            throw ValidationError.textAboveMaximumLength(trimmed.count, config.maximumLength)
        }
        
        // Check pattern matching if specified
        if let pattern = config.validationPattern {
            let regex = try NSRegularExpression(pattern: pattern, options: [])
            let range = NSRange(location: 0, length: trimmed.utf16.count)
            
            if regex.firstMatch(in: trimmed, options: [], range: range) == nil {
                throw ValidationError.textDoesNotMatchPattern(trimmed, pattern)
            }
        }
        
        // Check for harmful content
        if Self.containsHarmfulContent(trimmed) {
            throw ValidationError.textContainsInvalidContent
        }
        
        return .text(trimmed)
    }
    
    private func validateDurationValue(_ value: Any) throws -> EntryValue {
        guard let config = metric.configuration as? DurationConfiguration else {
            throw ValidationError.invalidMetricConfiguration
        }
        
        let timeInterval: TimeInterval
        
        if let interval = value as? TimeInterval {
            timeInterval = interval
        } else if let double = value as? Double {
            timeInterval = TimeInterval(double)
        } else if let int = value as? Int {
            timeInterval = TimeInterval(int)
        } else if let string = value as? String {
            // Try to parse duration string (e.g., "1h 30m", "90m", "5400s")
            timeInterval = try parseDurationString(string)
        } else {
            throw ValidationError.incompatibleValueType(type(of: value), metric.type)
        }
        
        // Check for negative duration
        if timeInterval < 0 {
            throw ValidationError.negativeDuration(timeInterval)
        }
        
        // Check range constraints
        if let min = config.minimumDuration, timeInterval < min {
            throw ValidationError.durationBelowMinimum(timeInterval, min)
        }
        
        if let max = config.maximumDuration, timeInterval > max {
            throw ValidationError.durationAboveMaximum(timeInterval, max)
        }
        
        return .duration(timeInterval)
    }
    
    private func validatePhotoValue(_ value: Any) throws -> EntryValue {
        let pathValue: String
        
        if let string = value as? String {
            pathValue = string
        } else if let url = value as? URL {
            pathValue = url.path
        } else {
            throw ValidationError.incompatibleValueType(type(of: value), metric.type)
        }
        
        let trimmed = pathValue.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Photo value can be empty (not yet selected)
        if trimmed.isEmpty {
            return .photo("")
        }
        
        // Validate path format
        if !isValidPhotoPath(trimmed) {
            throw ValidationError.invalidPhotoPath(trimmed)
        }
        
        return .photo(trimmed)
    }
    
    // MARK: - Utility Methods
    
    private func validateValueTypeCompatibility(_ value: Any, for metricType: MetricType) throws {
        // This provides a first-pass type check before detailed validation
        switch metricType {
        case .numeric:
            if !(value is Double || value is Int || value is Float || value is String) {
                throw ValidationError.incompatibleValueType(type(of: value), metricType)
            }
        case .scale:
            if !(value is Int || value is Double || value is String) {
                throw ValidationError.incompatibleValueType(type(of: value), metricType)
            }
        case .boolean:
            if !(value is Bool || value is Int || value is String) {
                throw ValidationError.incompatibleValueType(type(of: value), metricType)
            }
        case .text:
            // Text can accept any type (will be converted to string)
            break
        case .duration:
            if !(value is TimeInterval || value is Double || value is Int || value is String) {
                throw ValidationError.incompatibleValueType(type(of: value), metricType)
            }
        case .photo:
            if !(value is String || value is URL) {
                throw ValidationError.incompatibleValueType(type(of: value), metricType)
            }
        }
    }
    
    private func parseDurationString(_ string: String) throws -> TimeInterval {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        // Simple patterns: "30m", "1h", "2h 30m", "3600s"
        let patterns = [
            ("^(\\d+)\\s*s(?:ec(?:onds?)?)?$", 1.0),           // seconds
            ("^(\\d+)\\s*m(?:in(?:utes?)?)?$", 60.0),          // minutes
            ("^(\\d+)\\s*h(?:ours?)?$", 3600.0),               // hours
            ("^(\\d+)\\s*d(?:ays?)?$", 86400.0)                // days
        ]
        
        // Try simple single-unit patterns
        for (pattern, multiplier) in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: trimmed, options: [], range: NSRange(location: 0, length: trimmed.utf16.count)) {
                let numberRange = match.range(at: 1)
                if let range = Range(numberRange, in: trimmed),
                   let number = Int(trimmed[range]) {
                    return TimeInterval(number) * multiplier
                }
            }
        }
        
        // Try complex pattern: "1h 30m"
        let complexPattern = "(?:(\\d+)\\s*h(?:ours?)?)?\\s*(?:(\\d+)\\s*m(?:in(?:utes?)?)?)?\\s*(?:(\\d+)\\s*s(?:ec(?:onds?)?)?)?\\s*"
        
        if let regex = try? NSRegularExpression(pattern: complexPattern),
           let match = regex.firstMatch(in: trimmed, options: [], range: NSRange(location: 0, length: trimmed.utf16.count)) {
            
            var totalSeconds: TimeInterval = 0
            
            // Hours
            if match.range(at: 1).location != NSNotFound {
                let hoursRange = match.range(at: 1)
                if let range = Range(hoursRange, in: trimmed),
                   let hours = Int(trimmed[range]) {
                    totalSeconds += TimeInterval(hours * 3600)
                }
            }
            
            // Minutes
            if match.range(at: 2).location != NSNotFound {
                let minutesRange = match.range(at: 2)
                if let range = Range(minutesRange, in: trimmed),
                   let minutes = Int(trimmed[range]) {
                    totalSeconds += TimeInterval(minutes * 60)
                }
            }
            
            // Seconds
            if match.range(at: 3).location != NSNotFound {
                let secondsRange = match.range(at: 3)
                if let range = Range(secondsRange, in: trimmed),
                   let seconds = Int(trimmed[range]) {
                    totalSeconds += TimeInterval(seconds)
                }
            }
            
            if totalSeconds > 0 {
                return totalSeconds
            }
        }
        
        // Try parsing as raw number (assume seconds)
        if let number = Double(trimmed) {
            return TimeInterval(number)
        }
        
        throw ValidationError.invalidDurationFormat(string)
    }
    
    private func isValidPhotoPath(_ path: String) -> Bool {
        // Check for valid photo file extensions
        let validExtensions = ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "heic", "heif"]
        let pathExtension = URL(fileURLWithPath: path).pathExtension.lowercased()
        
        return validExtensions.contains(pathExtension) || path.hasPrefix("file://") || path.hasPrefix("photos://")
    }
    
    private static func containsHarmfulContent(_ text: String) -> Bool {
        // Basic check for potentially harmful content
        let harmfulPatterns = [
            "<script",
            "javascript:",
            "data:text/html",
            "<?php",
            "<%",
            "{{",
            "${",
        ]
        
        let lowercased = text.lowercased()
        return harmfulPatterns.contains { lowercased.contains($0) }
    }
    
    // MARK: - Constraint Descriptions
    
    private func getNumericConstraintsDescription() -> String {
        guard let config = metric.configuration as? NumericConfiguration else { return "" }
        
        var parts: [String] = []
        
        if let min = config.minimumValue {
            parts.append("Min: \(formatNumber(min))")
        }
        
        if let max = config.maximumValue {
            parts.append("Max: \(formatNumber(max))")
        }
        
        if !config.allowsDecimals {
            parts.append("Whole numbers only")
        }
        
        if !config.unit.isEmpty {
            parts.append("Unit: \(config.unit)")
        }
        
        return parts.joined(separator: ", ")
    }
    
    private func getScaleConstraintsDescription() -> String {
        guard let config = metric.configuration as? ScaleConfiguration else { return "" }
        
        return "Scale: \(config.minimumValue) to \(config.maximumValue)"
    }
    
    private func getBooleanConstraintsDescription() -> String {
        guard let config = metric.configuration as? BooleanConfiguration else { return "" }
        
        return "\(config.trueLabel) or \(config.falseLabel)"
    }
    
    private func getTextConstraintsDescription() -> String {
        guard let config = metric.configuration as? TextConfiguration else { return "" }
        
        var parts: [String] = []
        
        if config.minimumLength > 0 {
            parts.append("Min length: \(config.minimumLength)")
        }
        
        if config.maximumLength < Constants.maxTextLength {
            parts.append("Max length: \(config.maximumLength)")
        }
        
        return parts.joined(separator: ", ")
    }
    
    private func getDurationConstraintsDescription() -> String {
        guard let config = metric.configuration as? DurationConfiguration else { return "" }
        
        var parts: [String] = []
        
        if let min = config.minimumDuration {
            parts.append("Min: \(formatDuration(min))")
        }
        
        if let max = config.maximumDuration {
            parts.append("Max: \(formatDuration(max))")
        }
        
        return parts.joined(separator: ", ")
    }
    
    private func getPhotoConstraintsDescription() -> String {
        return "Photo required"
    }
    
    private func formatNumber(_ number: Double) -> String {
        if number.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(number))
        } else {
            return String(format: "%.1f", number)
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Constants

private extension EntryInputValidator {
    enum Constants {
        static let maxNotesLength = 1000
        static let maxTextLength = 10000
    }
}

// MARK: - Validation Errors

public extension EntryInputValidator {
    enum ValidationError: LocalizedError {
        // General validation errors
        case invalidMetricConfiguration
        case incompatibleValueType(Any.Type, MetricType)
        
        // Timestamp validation errors
        case timestampTooFarInFuture(Date)
        case timestampTooFarInPast(Date)
        
        // Notes validation errors
        case notesTooLong(Int, Int)
        case notesContainInvalidContent
        
        // Numeric validation errors
        case invalidNumericFormat(String)
        case invalidNumericValue(String)
        case decimalsNotAllowed(Double)
        case valueBelowMinimum(Double, Double)
        case valueAboveMaximum(Double, Double)
        
        // Scale validation errors
        case invalidScaleFormat(String)
        case scaleBelowMinimum(Int, Int)
        case scaleAboveMaximum(Int, Int)
        
        // Boolean validation errors
        case invalidBooleanFormat(String)
        
        // Text validation errors
        case textValueEmpty
        case textBelowMinimumLength(Int, Int)
        case textAboveMaximumLength(Int, Int)
        case textDoesNotMatchPattern(String, String)
        case textContainsInvalidContent
        
        // Duration validation errors
        case invalidDurationFormat(String)
        case negativeDuration(TimeInterval)
        case durationBelowMinimum(TimeInterval, TimeInterval)
        case durationAboveMaximum(TimeInterval, TimeInterval)
        
        // Photo validation errors
        case invalidPhotoPath(String)
        
        public var errorDescription: String? {
            switch self {
            case .invalidMetricConfiguration:
                return "Invalid metric configuration"
            case .incompatibleValueType(let type, let metricType):
                return "Value of type \(type) is not compatible with \(metricType.displayName) metric"
            case .timestampTooFarInFuture(let date):
                return "Timestamp cannot be more than 5 minutes in the future (\(date))"
            case .timestampTooFarInPast(let date):
                return "Timestamp cannot be more than 1 year in the past (\(date))"
            case .notesTooLong(let length, let maxLength):
                return "Notes are too long (\(length) characters, max \(maxLength))"
            case .notesContainInvalidContent:
                return "Notes contain invalid or potentially harmful content"
            case .invalidNumericFormat(let string):
                return "'\(string)' is not a valid number"
            case .invalidNumericValue(let value):
                return "Invalid numeric value: \(value)"
            case .decimalsNotAllowed(let value):
                return "Decimal values are not allowed, got \(value)"
            case .valueBelowMinimum(let value, let min):
                return "Value \(value) is below minimum \(min)"
            case .valueAboveMaximum(let value, let max):
                return "Value \(value) is above maximum \(max)"
            case .invalidScaleFormat(let string):
                return "'\(string)' is not a valid scale value"
            case .scaleBelowMinimum(let value, let min):
                return "Scale value \(value) is below minimum \(min)"
            case .scaleAboveMaximum(let value, let max):
                return "Scale value \(value) is above maximum \(max)"
            case .invalidBooleanFormat(let string):
                return "'\(string)' is not a valid boolean value (use true/false, yes/no, 1/0)"
            case .textValueEmpty:
                return "Text value cannot be empty"
            case .textBelowMinimumLength(let length, let min):
                return "Text is too short (\(length) characters, minimum \(min))"
            case .textAboveMaximumLength(let length, let max):
                return "Text is too long (\(length) characters, maximum \(max))"
            case .textDoesNotMatchPattern(let text, let pattern):
                return "Text '\(text)' does not match required pattern"
            case .textContainsInvalidContent:
                return "Text contains invalid or potentially harmful content"
            case .invalidDurationFormat(let string):
                return "'\(string)' is not a valid duration format (use formats like '30m', '1h 30m', or '3600s')"
            case .negativeDuration(let duration):
                return "Duration cannot be negative (\(duration) seconds)"
            case .durationBelowMinimum(let duration, let min):
                return "Duration \(duration) is below minimum \(min)"
            case .durationAboveMaximum(let duration, let max):
                return "Duration \(duration) is above maximum \(max)"
            case .invalidPhotoPath(let path):
                return "Invalid photo path: \(path)"
            }
        }
        
        /// User-friendly error message for display in UI
        public var userFriendlyDescription: String {
            switch self {
            case .invalidNumericFormat:
                return "Please enter a valid number"
            case .decimalsNotAllowed:
                return "Please enter a whole number"
            case .valueBelowMinimum(_, let min):
                return "Value must be at least \(min)"
            case .valueAboveMaximum(_, let max):
                return "Value cannot exceed \(max)"
            case .invalidScaleFormat:
                return "Please select a valid scale value"
            case .scaleBelowMinimum(_, let min):
                return "Please select at least \(min)"
            case .scaleAboveMaximum(_, let max):
                return "Please select at most \(max)"
            case .invalidBooleanFormat:
                return "Please select yes or no"
            case .textValueEmpty:
                return "Please enter some text"
            case .textBelowMinimumLength(_, let min):
                return "Please enter at least \(min) characters"
            case .textAboveMaximumLength(_, let max):
                return "Text cannot exceed \(max) characters"
            case .invalidDurationFormat:
                return "Please enter a valid duration (e.g., '30m' or '1h 30m')"
            case .negativeDuration:
                return "Duration cannot be negative"
            case .durationBelowMinimum:
                return "Duration is too short"
            case .durationAboveMaximum:
                return "Duration is too long"
            case .timestampTooFarInFuture:
                return "Time cannot be in the future"
            case .timestampTooFarInPast:
                return "Time cannot be more than a year ago"
            case .notesTooLong(_, let max):
                return "Notes cannot exceed \(max) characters"
            default:
                return errorDescription ?? "Invalid input"
            }
        }
    }
}