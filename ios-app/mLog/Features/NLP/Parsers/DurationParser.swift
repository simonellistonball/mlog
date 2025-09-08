//
//  DurationParser.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Parser for extracting duration values from natural language text
public struct DurationParser {
    
    // MARK: - Configuration
    
    /// Configuration for duration parsing
    public struct Configuration {
        /// Whether to parse spelled-out durations (e.g., "twenty minutes")
        public let parseSpelledDurations: Bool
        
        /// Whether to parse approximate durations (e.g., "about an hour")
        public let parseApproximateDurations: Bool
        
        /// Whether to parse compound durations (e.g., "2 hours and 30 minutes")
        public let parseCompoundDurations: Bool
        
        /// Whether to parse fractional durations (e.g., "half an hour", "2.5 hours")
        public let parseFractionalDurations: Bool
        
        /// Whether to parse context-based durations (e.g., "all day", "overnight")
        public let parseContextualDurations: Bool
        
        /// Default unit when no unit is specified
        public let defaultUnit: DurationUnit
        
        /// Maximum duration to accept (in seconds)
        public let maximumDuration: TimeInterval?
        
        /// Minimum duration to accept (in seconds)
        public let minimumDuration: TimeInterval?
        
        /// Locale for parsing
        public let locale: Locale
        
        public init(
            parseSpelledDurations: Bool = true,
            parseApproximateDurations: Bool = true,
            parseCompoundDurations: Bool = true,
            parseFractionalDurations: Bool = true,
            parseContextualDurations: Bool = true,
            defaultUnit: DurationUnit = .minutes,
            maximumDuration: TimeInterval? = nil,
            minimumDuration: TimeInterval? = nil,
            locale: Locale = Locale.current
        ) {
            self.parseSpelledDurations = parseSpelledDurations
            self.parseApproximateDurations = parseApproximateDurations
            self.parseCompoundDurations = parseCompoundDurations
            self.parseFractionalDurations = parseFractionalDurations
            self.parseContextualDurations = parseContextualDurations
            self.defaultUnit = defaultUnit
            self.maximumDuration = maximumDuration
            self.minimumDuration = minimumDuration
            self.locale = locale
        }
        
        public static let `default` = Configuration()
        
        public static let strict = Configuration(
            parseSpelledDurations: false,
            parseApproximateDurations: false,
            parseCompoundDurations: false,
            parseFractionalDurations: false,
            parseContextualDurations: false
        )
        
        public static let lenient = Configuration(
            parseSpelledDurations: true,
            parseApproximateDurations: true,
            parseCompoundDurations: true,
            parseFractionalDurations: true,
            parseContextualDurations: true
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    
    // Duration unit mappings
    private let unitMappings: [String: (unit: DurationUnit, multiplier: TimeInterval)] = [
        // Seconds
        "second": (.seconds, 1),
        "seconds": (.seconds, 1),
        "sec": (.seconds, 1),
        "secs": (.seconds, 1),
        "s": (.seconds, 1),
        
        // Minutes
        "minute": (.minutes, 60),
        "minutes": (.minutes, 60),
        "min": (.minutes, 60),
        "mins": (.minutes, 60),
        "m": (.minutes, 60),
        
        // Hours
        "hour": (.hours, 3600),
        "hours": (.hours, 3600),
        "hr": (.hours, 3600),
        "hrs": (.hours, 3600),
        "h": (.hours, 3600),
        
        // Days
        "day": (.days, 86400),
        "days": (.days, 86400),
        "d": (.days, 86400),
        
        // Weeks
        "week": (.weeks, 604800),
        "weeks": (.weeks, 604800),
        "wk": (.weeks, 604800),
        "wks": (.weeks, 604800),
        "w": (.weeks, 604800)
    ]
    
    // Contextual duration mappings
    private let contextualDurations: [String: TimeInterval] = [
        "all day": 16 * 3600, // 16 hours
        "whole day": 16 * 3600,
        "entire day": 16 * 3600,
        "all night": 8 * 3600, // 8 hours
        "overnight": 8 * 3600,
        "all morning": 4 * 3600, // 4 hours
        "all afternoon": 4 * 3600,
        "all evening": 4 * 3600,
        "a while": 30 * 60, // 30 minutes
        "awhile": 30 * 60,
        "brief": 10 * 60, // 10 minutes
        "briefly": 10 * 60,
        "quick": 5 * 60, // 5 minutes
        "quickly": 5 * 60,
        "long time": 2 * 3600, // 2 hours
        "ages": 3 * 3600, // 3 hours
        "forever": 4 * 3600 // 4 hours (subjective)
    ]
    
    // Spelled number mappings
    private let spelledNumbers: [String: Double] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
        "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20,
        "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70,
        "eighty": 80, "ninety": 90, "hundred": 100
    ]
    
    // MARK: - Initialization
    
    public init(configuration: Configuration = .default) {
        self.configuration = configuration
    }
    
    // MARK: - Public Methods
    
    /// Parse duration from text with confidence score
    public func parseDuration(from text: String) -> DurationParseResult {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        guard !cleanedText.isEmpty else {
            return DurationParseResult(
                originalText: text,
                parsedDuration: nil,
                durationUnit: configuration.defaultUnit,
                confidence: 0.0,
                parseMethod: .none,
                warnings: ["Empty input text"]
            )
        }
        
        var warnings: [String] = []
        var bestResult: (duration: TimeInterval, unit: DurationUnit, confidence: Float, method: DurationParseMethod)?
        
        // Try different parsing methods in order of confidence
        let parseMethods: [(method: DurationParseMethod, parser: (String) -> (TimeInterval?, DurationUnit?, Float))] = [
            (.directNumeric, parseDirectNumeric),
            (.compoundDurations, parseCompoundDurations),
            (.spelledDurations, parseSpelledDurations),
            (.fractionalDurations, parseFractionalDurations),
            (.approximateDurations, parseApproximateDurations),
            (.contextualDurations, parseContextualDurations)
        ]
        
        for (method, parser) in parseMethods {
            let (duration, unit, confidence) = parser(cleanedText)
            
            if let duration = duration, let unit = unit, confidence > 0 {
                if bestResult == nil || confidence > bestResult!.confidence {
                    bestResult = (duration, unit, confidence, method)
                }
            }
        }
        
        // Validate result
        if let result = bestResult {
            let (validatedDuration, validationWarnings) = validateDuration(result.duration)
            warnings.append(contentsOf: validationWarnings)
            
            return DurationParseResult(
                originalText: text,
                parsedDuration: validatedDuration,
                durationUnit: result.unit,
                confidence: result.confidence,
                parseMethod: result.method,
                warnings: warnings
            )
        }
        
        return DurationParseResult(
            originalText: text,
            parsedDuration: nil,
            durationUnit: configuration.defaultUnit,
            confidence: 0.0,
            parseMethod: .none,
            warnings: warnings + ["No duration found in text"]
        )
    }
    
    /// Parse multiple durations from text
    public func parseDurations(from text: String) -> [DurationParseResult] {
        let segments = splitIntoDurationSegments(text)
        
        return segments.compactMap { segment in
            let result = parseDuration(from: segment)
            return result.parsedDuration != nil ? result : nil
        }
    }
    
    /// Check if text likely contains a duration
    public func containsDuration(_ text: String) -> Bool {
        let result = parseDuration(from: text)
        return result.parsedDuration != nil && result.confidence > 0.3
    }
    
    /// Convert duration to specific unit
    public func convertDuration(_ duration: TimeInterval, to unit: DurationUnit) -> Double {
        switch unit {
        case .seconds:
            return duration
        case .minutes:
            return duration / 60.0
        case .hours:
            return duration / 3600.0
        case .days:
            return duration / 86400.0
        case .weeks:
            return duration / 604800.0
        }
    }
    
    // MARK: - Private Parsing Methods
    
    private func parseDirectNumeric(_ text: String) -> (TimeInterval?, DurationUnit?, Float) {
        // Patterns for direct numeric durations
        let numericPatterns = [
            (#"(\d+(?:\.\d+)?)\s+(seconds?|secs?|s)\b"#, DurationUnit.seconds),
            (#"(\d+(?:\.\d+)?)\s+(minutes?|mins?|m)\b"#, DurationUnit.minutes),
            (#"(\d+(?:\.\d+)?)\s+(hours?|hrs?|h)\b"#, DurationUnit.hours),
            (#"(\d+(?:\.\d+)?)\s+(days?|d)\b"#, DurationUnit.days),
            (#"(\d+(?:\.\d+)?)\s+(weeks?|wks?|w)\b"#, DurationUnit.weeks)
        ]
        
        for (pattern, unit) in numericPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let valueText = String(text[Range(match.range(at: 1), in: text)!])
                if let value = Double(valueText) {
                    let duration = convertToDuration(value: value, unit: unit)
                    return (duration, unit, 0.9)
                }
            }
        }
        
        // Pattern for number without explicit unit (use default unit)
        if let match = try? NSRegularExpression(pattern: #"(\d+(?:\.\d+)?)\s*$"#).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            let valueText = String(text[Range(match.range(at: 1), in: text)!])
            if let value = Double(valueText) {
                let duration = convertToDuration(value: value, unit: configuration.defaultUnit)
                return (duration, configuration.defaultUnit, 0.6) // Lower confidence for assumed unit
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseCompoundDurations(_ text: String) -> (TimeInterval?, DurationUnit?, Float) {
        guard configuration.parseCompoundDurations else { return (nil, nil, 0.0) }
        
        let compoundPattern = #"(\d+(?:\.\d+)?)\s+(hours?|hrs?|h)\s+(?:and\s+)?(\d+(?:\.\d+)?)\s+(minutes?|mins?|m)"#
        
        if let match = try? NSRegularExpression(pattern: compoundPattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            let hoursText = String(text[Range(match.range(at: 1), in: text)!])
            let minutesText = String(text[Range(match.range(at: 3), in: text)!])
            
            if let hours = Double(hoursText), let minutes = Double(minutesText) {
                let totalSeconds = (hours * 3600) + (minutes * 60)
                return (totalSeconds, .hours, 0.95) // High confidence for compound durations
            }
        }
        
        // Pattern for days and hours
        let daysHoursPattern = #"(\d+(?:\.\d+)?)\s+(days?|d)\s+(?:and\s+)?(\d+(?:\.\d+)?)\s+(hours?|hrs?|h)"#
        
        if let match = try? NSRegularExpression(pattern: daysHoursPattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            let daysText = String(text[Range(match.range(at: 1), in: text)!])
            let hoursText = String(text[Range(match.range(at: 3), in: text)!])
            
            if let days = Double(daysText), let hours = Double(hoursText) {
                let totalSeconds = (days * 86400) + (hours * 3600)
                return (totalSeconds, .days, 0.95)
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseSpelledDurations(_ text: String) -> (TimeInterval?, DurationUnit?, Float) {
        guard configuration.parseSpelledDurations else { return (nil, nil, 0.0) }
        
        // Pattern for spelled numbers with units
        let spelledPattern = #"(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred)\s+(seconds?|minutes?|hours?|days?|weeks?)"#
        
        if let match = try? NSRegularExpression(pattern: spelledPattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            let numberText = String(text[Range(match.range(at: 1), in: text)!])
            let unitText = String(text[Range(match.range(at: 2), in: text)!])
            
            if let numberValue = spelledNumbers[numberText],
               let (unit, multiplier) = unitMappings[unitText] {
                let duration = numberValue * multiplier
                return (duration, unit, 0.8)
            }
        }
        
        // Handle compound spelled numbers like "twenty-five minutes"
        let compoundSpelledPattern = #"(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)[\s-](one|two|three|four|five|six|seven|eight|nine)\s+(seconds?|minutes?|hours?|days?)"#
        
        if let match = try? NSRegularExpression(pattern: compoundSpelledPattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            let tensText = String(text[Range(match.range(at: 1), in: text)!])
            let onesText = String(text[Range(match.range(at: 2), in: text)!])
            let unitText = String(text[Range(match.range(at: 3), in: text)!])
            
            if let tensValue = spelledNumbers[tensText],
               let onesValue = spelledNumbers[onesText],
               let (unit, multiplier) = unitMappings[unitText] {
                let totalValue = tensValue + onesValue
                let duration = totalValue * multiplier
                return (duration, unit, 0.75)
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseFractionalDurations(_ text: String) -> (TimeInterval?, DurationUnit?, Float) {
        guard configuration.parseFractionalDurations else { return (nil, nil, 0.0) }
        
        let fractionalPatterns = [
            // Half patterns
            (#"(?:half\s+an?\s+|0\.5\s+)(hour|minute|day)"#, 0.5),
            (#"(?:a\s+half\s+|half\s+)(hour|minute|day)"#, 0.5),
            
            // Quarter patterns
            (#"(?:quarter\s+of\s+an?\s+|quarter\s+|0\.25\s+)(hour|minute|day)"#, 0.25),
            (#"(?:three\s+quarters?\s+of\s+an?\s+|0\.75\s+)(hour|minute|day)"#, 0.75),
            
            // Decimal patterns
            (#"(\d+\.\d+)\s+(seconds?|minutes?|hours?|days?)"#, nil) // Will extract decimal
        ]
        
        for (pattern, fraction) in fractionalPatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let fraction = fraction {
                    // Fixed fraction
                    let unitText = String(text[Range(match.range(at: 1), in: text)!])
                    if let (unit, multiplier) = unitMappings[unitText] {
                        let duration = fraction * multiplier
                        return (duration, unit, 0.85)
                    }
                } else {
                    // Decimal value
                    let valueText = String(text[Range(match.range(at: 1), in: text)!])
                    let unitText = String(text[Range(match.range(at: 2), in: text)!])
                    
                    if let value = Double(valueText),
                       let (unit, multiplier) = unitMappings[unitText] {
                        let duration = value * multiplier
                        return (duration, unit, 0.9)
                    }
                }
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseApproximateDurations(_ text: String) -> (TimeInterval?, DurationUnit?, Float) {
        guard configuration.parseApproximateDurations else { return (nil, nil, 0.0) }
        
        let approximatePatterns = [
            (#"(?:about|around|approximately|roughly|~)\s+(\d+(?:\.\d+)?)\s+(seconds?|minutes?|hours?|days?)"#, 1.0),
            (#"(?:almost|nearly)\s+(\d+(?:\.\d+)?)\s+(seconds?|minutes?|hours?|days?)"#, 0.9),
            (#"(?:over|more\s+than)\s+(\d+(?:\.\d+)?)\s+(seconds?|minutes?|hours?|days?)"#, 1.2),
            (#"(?:under|less\s+than)\s+(\d+(?:\.\d+)?)\s+(seconds?|minutes?|hours?|days?)"#, 0.8)
        ]
        
        for (pattern, modifier) in approximatePatterns {
            if let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                let valueText = String(text[Range(match.range(at: 1), in: text)!])
                let unitText = String(text[Range(match.range(at: 2), in: text)!])
                
                if let value = Double(valueText),
                   let (unit, multiplier) = unitMappings[unitText] {
                    let duration = value * modifier * multiplier
                    return (duration, unit, 0.7) // Lower confidence for approximate values
                }
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseContextualDurations(_ text: String) -> (TimeInterval?, DurationUnit?, Float) {
        guard configuration.parseContextualDurations else { return (nil, nil, 0.0) }
        
        for (context, duration) in contextualDurations {
            if text.contains(context) {
                let unit: DurationUnit
                if duration >= 3600 {
                    unit = .hours
                } else if duration >= 60 {
                    unit = .minutes
                } else {
                    unit = .seconds
                }
                
                return (duration, unit, 0.6) // Lower confidence for contextual durations
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    // MARK: - Helper Methods
    
    private func convertToDuration(value: Double, unit: DurationUnit) -> TimeInterval {
        switch unit {
        case .seconds:
            return value
        case .minutes:
            return value * 60
        case .hours:
            return value * 3600
        case .days:
            return value * 86400
        case .weeks:
            return value * 604800
        }
    }
    
    private func validateDuration(_ duration: TimeInterval) -> (TimeInterval?, [String]) {
        var warnings: [String] = []
        var validatedDuration = duration
        
        // Check minimum duration
        if let minimum = configuration.minimumDuration, duration < minimum {
            warnings.append("Duration \(duration) is below minimum \(minimum) seconds")
            return (nil, warnings)
        }
        
        // Check maximum duration
        if let maximum = configuration.maximumDuration, duration > maximum {
            warnings.append("Duration \(duration) exceeds maximum \(maximum) seconds")
            return (nil, warnings)
        }
        
        // Ensure positive duration
        if duration < 0 {
            warnings.append("Negative duration converted to positive")
            validatedDuration = abs(duration)
        }
        
        return (validatedDuration, warnings)
    }
    
    private func splitIntoDurationSegments(_ text: String) -> [String] {
        // Split on temporal conjunctions that might separate durations
        let durationSeparatorPattern = #"\s+(?:then|after|and\s+then|followed\s+by|plus)\s+"#
        
        do {
            let regex = try NSRegularExpression(pattern: durationSeparatorPattern, options: [.caseInsensitive])
            let components = regex.stringByReplacingMatches(
                in: text,
                options: [],
                range: NSRange(text.startIndex..., in: text),
                withTemplate: "|"
            ).components(separatedBy: "|")
            
            return components
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        } catch {
            return [text] // Return original text if regex fails
        }
    }
}

// MARK: - Supporting Types

/// Duration units supported by the parser
public enum DurationUnit: String, CaseIterable, Codable {
    case seconds = "seconds"
    case minutes = "minutes"
    case hours = "hours"
    case days = "days"
    case weeks = "weeks"
    
    /// Display name for the unit
    public var displayName: String {
        switch self {
        case .seconds: return "sec"
        case .minutes: return "min"
        case .hours: return "hrs"
        case .days: return "days"
        case .weeks: return "weeks"
        }
    }
    
    /// Full display name for the unit
    public var fullDisplayName: String {
        return rawValue
    }
    
    /// Convert value in this unit to seconds
    public func toSeconds(_ value: Double) -> TimeInterval {
        switch self {
        case .seconds: return value
        case .minutes: return value * 60
        case .hours: return value * 3600
        case .days: return value * 86400
        case .weeks: return value * 604800
        }
    }
}

/// Result of duration parsing
public struct DurationParseResult {
    /// Original input text
    public let originalText: String
    
    /// Successfully parsed duration (in seconds)
    public let parsedDuration: TimeInterval?
    
    /// Unit of the parsed duration
    public let durationUnit: DurationUnit
    
    /// Confidence score of the parsing (0.0 to 1.0)
    public let confidence: Float
    
    /// Method used for parsing
    public let parseMethod: DurationParseMethod
    
    /// Warnings generated during parsing
    public let warnings: [String]
    
    /// Whether parsing was successful
    public var isSuccessful: Bool {
        return parsedDuration != nil && confidence > 0.0
    }
    
    /// Formatted duration for display
    public var displayDuration: String {
        guard let duration = parsedDuration else { return "N/A" }
        return formatDuration(duration)
    }
    
    /// Get duration in specific unit
    public func durationInUnit(_ unit: DurationUnit) -> Double? {
        guard let duration = parsedDuration else { return nil }
        
        switch unit {
        case .seconds: return duration
        case .minutes: return duration / 60.0
        case .hours: return duration / 3600.0
        case .days: return duration / 86400.0
        case .weeks: return duration / 604800.0
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        let seconds = Int(duration) % 60
        
        var components: [String] = []
        
        if hours > 0 {
            components.append("\(hours)h")
        }
        if minutes > 0 {
            components.append("\(minutes)m")
        }
        if seconds > 0 || components.isEmpty {
            components.append("\(seconds)s")
        }
        
        return components.joined(separator: " ")
    }
}

/// Methods used for parsing durations
public enum DurationParseMethod: String, CaseIterable {
    case none = "none"
    case directNumeric = "direct_numeric"
    case compoundDurations = "compound_durations"
    case spelledDurations = "spelled_durations"
    case fractionalDurations = "fractional_durations"
    case approximateDurations = "approximate_durations"
    case contextualDurations = "contextual_durations"
    
    public var description: String {
        switch self {
        case .none:
            return "No parsing method"
        case .directNumeric:
            return "Direct numeric durations"
        case .compoundDurations:
            return "Compound durations (e.g., 2h 30m)"
        case .spelledDurations:
            return "Spelled-out durations"
        case .fractionalDurations:
            return "Fractional durations"
        case .approximateDurations:
            return "Approximate durations"
        case .contextualDurations:
            return "Contextual durations"
        }
    }
}

// MARK: - Convenience Methods

public extension DurationParser {
    
    /// Quick parsing with default configuration
    static func parseDuration(from text: String) -> TimeInterval? {
        let parser = DurationParser()
        return parser.parseDuration(from: text).parsedDuration
    }
    
    /// Parse with confidence threshold
    static func parseDuration(from text: String, minimumConfidence: Float) -> TimeInterval? {
        let parser = DurationParser()
        let result = parser.parseDuration(from: text)
        return result.confidence >= minimumConfidence ? result.parsedDuration : nil
    }
    
    /// Check if text contains a duration
    static func containsDuration(_ text: String) -> Bool {
        let parser = DurationParser()
        return parser.containsDuration(text)
    }
    
    /// Format duration for display
    static func formatDuration(_ duration: TimeInterval) -> String {
        let parser = DurationParser()
        let result = DurationParseResult(
            originalText: "",
            parsedDuration: duration,
            durationUnit: .seconds,
            confidence: 1.0,
            parseMethod: .none,
            warnings: []
        )
        return result.displayDuration
    }
}