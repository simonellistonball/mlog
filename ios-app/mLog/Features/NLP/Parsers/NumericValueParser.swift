//
//  NumericValueParser.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Parser for extracting numeric values from natural language text
public struct NumericValueParser {
    
    // MARK: - Configuration
    
    /// Configuration for numeric parsing
    public struct Configuration {
        /// Whether to parse spelled-out numbers (e.g., "five" -> 5)
        public let parseSpelledNumbers: Bool
        
        /// Whether to parse fractions (e.g., "one half" -> 0.5)
        public let parseFractions: Bool
        
        /// Whether to parse percentages (e.g., "fifty percent" -> 50)
        public let parsePercentages: Bool
        
        /// Whether to parse ranges (e.g., "5 to 10" -> middle value 7.5)
        public let parseRanges: Bool
        
        /// Whether to parse approximate values (e.g., "about 5" -> 5)
        public let parseApproximateValues: Bool
        
        /// Maximum value to accept (nil for no limit)
        public let maximumValue: Double?
        
        /// Minimum value to accept (nil for no limit)
        public let minimumValue: Double?
        
        /// Number of decimal places to preserve
        public let decimalPlaces: Int?
        
        /// Locale for number parsing
        public let locale: Locale
        
        public init(
            parseSpelledNumbers: Bool = true,
            parseFractions: Bool = true,
            parsePercentages: Bool = true,
            parseRanges: Bool = true,
            parseApproximateValues: Bool = true,
            maximumValue: Double? = nil,
            minimumValue: Double? = nil,
            decimalPlaces: Int? = nil,
            locale: Locale = Locale.current
        ) {
            self.parseSpelledNumbers = parseSpelledNumbers
            self.parseFractions = parseFractions
            self.parsePercentages = parsePercentages
            self.parseRanges = parseRanges
            self.parseApproximateValues = parseApproximateValues
            self.maximumValue = maximumValue
            self.minimumValue = minimumValue
            self.decimalPlaces = decimalPlaces
            self.locale = locale
        }
        
        public static let `default` = Configuration()
        
        public static let strict = Configuration(
            parseSpelledNumbers: false,
            parseFractions: false,
            parsePercentages: false,
            parseRanges: false,
            parseApproximateValues: false
        )
        
        public static let lenient = Configuration(
            parseSpelledNumbers: true,
            parseFractions: true,
            parsePercentages: true,
            parseRanges: true,
            parseApproximateValues: true
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    private let numberFormatter: NumberFormatter
    
    // MARK: - Initialization
    
    public init(configuration: Configuration = .default) {
        self.configuration = configuration
        
        // Configure number formatter
        self.numberFormatter = NumberFormatter()
        self.numberFormatter.locale = configuration.locale
        self.numberFormatter.numberStyle = .decimal
        if let decimalPlaces = configuration.decimalPlaces {
            self.numberFormatter.minimumFractionDigits = 0
            self.numberFormatter.maximumFractionDigits = decimalPlaces
        }
    }
    
    // MARK: - Public Methods
    
    /// Parse numeric value from text with confidence score
    public func parseValue(from text: String) -> NumericParseResult {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        guard !cleanedText.isEmpty else {
            return NumericParseResult(
                originalText: text,
                parsedValue: nil,
                confidence: 0.0,
                parseMethod: .none,
                warnings: ["Empty input text"]
            )
        }
        
        var warnings: [String] = []
        var bestResult: (value: Double, confidence: Float, method: ParseMethod)?
        
        // Try different parsing methods in order of preference
        let parseMethods: [(method: ParseMethod, parser: (String) -> (Double?, Float))] = [
            (.directNumeric, parseDirectNumeric),
            (.spelledNumbers, parseSpelledNumbers),
            (.fractions, parseFractions),
            (.percentages, parsePercentages),
            (.ranges, parseRanges),
            (.approximateValues, parseApproximateValues)
        ]
        
        for (method, parser) in parseMethods {
            let (value, confidence) = parser(cleanedText)
            
            if let value = value, confidence > 0 {
                if bestResult == nil || confidence > bestResult!.confidence {
                    bestResult = (value, confidence, method)
                }
            }
        }
        
        // Validate result against constraints
        if let result = bestResult {
            let (validatedValue, validationWarnings) = validateValue(result.value)
            warnings.append(contentsOf: validationWarnings)
            
            return NumericParseResult(
                originalText: text,
                parsedValue: validatedValue,
                confidence: result.confidence,
                parseMethod: result.method,
                warnings: warnings
            )
        }
        
        return NumericParseResult(
            originalText: text,
            parsedValue: nil,
            confidence: 0.0,
            parseMethod: .none,
            warnings: warnings + ["No numeric value found in text"]
        )
    }
    
    /// Parse multiple numeric values from text
    public func parseValues(from text: String) -> [NumericParseResult] {
        // Split text into potential numeric segments
        let segments = splitIntoNumericSegments(text)
        
        return segments.map { segment in
            parseValue(from: segment)
        }.filter { $0.parsedValue != nil }
    }
    
    /// Check if text likely contains a numeric value
    public func containsNumericValue(_ text: String) -> Bool {
        let result = parseValue(from: text)
        return result.parsedValue != nil && result.confidence > 0.3
    }
    
    // MARK: - Private Parsing Methods
    
    private func parseDirectNumeric(_ text: String) -> (Double?, Float) {
        // Try parsing with number formatter first
        if let number = numberFormatter.number(from: text) {
            return (number.doubleValue, 0.9)
        }
        
        // Try basic numeric patterns
        let numericPatterns = [
            #"^(\d+(?:\.\d+)?)$"#,                    // Simple decimal: 123.45
            #"^(\d{1,3}(?:,\d{3})*(?:\.\d+)?)$"#,     // With commas: 1,234.56
            #"^(\d+(?:\.\d+)?)\s*(?:point|\.)$"#      // With "point": 3.5 or 3 point 5
        ]
        
        for pattern in numericPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let matchedText = String(text[Range(match.range(at: 1), in: text)!])
                let cleanedText = matchedText.replacingOccurrences(of: ",", with: "")
                if let value = Double(cleanedText) {
                    return (value, 0.95)
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseSpelledNumbers(_ text: String) -> (Double?, Float) {
        guard configuration.parseSpelledNumbers else { return (nil, 0.0) }
        
        let numberWords: [String: Double] = [
            "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
            "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
            "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
            "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20,
            "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70,
            "eighty": 80, "ninety": 90, "hundred": 100, "thousand": 1000, "million": 1000000
        ]
        
        // Simple word-to-number conversion
        if let value = numberWords[text] {
            return (value, 0.8)
        }
        
        // Handle compound numbers like "twenty-one", "thirty five"
        let compoundPatterns = [
            #"(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)[\s-](one|two|three|four|five|six|seven|eight|nine)"#,
            #"(one|two|three|four|five|six|seven|eight|nine)\s+hundred"#,
            #"(one|two|three|four|five|six|seven|eight|nine)\s+thousand"#
        ]
        
        for pattern in compoundPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let result = parseCompoundNumber(text, match: match, numberWords: numberWords)
                if let value = result {
                    return (value, 0.75)
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseFractions(_ text: String) -> (Double?, Float) {
        guard configuration.parseFractions else { return (nil, 0.0) }
        
        let fractionPatterns = [
            (#"(\d+)\s*/\s*(\d+)"#, { (num: Double, den: Double) in num / den }), // 3/4
            (#"(one|two|three|four|five|six|seven|eight|nine)\s+half"#, { (num: Double, _) in num + 0.5 }), // two and half
            (#"half"#, { (_, _) in 0.5 }), // just "half"
            (#"quarter"#, { (_, _) in 0.25 }), // "quarter"
            (#"three quarters?"#, { (_, _) in 0.75 }) // "three quarters"
        ]
        
        for (pattern, calculator) in fractionPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                if match.numberOfRanges >= 3 {
                    // Has numerator and denominator
                    let numText = String(text[Range(match.range(at: 1), in: text)!])
                    let denText = String(text[Range(match.range(at: 2), in: text)!])
                    
                    if let num = Double(numText), let den = Double(denText), den != 0 {
                        return (calculator(num, den), 0.8)
                    }
                } else {
                    // Simple fraction word
                    return (calculator(0, 0), 0.8)
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parsePercentages(_ text: String) -> (Double?, Float) {
        guard configuration.parsePercentages else { return (nil, 0.0) }
        
        let percentagePatterns = [
            #"(\d+(?:\.\d+)?)\s*(?:percent|%)"#,
            #"(one|two|three|four|five|six|seven|eight|nine|ten|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred)\s+percent"#
        ]
        
        for pattern in percentagePatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let valueText = String(text[Range(match.range(at: 1), in: text)!])
                
                var value: Double?
                if let numValue = Double(valueText) {
                    value = numValue
                } else {
                    // Try parsing spelled number
                    let (spelledValue, _) = parseSpelledNumbers(valueText)
                    value = spelledValue
                }
                
                if let value = value {
                    return (value, 0.85)
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseRanges(_ text: String) -> (Double?, Float) {
        guard configuration.parseRanges else { return (nil, 0.0) }
        
        let rangePatterns = [
            #"(\d+(?:\.\d+)?)\s+(?:to|through|thru|[-–—])\s+(\d+(?:\.\d+)?)"#,
            #"between\s+(\d+(?:\.\d+)?)\s+and\s+(\d+(?:\.\d+)?)"#,
            #"from\s+(\d+(?:\.\d+)?)\s+to\s+(\d+(?:\.\d+)?)"#
        ]
        
        for pattern in rangePatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let minText = String(text[Range(match.range(at: 1), in: text)!])
                let maxText = String(text[Range(match.range(at: 2), in: text)!])
                
                if let min = Double(minText), let max = Double(maxText) {
                    let average = (min + max) / 2.0
                    return (average, 0.6) // Lower confidence for ranges
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    private func parseApproximateValues(_ text: String) -> (Double?, Float) {
        guard configuration.parseApproximateValues else { return (nil, 0.0) }
        
        let approximatePatterns = [
            #"(?:about|around|approximately|roughly|~)\s+(\d+(?:\.\d+)?)"#,
            #"(\d+(?:\.\d+)?)\s*(?:ish|or\s+so)"#
        ]
        
        for pattern in approximatePatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let valueText = String(text[Range(match.range(at: 1), in: text)!])
                if let value = Double(valueText) {
                    return (value, 0.7) // Lower confidence for approximate values
                }
            }
        }
        
        return (nil, 0.0)
    }
    
    // MARK: - Helper Methods
    
    private func parseCompoundNumber(_ text: String, match: NSTextCheckingResult, numberWords: [String: Double]) -> Double? {
        // This is a simplified implementation - a full version would handle complex compound numbers
        guard match.numberOfRanges >= 3 else { return nil }
        
        let part1 = String(text[Range(match.range(at: 1), in: text)!])
        let part2 = String(text[Range(match.range(at: 2), in: text)!])
        
        if let value1 = numberWords[part1], let value2 = numberWords[part2] {
            if part2 == "hundred" || part2 == "thousand" {
                return value1 * value2
            } else {
                return value1 + value2
            }
        }
        
        return nil
    }
    
    private func validateValue(_ value: Double) -> (Double?, [String]) {
        var warnings: [String] = []
        var validatedValue = value
        
        // Check minimum value
        if let minimum = configuration.minimumValue, value < minimum {
            warnings.append("Value \(value) is below minimum \(minimum)")
            return (nil, warnings)
        }
        
        // Check maximum value
        if let maximum = configuration.maximumValue, value > maximum {
            warnings.append("Value \(value) exceeds maximum \(maximum)")
            return (nil, warnings)
        }
        
        // Apply decimal places constraint
        if let decimalPlaces = configuration.decimalPlaces {
            let multiplier = pow(10.0, Double(decimalPlaces))
            validatedValue = round(value * multiplier) / multiplier
            
            if validatedValue != value {
                warnings.append("Value rounded to \(decimalPlaces) decimal places")
            }
        }
        
        return (validatedValue, warnings)
    }
    
    private func splitIntoNumericSegments(_ text: String) -> [String] {
        // Simple implementation - could be more sophisticated
        let separators = CharacterSet(charactersIn: ",;")
        return text.components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Supporting Types

/// Result of numeric parsing
public struct NumericParseResult {
    /// Original input text
    public let originalText: String
    
    /// Successfully parsed numeric value
    public let parsedValue: Double?
    
    /// Confidence score of the parsing (0.0 to 1.0)
    public let confidence: Float
    
    /// Method used for parsing
    public let parseMethod: ParseMethod
    
    /// Warnings generated during parsing
    public let warnings: [String]
    
    /// Whether parsing was successful
    public var isSuccessful: Bool {
        return parsedValue != nil && confidence > 0.0
    }
    
    /// Formatted value for display
    public var displayValue: String {
        guard let value = parsedValue else { return "N/A" }
        
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        } else {
            return String(format: "%.2f", value)
        }
    }
}

/// Methods used for parsing numeric values
public enum ParseMethod: String, CaseIterable {
    case none = "none"
    case directNumeric = "direct_numeric"
    case spelledNumbers = "spelled_numbers"
    case fractions = "fractions"
    case percentages = "percentages"
    case ranges = "ranges"
    case approximateValues = "approximate_values"
    
    public var description: String {
        switch self {
        case .none:
            return "No parsing method"
        case .directNumeric:
            return "Direct numeric parsing"
        case .spelledNumbers:
            return "Spelled-out numbers"
        case .fractions:
            return "Fractions"
        case .percentages:
            return "Percentages"
        case .ranges:
            return "Numeric ranges"
        case .approximateValues:
            return "Approximate values"
        }
    }
}

// MARK: - Convenience Methods

public extension NumericValueParser {
    
    /// Quick parsing with default configuration
    static func parseValue(from text: String) -> Double? {
        let parser = NumericValueParser()
        return parser.parseValue(from: text).parsedValue
    }
    
    /// Parse with confidence threshold
    static func parseValue(from text: String, minimumConfidence: Float) -> Double? {
        let parser = NumericValueParser()
        let result = parser.parseValue(from: text)
        return result.confidence >= minimumConfidence ? result.parsedValue : nil
    }
    
    /// Check if text contains a number
    static func containsNumber(_ text: String) -> Bool {
        let parser = NumericValueParser()
        return parser.containsNumericValue(text)
    }
}