//
//  ParseResult.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Result of natural language processing on voice input
public struct ParseResult {
    
    // MARK: - Properties
    
    /// Unique identifier for this parse result
    public let id: UUID
    
    /// Original input text that was processed
    public let originalText: String
    
    /// Preprocessed/cleaned text that was analyzed
    public let processedText: String
    
    /// Overall confidence score of the parsing (0.0 to 1.0)
    public let confidence: Float
    
    /// Whether the parsing was successful
    public let isSuccessful: Bool
    
    /// Extracted metrics and their values
    public let extractedMetrics: [ExtractedMetric]
    
    /// Time expressions found in the input
    public let timeExpressions: [TimeExpression]
    
    /// Any ambiguities or uncertainties in the parsing
    public let ambiguities: [ParseAmbiguity]
    
    /// Errors encountered during parsing
    public let errors: [ParseError]
    
    /// Processing timestamp
    public let timestamp: Date
    
    /// Processing duration in seconds
    public let processingDuration: TimeInterval
    
    /// Metadata about the parsing process
    public let metadata: ParseMetadata
    
    // MARK: - Initialization
    
    public init(
        id: UUID = UUID(),
        originalText: String,
        processedText: String,
        confidence: Float,
        isSuccessful: Bool,
        extractedMetrics: [ExtractedMetric] = [],
        timeExpressions: [TimeExpression] = [],
        ambiguities: [ParseAmbiguity] = [],
        errors: [ParseError] = [],
        timestamp: Date = Date(),
        processingDuration: TimeInterval = 0.0,
        metadata: ParseMetadata = ParseMetadata()
    ) {
        self.id = id
        self.originalText = originalText
        self.processedText = processedText
        self.confidence = confidence
        self.isSuccessful = isSuccessful
        self.extractedMetrics = extractedMetrics
        self.timeExpressions = timeExpressions
        self.ambiguities = ambiguities
        self.errors = errors
        self.timestamp = timestamp
        self.processingDuration = processingDuration
        self.metadata = metadata
    }
}

// MARK: - Extracted Metric

/// Represents a metric value extracted from natural language input
public struct ExtractedMetric {
    /// Unique identifier
    public let id: UUID
    
    /// Name of the metric (may be inferred)
    public let metricName: String
    
    /// Type of the metric
    public let metricType: MetricType
    
    /// Extracted value (type depends on metric type)
    public let value: Any
    
    /// Confidence score for this extraction (0.0 to 1.0)
    public let confidence: Float
    
    /// Pattern that was used to extract this metric
    public let matchedPattern: VoicePattern?
    
    /// Raw text that was matched for this metric
    public let matchedText: String
    
    /// Position in the original text where this metric was found
    public let textRange: NSRange
    
    /// Unit of measurement (if applicable)
    public let unit: String?
    
    /// Additional context or qualifiers
    public let qualifiers: [String]
    
    public init(
        id: UUID = UUID(),
        metricName: String,
        metricType: MetricType,
        value: Any,
        confidence: Float,
        matchedPattern: VoicePattern? = nil,
        matchedText: String,
        textRange: NSRange,
        unit: String? = nil,
        qualifiers: [String] = []
    ) {
        self.id = id
        self.metricName = metricName
        self.metricType = metricType
        self.value = value
        self.confidence = confidence
        self.matchedPattern = matchedPattern
        self.matchedText = matchedText
        self.textRange = textRange
        self.unit = unit
        self.qualifiers = qualifiers
    }
    
    /// Get the value formatted as a display string
    public var displayValue: String {
        switch metricType {
        case .numeric:
            if let numValue = value as? Double {
                let format = numValue.truncatingRemainder(dividingBy: 1) == 0 ? "%.0f" : "%.1f"
                let valueStr = String(format: format, numValue)
                return unit != nil ? "\(valueStr) \(unit!)" : valueStr
            }
        case .scale:
            if let intValue = value as? Int {
                return "\(intValue)"
            }
        case .boolean:
            if let boolValue = value as? Bool {
                return boolValue ? "Yes" : "No"
            }
        case .duration:
            if let timeInterval = value as? TimeInterval {
                return formatDuration(timeInterval)
            }
        case .text:
            if let stringValue = value as? String {
                return stringValue
            }
        case .photo:
            return "Photo"
        }
        return "Unknown"
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Time Expression

/// Represents a time reference found in the input
public struct TimeExpression {
    /// Unique identifier
    public let id: UUID
    
    /// Original text of the time expression
    public let originalText: String
    
    /// Resolved date/time (if possible)
    public let resolvedDate: Date?
    
    /// Type of time expression
    public let type: TimeExpressionType
    
    /// Confidence in the time resolution (0.0 to 1.0)
    public let confidence: Float
    
    /// Whether this is a relative time expression
    public let isRelative: Bool
    
    public init(
        id: UUID = UUID(),
        originalText: String,
        resolvedDate: Date? = nil,
        type: TimeExpressionType,
        confidence: Float,
        isRelative: Bool = true
    ) {
        self.id = id
        self.originalText = originalText
        self.resolvedDate = resolvedDate
        self.type = type
        self.confidence = confidence
        self.isRelative = isRelative
    }
}

/// Types of time expressions that can be recognized
public enum TimeExpressionType: String, Codable, CaseIterable {
    case thisMorning = "this_morning"
    case thisAfternoon = "this_afternoon"
    case thisEvening = "this_evening"
    case today = "today"
    case yesterday = "yesterday"
    case lastNight = "last_night"
    case anHourAgo = "an_hour_ago"
    case earlierToday = "earlier_today"
    case rightNow = "right_now"
    case specific = "specific" // e.g., "at 3 PM"
    
    public var description: String {
        switch self {
        case .thisMorning: return "This morning"
        case .thisAfternoon: return "This afternoon"
        case .thisEvening: return "This evening"
        case .today: return "Today"
        case .yesterday: return "Yesterday"
        case .lastNight: return "Last night"
        case .anHourAgo: return "An hour ago"
        case .earlierToday: return "Earlier today"
        case .rightNow: return "Right now"
        case .specific: return "Specific time"
        }
    }
}

// MARK: - Parse Ambiguity

/// Represents an ambiguity or uncertainty in parsing
public struct ParseAmbiguity {
    /// Unique identifier
    public let id: UUID
    
    /// Description of the ambiguity
    public let description: String
    
    /// Type of ambiguity
    public let type: AmbiguityType
    
    /// Possible interpretations
    public let possibleInterpretations: [String]
    
    /// Confidence in the chosen interpretation
    public let resolutionConfidence: Float
    
    /// The interpretation that was chosen
    public let chosenInterpretation: String?
    
    public init(
        id: UUID = UUID(),
        description: String,
        type: AmbiguityType,
        possibleInterpretations: [String],
        resolutionConfidence: Float = 0.5,
        chosenInterpretation: String? = nil
    ) {
        self.id = id
        self.description = description
        self.type = type
        self.possibleInterpretations = possibleInterpretations
        self.resolutionConfidence = resolutionConfidence
        self.chosenInterpretation = chosenInterpretation
    }
}

/// Types of parsing ambiguities
public enum AmbiguityType: String, Codable, CaseIterable {
    case metricName = "metric_name"
    case metricValue = "metric_value"
    case timeReference = "time_reference"
    case unit = "unit"
    case multipleMetrics = "multiple_metrics"
    
    public var description: String {
        switch self {
        case .metricName: return "Unclear which metric is being referenced"
        case .metricValue: return "Ambiguous metric value"
        case .timeReference: return "Unclear time reference"
        case .unit: return "Ambiguous unit of measurement"
        case .multipleMetrics: return "Multiple possible metric interpretations"
        }
    }
}

// MARK: - Parse Error

/// Represents an error that occurred during parsing
public struct ParseError {
    /// Unique identifier
    public let id: UUID
    
    /// Error message
    public let message: String
    
    /// Type of error
    public let type: ParseErrorType
    
    /// Severity level
    public let severity: ErrorSeverity
    
    /// Position in text where error occurred (if applicable)
    public let textRange: NSRange?
    
    /// Underlying system error (if applicable)
    public let underlyingError: Error?
    
    public init(
        id: UUID = UUID(),
        message: String,
        type: ParseErrorType,
        severity: ErrorSeverity = .medium,
        textRange: NSRange? = nil,
        underlyingError: Error? = nil
    ) {
        self.id = id
        self.message = message
        self.type = type
        self.severity = severity
        self.textRange = textRange
        self.underlyingError = underlyingError
    }
}

/// Types of parsing errors
public enum ParseErrorType: String, Codable, CaseIterable {
    case noPatternMatch = "no_pattern_match"
    case invalidValue = "invalid_value"
    case regexError = "regex_error"
    case valueOutOfRange = "value_out_of_range"
    case unsupportedMetricType = "unsupported_metric_type"
    case preprocessing = "preprocessing"
    case timeout = "timeout"
    
    public var description: String {
        switch self {
        case .noPatternMatch: return "No matching patterns found"
        case .invalidValue: return "Invalid value format"
        case .regexError: return "Regular expression error"
        case .valueOutOfRange: return "Value outside valid range"
        case .unsupportedMetricType: return "Unsupported metric type"
        case .preprocessing: return "Text preprocessing error"
        case .timeout: return "Processing timeout"
        }
    }
}

/// Error severity levels
public enum ErrorSeverity: String, Codable, CaseIterable {
    case low = "low"
    case medium = "medium"
    case high = "high"
    case critical = "critical"
    
    public var description: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        case .critical: return "Critical"
        }
    }
}

// MARK: - Parse Metadata

/// Metadata about the parsing process
public struct ParseMetadata {
    /// Version of the NLP processor used
    public let processorVersion: String
    
    /// Number of patterns tested
    public let patternsEvaluated: Int
    
    /// Preprocessing steps applied
    public let preprocessingSteps: [String]
    
    /// Performance metrics
    public let performanceMetrics: [String: Double]
    
    /// Locale used for processing
    public let locale: Locale
    
    /// Whether fallback processing was used
    public let usedFallback: Bool
    
    public init(
        processorVersion: String = "1.0.0",
        patternsEvaluated: Int = 0,
        preprocessingSteps: [String] = [],
        performanceMetrics: [String: Double] = [:],
        locale: Locale = Locale.current,
        usedFallback: Bool = false
    ) {
        self.processorVersion = processorVersion
        self.patternsEvaluated = patternsEvaluated
        self.preprocessingSteps = preprocessingSteps
        self.performanceMetrics = performanceMetrics
        self.locale = locale
        self.usedFallback = usedFallback
    }
}

// MARK: - Convenience Methods

public extension ParseResult {
    
    /// Whether the result has any extracted metrics
    var hasMetrics: Bool {
        return !extractedMetrics.isEmpty
    }
    
    /// Whether the result has any errors
    var hasErrors: Bool {
        return !errors.isEmpty
    }
    
    /// Whether the result has any ambiguities
    var hasAmbiguities: Bool {
        return !ambiguities.isEmpty
    }
    
    /// Get metrics of a specific type
    func metrics(ofType type: MetricType) -> [ExtractedMetric] {
        return extractedMetrics.filter { $0.metricType == type }
    }
    
    /// Get the highest confidence metric
    var highestConfidenceMetric: ExtractedMetric? {
        return extractedMetrics.max { $0.confidence < $1.confidence }
    }
    
    /// Get critical errors (those that prevent successful parsing)
    var criticalErrors: [ParseError] {
        return errors.filter { $0.severity == .critical }
    }
    
    /// Summary description for debugging
    var summary: String {
        var parts: [String] = []
        
        if isSuccessful {
            parts.append("✓ Successful")
        } else {
            parts.append("✗ Failed")
        }
        
        parts.append("Confidence: \(String(format: "%.1f%%", confidence * 100))")
        parts.append("Metrics: \(extractedMetrics.count)")
        
        if hasErrors {
            parts.append("Errors: \(errors.count)")
        }
        
        if hasAmbiguities {
            parts.append("Ambiguities: \(ambiguities.count)")
        }
        
        return parts.joined(separator: ", ")
    }
}

// MARK: - Codable Conformance

extension ParseResult: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, originalText, processedText, confidence, isSuccessful
        case extractedMetrics, timeExpressions, ambiguities, errors
        case timestamp, processingDuration, metadata
    }
}

extension ExtractedMetric: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, metricName, metricType, confidence
        case matchedText, textRange, unit, qualifiers
        case valueData, valueType // For encoding Any value
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(UUID.self, forKey: .id)
        metricName = try container.decode(String.self, forKey: .metricName)
        metricType = try container.decode(MetricType.self, forKey: .metricType)
        confidence = try container.decode(Float.self, forKey: .confidence)
        matchedText = try container.decode(String.self, forKey: .matchedText)
        unit = try container.decodeIfPresent(String.self, forKey: .unit)
        qualifiers = try container.decode([String].self, forKey: .qualifiers)
        
        // Decode text range
        let rangeData = try container.decode(Data.self, forKey: .textRange)
        textRange = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSValue.self, from: rangeData)?.rangeValue ?? NSRange(location: 0, length: 0)
        
        // Decode value based on type
        let valueType = try container.decode(String.self, forKey: .valueType)
        let valueData = try container.decode(Data.self, forKey: .valueData)
        
        switch valueType {
        case "Double":
            value = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSNumber.self, from: valueData)?.doubleValue ?? 0.0
        case "Int":
            value = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSNumber.self, from: valueData)?.intValue ?? 0
        case "Bool":
            value = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSNumber.self, from: valueData)?.boolValue ?? false
        case "String":
            value = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSString.self, from: valueData) as String? ?? ""
        case "TimeInterval":
            value = try NSKeyedUnarchiver.unarchivedObject(ofClass: NSNumber.self, from: valueData)?.doubleValue ?? 0.0
        default:
            value = ""
        }
        
        // Note: matchedPattern is not decoded as it's optional and complex
        matchedPattern = nil
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(id, forKey: .id)
        try container.encode(metricName, forKey: .metricName)
        try container.encode(metricType, forKey: .metricType)
        try container.encode(confidence, forKey: .confidence)
        try container.encode(matchedText, forKey: .matchedText)
        try container.encodeIfPresent(unit, forKey: .unit)
        try container.encode(qualifiers, forKey: .qualifiers)
        
        // Encode text range
        let rangeValue = NSValue(range: textRange)
        let rangeData = try NSKeyedArchiver.archivedData(withRootObject: rangeValue, requiringSecureCoding: false)
        try container.encode(rangeData, forKey: .textRange)
        
        // Encode value with type information
        var valueType: String
        var valueData: Data
        
        if let doubleValue = value as? Double {
            valueType = "Double"
            valueData = try NSKeyedArchiver.archivedData(withRootObject: NSNumber(value: doubleValue), requiringSecureCoding: false)
        } else if let intValue = value as? Int {
            valueType = "Int"
            valueData = try NSKeyedArchiver.archivedData(withRootObject: NSNumber(value: intValue), requiringSecureCoding: false)
        } else if let boolValue = value as? Bool {
            valueType = "Bool"
            valueData = try NSKeyedArchiver.archivedData(withRootObject: NSNumber(value: boolValue), requiringSecureCoding: false)
        } else if let stringValue = value as? String {
            valueType = "String"
            valueData = try NSKeyedArchiver.archivedData(withRootObject: stringValue as NSString, requiringSecureCoding: false)
        } else if let timeInterval = value as? TimeInterval {
            valueType = "TimeInterval"
            valueData = try NSKeyedArchiver.archivedData(withRootObject: NSNumber(value: timeInterval), requiringSecureCoding: false)
        } else {
            valueType = "String"
            valueData = try NSKeyedArchiver.archivedData(withRootObject: "" as NSString, requiringSecureCoding: false)
        }
        
        try container.encode(valueType, forKey: .valueType)
        try container.encode(valueData, forKey: .valueData)
    }
}

extension TimeExpression: Codable {}
extension ParseAmbiguity: Codable {}
extension ParseError: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, message, type, severity, textRange
        // Note: underlyingError is not encoded as it's not easily serializable
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(UUID.self, forKey: .id)
        message = try container.decode(String.self, forKey: .message)
        type = try container.decode(ParseErrorType.self, forKey: .type)
        severity = try container.decode(ErrorSeverity.self, forKey: .severity)
        
        if let range = try container.decodeIfPresent(String.self, forKey: .textRange) {
            // Parse NSRange from string representation
            let components = range.components(separatedBy: ",")
            if components.count == 2,
               let location = Int(components[0]),
               let length = Int(components[1]) {
                textRange = NSRange(location: location, length: length)
            } else {
                textRange = nil
            }
        } else {
            textRange = nil
        }
        
        underlyingError = nil // Cannot decode Error types
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(id, forKey: .id)
        try container.encode(message, forKey: .message)
        try container.encode(type, forKey: .type)
        try container.encode(severity, forKey: .severity)
        
        if let range = textRange {
            let rangeString = "\(range.location),\(range.length)"
            try container.encode(rangeString, forKey: .textRange)
        }
        
        // underlyingError is intentionally not encoded
    }
}
extension ParseMetadata: Codable {
    private enum CodingKeys: String, CodingKey {
        case processorVersion, patternsEvaluated, preprocessingSteps
        case performanceMetrics, locale, usedFallback
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        processorVersion = try container.decode(String.self, forKey: .processorVersion)
        patternsEvaluated = try container.decode(Int.self, forKey: .patternsEvaluated)
        preprocessingSteps = try container.decode([String].self, forKey: .preprocessingSteps)
        performanceMetrics = try container.decode([String: Double].self, forKey: .performanceMetrics)
        
        let localeIdentifier = try container.decode(String.self, forKey: .locale)
        locale = Locale(identifier: localeIdentifier)
        
        usedFallback = try container.decode(Bool.self, forKey: .usedFallback)
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(processorVersion, forKey: .processorVersion)
        try container.encode(patternsEvaluated, forKey: .patternsEvaluated)
        try container.encode(preprocessingSteps, forKey: .preprocessingSteps)
        try container.encode(performanceMetrics, forKey: .performanceMetrics)
        try container.encode(locale.identifier, forKey: .locale)
        try container.encode(usedFallback, forKey: .usedFallback)
    }
}

// MARK: - Identifiable

extension ParseResult: Identifiable {}
extension ExtractedMetric: Identifiable {}
extension TimeExpression: Identifiable {}
extension ParseAmbiguity: Identifiable {}
extension ParseError: Identifiable {}