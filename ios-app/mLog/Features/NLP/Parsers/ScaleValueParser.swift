//
//  ScaleValueParser.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Parser for extracting scale/rating values from natural language text
public struct ScaleValueParser {
    
    // MARK: - Configuration
    
    /// Configuration for scale parsing
    public struct Configuration {
        /// Default scale range (e.g., 1-10, 1-5)
        public let defaultScaleRange: ClosedRange<Int>
        
        /// Whether to parse qualitative descriptors (e.g., "good", "excellent")
        public let parseQualitativeDescriptors: Bool
        
        /// Whether to parse comparative terms (e.g., "better", "worse")
        public let parseComparativeTerms: Bool
        
        /// Whether to parse "out of" expressions (e.g., "7 out of 10")
        public let parseOutOfExpressions: Bool
        
        /// Whether to parse percentage-based scales
        public let parsePercentageScales: Bool
        
        /// Custom mappings for qualitative terms to numeric values
        public let customQualitativeMappings: [String: Int]
        
        /// Locale for parsing
        public let locale: Locale
        
        public init(
            defaultScaleRange: ClosedRange<Int> = 1...10,
            parseQualitativeDescriptors: Bool = true,
            parseComparativeTerms: Bool = true,
            parseOutOfExpressions: Bool = true,
            parsePercentageScales: Bool = false,
            customQualitativeMappings: [String: Int] = [:],
            locale: Locale = Locale.current
        ) {
            self.defaultScaleRange = defaultScaleRange
            self.parseQualitativeDescriptors = parseQualitativeDescriptors
            self.parseComparativeTerms = parseComparativeTerms
            self.parseOutOfExpressions = parseOutOfExpressions
            self.parsePercentageScales = parsePercentageScales
            self.customQualitativeMappings = customQualitativeMappings
            self.locale = locale
        }
        
        public static let `default` = Configuration()
        
        public static let fivePoint = Configuration(
            defaultScaleRange: 1...5,
            parseQualitativeDescriptors: true,
            parseComparativeTerms: true,
            parseOutOfExpressions: true,
            parsePercentageScales: false
        )
        
        public static let tenPoint = Configuration(
            defaultScaleRange: 1...10,
            parseQualitativeDescriptors: true,
            parseComparativeTerms: true,
            parseOutOfExpressions: true,
            parsePercentageScales: false
        )
        
        public static let strict = Configuration(
            parseQualitativeDescriptors: false,
            parseComparativeTerms: false,
            parseOutOfExpressions: true,
            parsePercentageScales: false
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    
    // Predefined qualitative mappings for different scale ranges
    private let qualitativeDescriptors: [String: (oneToFive: Int, oneToTen: Int)] = [
        // Positive descriptors
        "excellent": (5, 10),
        "perfect": (5, 10),
        "outstanding": (5, 10),
        "amazing": (5, 10),
        "fantastic": (5, 10),
        "wonderful": (5, 10),
        "superb": (5, 10),
        
        "great": (4, 8),
        "very good": (4, 8),
        "really good": (4, 8),
        "good": (4, 7),
        "pretty good": (4, 7),
        "nice": (3, 6),
        "fine": (3, 6),
        
        "okay": (3, 5),
        "ok": (3, 5),
        "alright": (3, 5),
        "decent": (3, 6),
        "average": (3, 5),
        "fair": (3, 5),
        "moderate": (3, 5),
        "so-so": (2, 4),
        
        // Negative descriptors
        "poor": (2, 3),
        "bad": (2, 3),
        "not good": (2, 3),
        "not great": (2, 4),
        "meh": (2, 4),
        "below average": (2, 3),
        
        "very bad": (1, 2),
        "terrible": (1, 1),
        "awful": (1, 1),
        "horrible": (1, 1),
        "worst": (1, 1),
        "extremely bad": (1, 1),
        
        // Energy/mood specific
        "energized": (5, 9),
        "high energy": (5, 9),
        "very energetic": (5, 9),
        "pumped": (4, 8),
        "active": (4, 7),
        "alert": (4, 7),
        "tired": (2, 3),
        "exhausted": (1, 2),
        "drained": (1, 2),
        "low energy": (1, 2),
        "sluggish": (2, 3),
        
        // Mood specific
        "happy": (4, 8),
        "very happy": (5, 9),
        "joyful": (5, 9),
        "content": (4, 7),
        "satisfied": (4, 7),
        "peaceful": (4, 7),
        "calm": (3, 6),
        "neutral": (3, 5),
        "sad": (2, 3),
        "very sad": (1, 2),
        "depressed": (1, 2),
        "angry": (2, 3),
        "frustrated": (2, 3),
        "anxious": (2, 3),
        "stressed": (2, 3)
    ]
    
    // MARK: - Initialization
    
    public init(configuration: Configuration = .default) {
        self.configuration = configuration
    }
    
    // MARK: - Public Methods
    
    /// Parse scale value from text with confidence score
    public func parseValue(from text: String, scaleRange: ClosedRange<Int>? = nil) -> ScaleParseResult {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let targetRange = scaleRange ?? configuration.defaultScaleRange
        
        guard !cleanedText.isEmpty else {
            return ScaleParseResult(
                originalText: text,
                parsedValue: nil,
                scaleRange: targetRange,
                confidence: 0.0,
                parseMethod: .none,
                warnings: ["Empty input text"]
            )
        }
        
        var warnings: [String] = []
        var bestResult: (value: Int, confidence: Float, method: ScaleParseMethod)?
        
        // Try different parsing methods in order of confidence
        let parseMethods: [(method: ScaleParseMethod, parser: (String, ClosedRange<Int>) -> (Int?, Float))] = [
            (.outOfExpression, parseOutOfExpression),
            (.directNumeric, parseDirectNumeric),
            (.qualitativeDescriptor, parseQualitativeDescriptor),
            (.percentageScale, parsePercentageScale),
            (.comparativeTerms, parseComparativeTerms)
        ]
        
        for (method, parser) in parseMethods {
            let (value, confidence) = parser(cleanedText, targetRange)
            
            if let value = value, confidence > 0 {
                if bestResult == nil || confidence > bestResult!.confidence {
                    bestResult = (value, confidence, method)
                }
            }
        }
        
        // Validate result
        if let result = bestResult {
            let (validatedValue, validationWarnings) = validateValue(result.value, range: targetRange)
            warnings.append(contentsOf: validationWarnings)
            
            return ScaleParseResult(
                originalText: text,
                parsedValue: validatedValue,
                scaleRange: targetRange,
                confidence: result.confidence,
                parseMethod: result.method,
                warnings: warnings
            )
        }
        
        return ScaleParseResult(
            originalText: text,
            parsedValue: nil,
            scaleRange: targetRange,
            confidence: 0.0,
            parseMethod: .none,
            warnings: warnings + ["No scale value found in text"]
        )
    }
    
    /// Parse multiple scale values from text
    public func parseValues(from text: String, scaleRange: ClosedRange<Int>? = nil) -> [ScaleParseResult] {
        let segments = splitIntoScaleSegments(text)
        
        return segments.compactMap { segment in
            let result = parseValue(from: segment, scaleRange: scaleRange)
            return result.parsedValue != nil ? result : nil
        }
    }
    
    /// Check if text likely contains a scale value
    public func containsScaleValue(_ text: String) -> Bool {
        let result = parseValue(from: text)
        return result.parsedValue != nil && result.confidence > 0.3
    }
    
    /// Get suggested scale range based on text content
    public func suggestScaleRange(for text: String) -> ClosedRange<Int> {
        let cleanedText = text.lowercased()
        
        // Look for explicit range indicators
        let rangePatterns = [
            (#"(\d+)\s+(?:to|through|-|–|—)\s+(\d+)"#, nil),
            (#"out\s+of\s+(\d+)"#, { (match: NSTextCheckingResult, text: String) -> ClosedRange<Int>? in
                let maxText = String(text[Range(match.range(at: 1), in: text)!])
                if let max = Int(maxText), max >= 2 {
                    return 1...max
                }
                return nil
            }),
            (#"scale\s+of\s+(\d+)"#, { (match: NSTextCheckingResult, text: String) -> ClosedRange<Int>? in
                let maxText = String(text[Range(match.range(at: 1), in: text)!])
                if let max = Int(maxText), max >= 2 {
                    return 1...max
                }
                return nil
            })
        ]
        
        for (pattern, extractor) in rangePatterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: cleanedText, range: NSRange(cleanedText.startIndex..., in: cleanedText)) {
                
                if let extractor = extractor {
                    if let range = extractor(match, cleanedText) {
                        return range
                    }
                } else {
                    // Default range extraction
                    if match.numberOfRanges >= 3 {
                        let minText = String(cleanedText[Range(match.range(at: 1), in: cleanedText)!])
                        let maxText = String(cleanedText[Range(match.range(at: 2), in: cleanedText)!])
                        
                        if let min = Int(minText), let max = Int(maxText), max > min {
                            return min...max
                        }
                    }
                }
            }
        }
        
        return configuration.defaultScaleRange
    }
    
    // MARK: - Private Parsing Methods
    
    private func parseDirectNumeric(_ text: String, scaleRange: ClosedRange<Int>) -> (Int?, Float) {
        // Try parsing direct numeric values
        let numericPatterns = [
            #"^(\d+)$"#,                                      // Just a number: "7"
            #"^(\d+)\s*(?:/\d+|point|\.)?$"#,                // Number with optional scale: "7/10", "7."
            #"(?:^|\s)(\d+)(?:\s|$)"#,                       // Number in context: "mood is 7"
            #"(?:rate|rating|score|level|scale)(?:\s+(?:is|was|of))?\s+(\d+)"# // With scale keywords
        ]
        
        for pattern in numericPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let valueText = String(text[Range(match.range(at: 1), in: text)!])
                if let value = Int(valueText) {
                    let confidence: Float = scaleRange.contains(value) ? 0.9 : 0.6
                    return (value, confidence)
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseOutOfExpression(_ text: String, scaleRange: ClosedRange<Int>) -> (Int?, Float) {
        guard configuration.parseOutOfExpressions else { return (nil, 0.0) }
        
        let outOfPatterns = [
            #"(\d+)\s+(?:out\s+of|/|of)\s+(\d+)"#,           // "7 out of 10", "7/10", "7 of 10"
            #"(\d+)\s+on\s+a\s+scale\s+of\s+(\d+)"#,        // "7 on a scale of 10"
            #"(\d+)\s+on\s+(\d+)"#                           // "7 on 10"
        ]
        
        for pattern in outOfPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let valueText = String(text[Range(match.range(at: 1), in: text)!])
                let maxText = String(text[Range(match.range(at: 2), in: text)!])
                
                if let value = Int(valueText), let max = Int(maxText), max > 0 {
                    // Convert to target scale if necessary
                    let normalizedValue = normalizeToScale(value: value, fromScale: 1...max, toScale: scaleRange)
                    return (normalizedValue, 0.95) // High confidence for "out of" expressions
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseQualitativeDescriptor(_ text: String, scaleRange: ClosedRange<Int>) -> (Int?, Float) {
        guard configuration.parseQualitativeDescriptors else { return (nil, 0.0) }
        
        // Check custom mappings first
        for (term, value) in configuration.customQualitativeMappings {
            if text.contains(term.lowercased()) {
                let normalizedValue = normalizeToScale(value: value, fromScale: configuration.defaultScaleRange, toScale: scaleRange)
                return (normalizedValue, 0.85)
            }
        }
        
        // Check predefined descriptors
        for (descriptor, values) in qualitativeDescriptors {
            if text.contains(descriptor) {
                let sourceValue = scaleRange.count <= 5 ? values.oneToFive : values.oneToTen
                let sourceRange = scaleRange.count <= 5 ? 1...5 : 1...10
                let normalizedValue = normalizeToScale(value: sourceValue, fromScale: sourceRange, toScale: scaleRange)
                
                return (normalizedValue, 0.8)
            }
        }
        
        // Handle intensity modifiers
        let intensityModifiers = [
            ("very", 1.2),
            ("really", 1.15),
            ("extremely", 1.3),
            ("incredibly", 1.3),
            ("quite", 1.1),
            ("pretty", 1.05),
            ("somewhat", 0.9),
            ("a bit", 0.85),
            ("slightly", 0.8),
            ("kind of", 0.9),
            ("sort of", 0.9)
        ]
        
        for (modifier, multiplier) in intensityModifiers {
            if text.contains(modifier) {
                // Find base descriptor after removing modifier
                let modifiedText = text.replacingOccurrences(of: modifier, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                
                for (descriptor, values) in qualitativeDescriptors {
                    if modifiedText.contains(descriptor) {
                        let baseValue = scaleRange.count <= 5 ? values.oneToFive : values.oneToTen
                        let sourceRange = scaleRange.count <= 5 ? 1...5 : 1...10
                        let modifiedValue = min(max(Int(Double(baseValue) * multiplier), sourceRange.lowerBound), sourceRange.upperBound)
                        let normalizedValue = normalizeToScale(value: modifiedValue, fromScale: sourceRange, toScale: scaleRange)
                        
                        return (normalizedValue, 0.75) // Lower confidence due to intensity modification
                    }
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parsePercentageScale(_ text: String, scaleRange: ClosedRange<Int>) -> (Int?, Float) {
        guard configuration.parsePercentageScales else { return (nil, 0.0) }
        
        let percentagePatterns = [
            #"(\d+)%"#,
            #"(\d+)\s*percent"#
        ]
        
        for pattern in percentagePatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let percentText = String(text[Range(match.range(at: 1), in: text)!])
                if let percent = Int(percentText), percent >= 0 && percent <= 100 {
                    // Convert percentage to scale value
                    let scaleValue = Int(round(Double(percent) / 100.0 * Double(scaleRange.count - 1))) + scaleRange.lowerBound
                    return (scaleValue, 0.7)
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseComparativeTerms(_ text: String, scaleRange: ClosedRange<Int>) -> (Int?, Float) {
        guard configuration.parseComparativeTerms else { return (nil, 0.0) }
        
        let comparativeTerms = [
            // Positive comparatives
            "better": scaleRange.upperBound - 1,
            "much better": scaleRange.upperBound,
            "best": scaleRange.upperBound,
            "higher": scaleRange.upperBound - 1,
            "improved": scaleRange.upperBound - 1,
            
            // Negative comparatives
            "worse": scaleRange.lowerBound + 1,
            "much worse": scaleRange.lowerBound,
            "worst": scaleRange.lowerBound,
            "lower": scaleRange.lowerBound + 1,
            "declined": scaleRange.lowerBound + 1,
            
            // Neutral
            "same": (scaleRange.lowerBound + scaleRange.upperBound) / 2,
            "unchanged": (scaleRange.lowerBound + scaleRange.upperBound) / 2,
            "similar": (scaleRange.lowerBound + scaleRange.upperBound) / 2
        ]
        
        for (term, value) in comparativeTerms {
            if text.contains(term) {
                return (value, 0.6) // Lower confidence for comparative terms
            }
        }
        
        return (nil, 0.0)
    }
    
    // MARK: - Helper Methods
    
    private func normalizeToScale(value: Int, fromScale: ClosedRange<Int>, toScale: ClosedRange<Int>) -> Int {
        if fromScale == toScale {
            return value
        }
        
        // Convert to 0-1 range first
        let normalizedRatio = Double(value - fromScale.lowerBound) / Double(fromScale.count - 1)
        
        // Convert to target scale
        let targetValue = Double(toScale.lowerBound) + normalizedRatio * Double(toScale.count - 1)
        
        return min(max(Int(round(targetValue)), toScale.lowerBound), toScale.upperBound)
    }
    
    private func validateValue(_ value: Int, range: ClosedRange<Int>) -> (Int?, [String]) {
        var warnings: [String] = []
        
        if !range.contains(value) {
            if value < range.lowerBound {
                warnings.append("Value \(value) is below scale minimum \(range.lowerBound), using minimum")
                return (range.lowerBound, warnings)
            } else {
                warnings.append("Value \(value) is above scale maximum \(range.upperBound), using maximum")
                return (range.upperBound, warnings)
            }
        }
        
        return (value, warnings)
    }
    
    private func splitIntoScaleSegments(_ text: String) -> [String] {
        // Simple implementation - could be more sophisticated
        let separators = CharacterSet(charactersIn: ",;")
        return text.components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Supporting Types

/// Result of scale value parsing
public struct ScaleParseResult {
    /// Original input text
    public let originalText: String
    
    /// Successfully parsed scale value
    public let parsedValue: Int?
    
    /// Scale range used for parsing
    public let scaleRange: ClosedRange<Int>
    
    /// Confidence score of the parsing (0.0 to 1.0)
    public let confidence: Float
    
    /// Method used for parsing
    public let parseMethod: ScaleParseMethod
    
    /// Warnings generated during parsing
    public let warnings: [String]
    
    /// Whether parsing was successful
    public var isSuccessful: Bool {
        return parsedValue != nil && confidence > 0.0
    }
    
    /// Formatted value for display
    public var displayValue: String {
        guard let value = parsedValue else { return "N/A" }
        return "\(value)"
    }
    
    /// Value as a percentage of the scale range
    public var normalizedPercentage: Double? {
        guard let value = parsedValue else { return nil }
        return Double(value - scaleRange.lowerBound) / Double(scaleRange.count - 1) * 100.0
    }
}

/// Methods used for parsing scale values
public enum ScaleParseMethod: String, CaseIterable {
    case none = "none"
    case directNumeric = "direct_numeric"
    case outOfExpression = "out_of_expression"
    case qualitativeDescriptor = "qualitative_descriptor"
    case percentageScale = "percentage_scale"
    case comparativeTerms = "comparative_terms"
    
    public var description: String {
        switch self {
        case .none:
            return "No parsing method"
        case .directNumeric:
            return "Direct numeric parsing"
        case .outOfExpression:
            return "Out of expression (e.g., 7/10)"
        case .qualitativeDescriptor:
            return "Qualitative descriptor (e.g., good, excellent)"
        case .percentageScale:
            return "Percentage scale"
        case .comparativeTerms:
            return "Comparative terms (e.g., better, worse)"
        }
    }
}

// MARK: - Convenience Methods

public extension ScaleValueParser {
    
    /// Quick parsing with default configuration
    static func parseValue(from text: String) -> Int? {
        let parser = ScaleValueParser()
        return parser.parseValue(from: text).parsedValue
    }
    
    /// Parse with specific scale range
    static func parseValue(from text: String, scaleRange: ClosedRange<Int>) -> Int? {
        let parser = ScaleValueParser()
        return parser.parseValue(from: text, scaleRange: scaleRange).parsedValue
    }
    
    /// Parse with confidence threshold
    static func parseValue(from text: String, minimumConfidence: Float) -> Int? {
        let parser = ScaleValueParser()
        let result = parser.parseValue(from: text)
        return result.confidence >= minimumConfidence ? result.parsedValue : nil
    }
    
    /// Check if text contains a scale value
    static func containsScaleValue(_ text: String) -> Bool {
        let parser = ScaleValueParser()
        return parser.containsScaleValue(text)
    }
}