//
//  TimeExpressionParser.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Parser for extracting and resolving time expressions from natural language text
public struct TimeExpressionParser {
    
    // MARK: - Configuration
    
    /// Configuration for time expression parsing
    public struct Configuration {
        /// Whether to parse relative time expressions (e.g., "this morning", "an hour ago")
        public let parseRelativeExpressions: Bool
        
        /// Whether to parse absolute time expressions (e.g., "at 3 PM", "on Monday")
        public let parseAbsoluteExpressions: Bool
        
        /// Whether to parse fuzzy time expressions (e.g., "earlier", "later")
        public let parseFuzzyExpressions: Bool
        
        /// Whether to parse duration-based expressions (e.g., "2 hours ago")
        public let parseDurationBasedExpressions: Bool
        
        /// Reference date for resolving relative expressions (defaults to current date)
        public let referenceDate: Date
        
        /// Calendar to use for date calculations
        public let calendar: Calendar
        
        /// Time zone for date resolution
        public let timeZone: TimeZone
        
        /// Locale for parsing
        public let locale: Locale
        
        public init(
            parseRelativeExpressions: Bool = true,
            parseAbsoluteExpressions: Bool = true,
            parseFuzzyExpressions: Bool = true,
            parseDurationBasedExpressions: Bool = true,
            referenceDate: Date = Date(),
            calendar: Calendar = Calendar.current,
            timeZone: TimeZone = TimeZone.current,
            locale: Locale = Locale.current
        ) {
            self.parseRelativeExpressions = parseRelativeExpressions
            self.parseAbsoluteExpressions = parseAbsoluteExpressions
            self.parseFuzzyExpressions = parseFuzzyExpressions
            self.parseDurationBasedExpressions = parseDurationBasedExpressions
            self.referenceDate = referenceDate
            
            var configuredCalendar = calendar
            configuredCalendar.timeZone = timeZone
            configuredCalendar.locale = locale
            self.calendar = configuredCalendar
            
            self.timeZone = timeZone
            self.locale = locale
        }
        
        public static let `default` = Configuration()
        
        public static let relativeOnly = Configuration(
            parseRelativeExpressions: true,
            parseAbsoluteExpressions: false,
            parseFuzzyExpressions: true,
            parseDurationBasedExpressions: true
        )
        
        public static let absoluteOnly = Configuration(
            parseRelativeExpressions: false,
            parseAbsoluteExpressions: true,
            parseFuzzyExpressions: false,
            parseDurationBasedExpressions: false
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    private let dateFormatter: DateFormatter
    
    // Time expression patterns and their handlers
    private let relativeTimePatterns: [(pattern: String, handler: TimeExpressionHandler)] = [
        // Specific times of day
        ("this morning", .specificTimeOfDay(.thisMorning)),
        ("this afternoon", .specificTimeOfDay(.thisAfternoon)),
        ("this evening", .specificTimeOfDay(.thisEvening)),
        ("tonight", .specificTimeOfDay(.tonight)),
        ("right now", .specificTimeOfDay(.rightNow)),
        ("currently", .specificTimeOfDay(.rightNow)),
        ("at the moment", .specificTimeOfDay(.rightNow)),
        
        // Yesterday/today patterns
        ("yesterday morning", .specificTimeOfDay(.yesterdayMorning)),
        ("yesterday afternoon", .specificTimeOfDay(.yesterdayAfternoon)),
        ("yesterday evening", .specificTimeOfDay(.yesterdayEvening)),
        ("last night", .specificTimeOfDay(.lastNight)),
        ("yesterday", .relativeDay(-1)),
        ("today", .relativeDay(0)),
        ("earlier today", .fuzzyTime(.earlierToday)),
        ("later today", .fuzzyTime(.laterToday)),
        
        // Duration-based relative times
        (#"(\d+)\s+(minutes?|mins?)\s+ago"#, .durationAgo(.minutes)),
        (#"(\d+)\s+(hours?|hrs?)\s+ago"#, .durationAgo(.hours)),
        (#"(\d+)\s+(days?)\s+ago"#, .durationAgo(.days)),
        (#"an?\s+(minute|hour|day)\s+ago"#, .durationAgo(.single)),
        
        // Spelled duration-based times
        (#"(one|two|three|four|five|six|seven|eight|nine|ten)\s+(minutes?|hours?|days?)\s+ago"#, .durationAgoSpelled),
        
        // Fuzzy relative times
        ("earlier", .fuzzyTime(.earlier)),
        ("later", .fuzzyTime(.later)),
        ("before", .fuzzyTime(.before)),
        ("after", .fuzzyTime(.after)),
        ("recently", .fuzzyTime(.recently)),
        ("just now", .fuzzyTime(.justNow)),
        ("a while ago", .fuzzyTime(.aWhileAgo)),
        ("some time ago", .fuzzyTime(.someTimeAgo))
    ]
    
    // MARK: - Initialization
    
    public init(configuration: Configuration = .default) {
        self.configuration = configuration
        
        // Configure date formatter
        self.dateFormatter = DateFormatter()
        self.dateFormatter.locale = configuration.locale
        self.dateFormatter.timeZone = configuration.timeZone
        self.dateFormatter.calendar = configuration.calendar
    }
    
    // MARK: - Public Methods
    
    /// Parse time expression from text with confidence score
    public func parseExpression(from text: String) -> TimeExpressionParseResult {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        guard !cleanedText.isEmpty else {
            return TimeExpressionParseResult(
                originalText: text,
                timeExpression: nil,
                resolvedDate: nil,
                confidence: 0.0,
                parseMethod: .none,
                warnings: ["Empty input text"]
            )
        }
        
        var warnings: [String] = []
        var bestResult: (expression: TimeExpression, date: Date?, confidence: Float, method: TimeParseMethod)?
        
        // Try different parsing methods
        let parseMethods: [(method: TimeParseMethod, parser: (String) -> (TimeExpression?, Date?, Float))] = [
            (.relativeExpressions, parseRelativeExpressions),
            (.absoluteExpressions, parseAbsoluteExpressions),
            (.durationBasedExpressions, parseDurationBasedExpressions),
            (.fuzzyExpressions, parseFuzzyExpressions)
        ]
        
        for (method, parser) in parseMethods {
            let (expression, date, confidence) = parser(cleanedText)
            
            if let expression = expression, confidence > 0 {
                if bestResult == nil || confidence > bestResult!.confidence {
                    bestResult = (expression, date, confidence, method)
                }
            }
        }
        
        if let result = bestResult {
            return TimeExpressionParseResult(
                originalText: text,
                timeExpression: result.expression,
                resolvedDate: result.date,
                confidence: result.confidence,
                parseMethod: result.method,
                warnings: warnings
            )
        }
        
        return TimeExpressionParseResult(
            originalText: text,
            timeExpression: nil,
            resolvedDate: nil,
            confidence: 0.0,
            parseMethod: .none,
            warnings: warnings + ["No time expression found in text"]
        )
    }
    
    /// Parse multiple time expressions from text
    public func parseExpressions(from text: String) -> [TimeExpressionParseResult] {
        let segments = splitIntoTimeSegments(text)
        
        return segments.compactMap { segment in
            let result = parseExpression(from: segment)
            return result.timeExpression != nil ? result : nil
        }
    }
    
    /// Check if text likely contains a time expression
    public func containsTimeExpression(_ text: String) -> Bool {
        let result = parseExpression(from: text)
        return result.timeExpression != nil && result.confidence > 0.3
    }
    
    /// Resolve a time expression to a specific date
    public func resolveTimeExpression(_ expression: TimeExpression, relativeTo referenceDate: Date? = nil) -> Date? {
        let baseDate = referenceDate ?? configuration.referenceDate
        
        switch expression.type {
        case .thisMorning:
            return setTime(hour: 8, minute: 0, in: baseDate)
        case .thisAfternoon:
            return setTime(hour: 14, minute: 0, in: baseDate)
        case .thisEvening:
            return setTime(hour: 18, minute: 0, in: baseDate)
        case .today:
            return baseDate
        case .yesterday:
            return configuration.calendar.date(byAdding: .day, value: -1, to: baseDate)
        case .lastNight:
            guard let yesterday = configuration.calendar.date(byAdding: .day, value: -1, to: baseDate) else { return nil }
            return setTime(hour: 21, minute: 0, in: yesterday)
        case .anHourAgo:
            return configuration.calendar.date(byAdding: .hour, value: -1, to: baseDate)
        case .earlierToday:
            return configuration.calendar.date(byAdding: .hour, value: -2, to: baseDate)
        case .rightNow:
            return baseDate
        case .specific:
            // For specific times, we would need additional parsing logic
            return nil
        }
    }
    
    // MARK: - Private Parsing Methods
    
    private func parseRelativeExpressions(_ text: String) -> (TimeExpression?, Date?, Float) {
        guard configuration.parseRelativeExpressions else { return (nil, nil, 0.0) }
        
        for (pattern, handler) in relativeTimePatterns {
            if text.contains(pattern) {
                let expression = TimeExpression(
                    id: UUID(),
                    originalText: pattern,
                    type: .today, // This would be determined by the handler
                    confidence: 0.9,
                    isRelative: true
                )
                
                let resolvedDate = resolveWithHandler(handler, text: text)
                return (expression, resolvedDate, 0.9)
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseAbsoluteExpressions(_ text: String) -> (TimeExpression?, Date?, Float) {
        guard configuration.parseAbsoluteExpressions else { return (nil, nil, 0.0) }
        
        let absolutePatterns = [
            // Time patterns
            (#"at\s+(\d{1,2}):(\d{2})\s*(am|pm)?"#, TimeParseHandler.specificTime),
            (#"at\s+(\d{1,2})\s*(am|pm)"#, TimeParseHandler.hourOnly),
            
            // Date patterns
            (#"on\s+(monday|tuesday|wednesday|thursday|friday|saturday|sunday)"#, TimeParseHandler.dayOfWeek),
            (#"on\s+(\d{1,2})/(\d{1,2})"#, TimeParseHandler.monthDay),
            
            // Combined patterns
            (#"(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\s+at\s+(\d{1,2}):(\d{2})"#, TimeParseHandler.dayAndTime)
        ]
        
        for (pattern, handler) in absolutePatterns {
            if let match = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                
                let matchedText = String(text[Range(match.range, in: text)!])
                let expression = TimeExpression(
                    id: UUID(),
                    originalText: matchedText,
                    type: .specific,
                    confidence: 0.8,
                    isRelative: false
                )
                
                let resolvedDate = handler.resolve(match: match, text: text, calendar: configuration.calendar, referenceDate: configuration.referenceDate)
                return (expression, resolvedDate, 0.8)
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseDurationBasedExpressions(_ text: String) -> (TimeExpression?, Date?, Float) {
        guard configuration.parseDurationBasedExpressions else { return (nil, nil, 0.0) }
        
        let durationPatterns = [
            (#"(\d+)\s+(minutes?|mins?)\s+ago"#, TimeExpressionUnit.minutes),
            (#"(\d+)\s+(hours?|hrs?)\s+ago"#, TimeExpressionUnit.hours),
            (#"(\d+)\s+(days?)\s+ago"#, TimeExpressionUnit.days),
            (#"(\d+)\s+(weeks?)\s+ago"#, TimeExpressionUnit.weeks),
            (#"an?\s+(minute|hour|day|week)\s+ago"#, TimeExpressionUnit.single)
        ]
        
        for (pattern, unit) in durationPatterns {
            if let match = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                
                let matchedText = String(text[Range(match.range, in: text)!])
                var amount = 1
                
                if match.numberOfRanges > 1 && unit != .single {
                    let amountText = String(text[Range(match.range(at: 1), in: text)!])
                    amount = Int(amountText) ?? 1
                }
                
                let expression = TimeExpression(
                    id: UUID(),
                    originalText: matchedText,
                    type: .anHourAgo, // This would be more specific based on the unit
                    confidence: 0.85,
                    isRelative: true
                )
                
                let resolvedDate = subtractDuration(amount: amount, unit: unit, from: configuration.referenceDate)
                return (expression, resolvedDate, 0.85)
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    private func parseFuzzyExpressions(_ text: String) -> (TimeExpression?, Date?, Float) {
        guard configuration.parseFuzzyExpressions else { return (nil, nil, 0.0) }
        
        let fuzzyPatterns = [
            ("recently", -2 * 3600), // 2 hours ago
            ("just now", -5 * 60), // 5 minutes ago
            ("a while ago", -4 * 3600), // 4 hours ago
            ("some time ago", -6 * 3600), // 6 hours ago
            ("earlier", -3 * 3600), // 3 hours ago
            ("before", -1 * 3600), // 1 hour ago
            ("a moment ago", -2 * 60) // 2 minutes ago
        ]
        
        for (pattern, offsetSeconds) in fuzzyPatterns {
            if text.contains(pattern) {
                let expression = TimeExpression(
                    id: UUID(),
                    originalText: pattern,
                    type: .earlierToday,
                    confidence: 0.6, // Lower confidence for fuzzy expressions
                    isRelative: true
                )
                
                let resolvedDate = configuration.calendar.date(byAdding: .second, value: offsetSeconds, to: configuration.referenceDate)
                return (expression, resolvedDate, 0.6)
            }
        }
        
        return (nil, nil, 0.0)
    }
    
    // MARK: - Helper Methods
    
    private func resolveWithHandler(_ handler: TimeExpressionHandler, text: String) -> Date? {
        switch handler {
        case .specificTimeOfDay(let timeOfDay):
            return resolveTimeOfDay(timeOfDay)
        case .relativeDay(let offset):
            return configuration.calendar.date(byAdding: .day, value: offset, to: configuration.referenceDate)
        case .durationAgo(let unit):
            // This would need more sophisticated parsing to extract the amount
            return subtractDuration(amount: 1, unit: unit, from: configuration.referenceDate)
        case .durationAgoSpelled:
            // Would need to parse spelled numbers
            return configuration.calendar.date(byAdding: .hour, value: -1, to: configuration.referenceDate)
        case .fuzzyTime(let fuzzyType):
            return resolveFuzzyTime(fuzzyType)
        }
    }
    
    private func resolveTimeOfDay(_ timeOfDay: SpecificTimeOfDay) -> Date? {
        switch timeOfDay {
        case .thisMorning:
            return setTime(hour: 8, minute: 0, in: configuration.referenceDate)
        case .thisAfternoon:
            return setTime(hour: 14, minute: 0, in: configuration.referenceDate)
        case .thisEvening:
            return setTime(hour: 18, minute: 0, in: configuration.referenceDate)
        case .tonight:
            return setTime(hour: 20, minute: 0, in: configuration.referenceDate)
        case .rightNow:
            return configuration.referenceDate
        case .yesterdayMorning:
            guard let yesterday = configuration.calendar.date(byAdding: .day, value: -1, to: configuration.referenceDate) else { return nil }
            return setTime(hour: 8, minute: 0, in: yesterday)
        case .yesterdayAfternoon:
            guard let yesterday = configuration.calendar.date(byAdding: .day, value: -1, to: configuration.referenceDate) else { return nil }
            return setTime(hour: 14, minute: 0, in: yesterday)
        case .yesterdayEvening:
            guard let yesterday = configuration.calendar.date(byAdding: .day, value: -1, to: configuration.referenceDate) else { return nil }
            return setTime(hour: 18, minute: 0, in: yesterday)
        case .lastNight:
            guard let yesterday = configuration.calendar.date(byAdding: .day, value: -1, to: configuration.referenceDate) else { return nil }
            return setTime(hour: 21, minute: 0, in: yesterday)
        }
    }
    
    private func resolveFuzzyTime(_ fuzzyType: FuzzyTimeType) -> Date? {
        switch fuzzyType {
        case .earlierToday:
            return configuration.calendar.date(byAdding: .hour, value: -2, to: configuration.referenceDate)
        case .laterToday:
            return configuration.calendar.date(byAdding: .hour, value: 2, to: configuration.referenceDate)
        case .earlier:
            return configuration.calendar.date(byAdding: .hour, value: -3, to: configuration.referenceDate)
        case .later:
            return configuration.calendar.date(byAdding: .hour, value: 3, to: configuration.referenceDate)
        case .before:
            return configuration.calendar.date(byAdding: .hour, value: -1, to: configuration.referenceDate)
        case .after:
            return configuration.calendar.date(byAdding: .hour, value: 1, to: configuration.referenceDate)
        case .recently:
            return configuration.calendar.date(byAdding: .hour, value: -2, to: configuration.referenceDate)
        case .justNow:
            return configuration.calendar.date(byAdding: .minute, value: -5, to: configuration.referenceDate)
        case .aWhileAgo:
            return configuration.calendar.date(byAdding: .hour, value: -4, to: configuration.referenceDate)
        case .someTimeAgo:
            return configuration.calendar.date(byAdding: .hour, value: -6, to: configuration.referenceDate)
        }
    }
    
    private func setTime(hour: Int, minute: Int, in date: Date) -> Date? {
        var components = configuration.calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return configuration.calendar.date(from: components)
    }
    
    private func subtractDuration(amount: Int, unit: TimeExpressionUnit, from date: Date) -> Date? {
        switch unit {
        case .minutes:
            return configuration.calendar.date(byAdding: .minute, value: -amount, to: date)
        case .hours:
            return configuration.calendar.date(byAdding: .hour, value: -amount, to: date)
        case .days:
            return configuration.calendar.date(byAdding: .day, value: -amount, to: date)
        case .weeks:
            return configuration.calendar.date(byAdding: .weekOfYear, value: -amount, to: date)
        case .single:
            return configuration.calendar.date(byAdding: .hour, value: -1, to: date) // Default to 1 hour
        }
    }
    
    private func splitIntoTimeSegments(_ text: String) -> [String] {
        // Split on temporal conjunctions
        let timeConjunctionPattern = #"\s+(?:then|after\s+that|later|before\s+that|earlier)\s+"#
        
        do {
            let regex = try NSRegularExpression(pattern: timeConjunctionPattern, options: [.caseInsensitive])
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

/// Result of time expression parsing
public struct TimeExpressionParseResult {
    /// Original input text
    public let originalText: String
    
    /// Successfully parsed time expression
    public let timeExpression: TimeExpression?
    
    /// Resolved date (if possible)
    public let resolvedDate: Date?
    
    /// Confidence score of the parsing (0.0 to 1.0)
    public let confidence: Float
    
    /// Method used for parsing
    public let parseMethod: TimeParseMethod
    
    /// Warnings generated during parsing
    public let warnings: [String]
    
    /// Whether parsing was successful
    public var isSuccessful: Bool {
        return timeExpression != nil && confidence > 0.0
    }
    
    /// Formatted date for display
    public var displayDate: String {
        guard let date = resolvedDate else { return "N/A" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

/// Methods used for parsing time expressions
public enum TimeParseMethod: String, CaseIterable {
    case none = "none"
    case relativeExpressions = "relative_expressions"
    case absoluteExpressions = "absolute_expressions"
    case durationBasedExpressions = "duration_based_expressions"
    case fuzzyExpressions = "fuzzy_expressions"
    
    public var description: String {
        switch self {
        case .none:
            return "No parsing method"
        case .relativeExpressions:
            return "Relative time expressions"
        case .absoluteExpressions:
            return "Absolute time expressions"
        case .durationBasedExpressions:
            return "Duration-based expressions"
        case .fuzzyExpressions:
            return "Fuzzy time expressions"
        }
    }
}

// Internal supporting types
private enum TimeExpressionHandler {
    case specificTimeOfDay(SpecificTimeOfDay)
    case relativeDay(Int)
    case durationAgo(TimeExpressionUnit)
    case durationAgoSpelled
    case fuzzyTime(FuzzyTimeType)
}

private enum SpecificTimeOfDay {
    case thisMorning, thisAfternoon, thisEvening, tonight, rightNow
    case yesterdayMorning, yesterdayAfternoon, yesterdayEvening, lastNight
}

// Using DurationUnit from DurationParser.swift
// Added .single case to handle "a minute/hour/day ago" patterns
private enum TimeExpressionUnit {
    case minutes, hours, days, weeks, single
}

private enum FuzzyTimeType {
    case earlierToday, laterToday, earlier, later, before, after
    case recently, justNow, aWhileAgo, someTimeAgo
}

// TimeUnit enum removed - using DurationUnit instead

private enum TimeParseHandler {
    case specificTime, hourOnly, dayOfWeek, monthDay, dayAndTime
    
    func resolve(match: NSTextCheckingResult, text: String, calendar: Calendar, referenceDate: Date) -> Date? {
        // Implementation would depend on the specific handler type
        // This is a simplified placeholder
        return referenceDate
    }
}

// MARK: - Convenience Methods

public extension TimeExpressionParser {
    
    /// Quick parsing with default configuration
    static func parseExpression(from text: String) -> Date? {
        let parser = TimeExpressionParser()
        return parser.parseExpression(from: text).resolvedDate
    }
    
    /// Parse with confidence threshold
    static func parseExpression(from text: String, minimumConfidence: Float) -> Date? {
        let parser = TimeExpressionParser()
        let result = parser.parseExpression(from: text)
        return result.confidence >= minimumConfidence ? result.resolvedDate : nil
    }
    
    /// Check if text contains a time expression
    static func containsTimeExpression(_ text: String) -> Bool {
        let parser = TimeExpressionParser()
        return parser.containsTimeExpression(text)
    }
}