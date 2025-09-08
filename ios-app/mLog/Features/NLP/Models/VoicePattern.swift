//
//  VoicePattern.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Represents a voice pattern for matching natural language input to structured data
public struct VoicePattern {
    
    // MARK: - Properties
    
    /// Unique identifier for the pattern
    public let id: UUID
    
    /// Human-readable name for the pattern
    public let name: String
    
    /// Regular expression pattern for matching input
    public let regex: String
    
    /// Type of metric this pattern applies to
    public let metricType: MetricType
    
    /// Priority level for pattern matching (higher = checked first)
    public let priority: Int
    
    /// Whether this pattern supports multiple metrics in one input
    public let supportsMultipleMetrics: Bool
    
    /// Capture group mappings for extracting data
    public let captureGroups: [String: CaptureGroupType]
    
    /// Examples of inputs that match this pattern
    public let examples: [String]
    
    /// Language/locale this pattern is designed for
    public let locale: Locale
    
    /// Whether this is a user-customizable pattern
    public let isCustomizable: Bool
    
    /// Creation timestamp
    public let createdAt: Date
    
    /// Last modified timestamp
    public let modifiedAt: Date
    
    // MARK: - Initialization
    
    public init(
        id: UUID = UUID(),
        name: String,
        regex: String,
        metricType: MetricType,
        priority: Int = 50,
        supportsMultipleMetrics: Bool = false,
        captureGroups: [String: CaptureGroupType] = [:],
        examples: [String] = [],
        locale: Locale = Locale.current,
        isCustomizable: Bool = false,
        createdAt: Date = Date(),
        modifiedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.regex = regex
        self.metricType = metricType
        self.priority = priority
        self.supportsMultipleMetrics = supportsMultipleMetrics
        self.captureGroups = captureGroups
        self.examples = examples
        self.locale = locale
        self.isCustomizable = isCustomizable
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}

// MARK: - Capture Group Types

/// Types of data that can be captured from voice input
public enum CaptureGroupType: String, Codable, CaseIterable {
    case numericValue = "numeric_value"
    case scaleValue = "scale_value"
    case booleanValue = "boolean_value"
    case textValue = "text_value"
    case duration = "duration"
    case timeExpression = "time_expression"
    case metricName = "metric_name"
    case unit = "unit"
    case qualifier = "qualifier"
    
    /// Human-readable description of the capture group type
    public var description: String {
        switch self {
        case .numericValue:
            return "Numeric value (e.g., 5, 3.14, twenty)"
        case .scaleValue:
            return "Scale rating (e.g., 7 out of 10, good)"
        case .booleanValue:
            return "Yes/no value (e.g., yes, no, true, false)"
        case .textValue:
            return "Free text content"
        case .duration:
            return "Time duration (e.g., 30 minutes, 2 hours)"
        case .timeExpression:
            return "Time reference (e.g., this morning, an hour ago)"
        case .metricName:
            return "Name of the metric being referenced"
        case .unit:
            return "Unit of measurement (e.g., glasses, hours, steps)"
        case .qualifier:
            return "Additional context or qualifier"
        }
    }
}

// MARK: - Pattern Matching Result

/// Result of attempting to match a voice pattern against input text
public struct PatternMatch {
    /// The pattern that was matched
    public let pattern: VoicePattern
    
    /// Confidence score of the match (0.0 to 1.0)
    public let confidence: Float
    
    /// Extracted capture groups and their values
    public let capturedGroups: [String: String]
    
    /// Full text that was matched
    public let matchedText: String
    
    /// Range in the original input where the match occurred
    public let matchRange: NSRange
    
    public init(
        pattern: VoicePattern,
        confidence: Float,
        capturedGroups: [String: String],
        matchedText: String,
        matchRange: NSRange
    ) {
        self.pattern = pattern
        self.confidence = confidence
        self.capturedGroups = capturedGroups
        self.matchedText = matchedText
        self.matchRange = matchRange
    }
}

// MARK: - Predefined Patterns

public extension VoicePattern {
    
    /// Collection of default voice patterns for common metric types
    static let defaultPatterns: [VoicePattern] = [
        // Numeric patterns
        .numericWaterIntake,
        .numericSteps,
        .numericWeight,
        .numericGeneral,
        
        // Scale patterns
        .scaleMood,
        .scaleEnergy,
        .scaleGeneral,
        
        // Boolean patterns
        .booleanExercise,
        .booleanVitamins,
        .booleanGeneral,
        
        // Duration patterns
        .durationSleep,
        .durationMeditation,
        .durationExercise,
        
        // Time expression patterns
        .timeThisMorning,
        .timeEarlierToday,
        .timeLastNight,
        
        // Multi-metric patterns
        .multipleMetrics
    ]
    
    // MARK: - Numeric Patterns
    
    static let numericWaterIntake = VoicePattern(
        name: "Water Intake Numeric",
        regex: #"(?:I\s+(?:drank|had|consumed)|my\s+water\s+intake\s+(?:is|was))\s+(\d+(?:\.\d+)?)\s*(?:glasses?|cups?|liters?|l|ounces?|oz)?\s*(?:of\s+water)?"#,
        metricType: .numeric,
        priority: 80,
        captureGroups: ["1": .numericValue],
        examples: [
            "I drank 8 glasses of water",
            "My water intake is 2.5 liters",
            "I had 64 ounces of water"
        ]
    )
    
    static let numericSteps = VoicePattern(
        name: "Steps Numeric",
        regex: #"(?:I\s+(?:walked|took)|my\s+steps\s+(?:are|were))\s+(\d+(?:,\d{3})*)\s*steps?"#,
        metricType: .numeric,
        priority: 80,
        captureGroups: ["1": .numericValue],
        examples: [
            "I walked 10,000 steps",
            "My steps are 12,500",
            "I took 8000 steps"
        ]
    )
    
    static let numericWeight = VoicePattern(
        name: "Weight Numeric",
        regex: #"(?:I\s+weigh|my\s+weight\s+(?:is|was))\s+(\d+(?:\.\d+)?)\s*(?:kg|kilograms?|lbs?|pounds?)"#,
        metricType: .numeric,
        priority: 80,
        captureGroups: ["1": .numericValue],
        examples: [
            "I weigh 70.5 kg",
            "My weight is 155 pounds",
            "I weigh 68.2 kilograms"
        ]
    )
    
    static let numericGeneral = VoicePattern(
        name: "General Numeric",
        regex: #"(?:my\s+)?(\w+(?:\s+\w+)?)\s+(?:is|was|are|were)\s+(\d+(?:\.\d+)?)\s*(\w+)?"#,
        metricType: .numeric,
        priority: 40,
        captureGroups: [
            "1": .metricName,
            "2": .numericValue,
            "3": .unit
        ],
        examples: [
            "My caffeine intake is 3 cups",
            "Blood pressure was 120",
            "Heart rate is 72 bpm"
        ]
    )
    
    // MARK: - Scale Patterns
    
    static let scaleMood = VoicePattern(
        name: "Mood Scale",
        regex: #"(?:I\s+(?:feel|felt)|my\s+mood\s+(?:is|was))\s+(?:(\d+)(?:\s*(?:out\s+of|/)\s*\d+)?|(?:very\s+)?(terrible|bad|poor|ok|good|great|excellent|perfect))"#,
        metricType: .scale,
        priority: 90,
        captureGroups: [
            "1": .scaleValue,
            "2": .scaleValue
        ],
        examples: [
            "I feel good",
            "My mood is 8 out of 10",
            "I felt terrible",
            "My mood was 6"
        ]
    )
    
    static let scaleEnergy = VoicePattern(
        name: "Energy Level Scale",
        regex: #"(?:I\s+(?:feel|am)|my\s+energy\s+(?:is|was))\s+(?:(\d+)(?:\s*(?:out\s+of|/)\s*\d+)?|(?:very\s+)?(exhausted|low|moderate|high|energized))"#,
        metricType: .scale,
        priority: 90,
        captureGroups: [
            "1": .scaleValue,
            "2": .scaleValue
        ],
        examples: [
            "I feel energized",
            "My energy is 4 out of 5",
            "I am exhausted",
            "My energy was 3"
        ]
    )
    
    static let scaleGeneral = VoicePattern(
        name: "General Scale",
        regex: #"(?:my\s+)?(\w+(?:\s+\w+)?)\s+(?:is|was)\s+(?:(\d+)(?:\s*(?:out\s+of|/)\s*\d+)?|(very\s+)?\w+)"#,
        metricType: .scale,
        priority: 30,
        captureGroups: [
            "1": .metricName,
            "2": .scaleValue,
            "3": .qualifier
        ],
        examples: [
            "My stress level is 7",
            "Anxiety was very high",
            "Sleep quality is 8 out of 10"
        ]
    )
    
    // MARK: - Boolean Patterns
    
    static let booleanExercise = VoicePattern(
        name: "Exercise Boolean",
        regex: #"I\s+(?:(did|didn't|did\s+not)\s+)?(?:exercise|work\s+out|went\s+to\s+the\s+gym)(?:\s+today)?"#,
        metricType: .boolean,
        priority: 85,
        captureGroups: ["1": .booleanValue],
        examples: [
            "I exercised today",
            "I didn't work out",
            "I went to the gym"
        ]
    )
    
    static let booleanVitamins = VoicePattern(
        name: "Vitamins Boolean",
        regex: #"I\s+(?:(did|didn't|did\s+not)\s+)?(?:take|took)\s+(?:my\s+)?vitamins?"#,
        metricType: .boolean,
        priority: 85,
        captureGroups: ["1": .booleanValue],
        examples: [
            "I took my vitamins",
            "I didn't take vitamins",
            "I took vitamins today"
        ]
    )
    
    static let booleanGeneral = VoicePattern(
        name: "General Boolean",
        regex: #"I\s+(?:(did|didn't|did\s+not)\s+)?(\w+(?:\s+\w+)*?)(?:\s+today|\s+yesterday)?"#,
        metricType: .boolean,
        priority: 20,
        captureGroups: [
            "1": .booleanValue,
            "2": .metricName
        ],
        examples: [
            "I meditated today",
            "I didn't read",
            "I journaled yesterday"
        ]
    )
    
    // MARK: - Duration Patterns
    
    static let durationSleep = VoicePattern(
        name: "Sleep Duration",
        regex: #"I\s+slept\s+(?:for\s+)?(\d+(?:\.\d+)?)\s*(hours?|hrs?|minutes?|mins?)"#,
        metricType: .duration,
        priority: 90,
        captureGroups: [
            "1": .numericValue,
            "2": .unit
        ],
        examples: [
            "I slept for 8 hours",
            "I slept 7.5 hrs",
            "I slept for 450 minutes"
        ]
    )
    
    static let durationMeditation = VoicePattern(
        name: "Meditation Duration",
        regex: #"I\s+meditated\s+(?:for\s+)?(\d+(?:\.\d+)?)\s*(hours?|hrs?|minutes?|mins?)"#,
        metricType: .duration,
        priority: 90,
        captureGroups: [
            "1": .numericValue,
            "2": .unit
        ],
        examples: [
            "I meditated for 20 minutes",
            "I meditated 1 hour",
            "I meditated for 30 mins"
        ]
    )
    
    static let durationExercise = VoicePattern(
        name: "Exercise Duration",
        regex: #"I\s+(?:exercised|worked\s+out)\s+(?:for\s+)?(\d+(?:\.\d+)?)\s*(hours?|hrs?|minutes?|mins?)"#,
        metricType: .duration,
        priority: 90,
        captureGroups: [
            "1": .numericValue,
            "2": .unit
        ],
        examples: [
            "I exercised for 45 minutes",
            "I worked out 1.5 hours",
            "I exercised for 60 mins"
        ]
    )
    
    // MARK: - Time Expression Patterns
    
    static let timeThisMorning = VoicePattern(
        name: "This Morning Time",
        regex: #"(this\s+morning)"#,
        metricType: .text,
        priority: 60,
        captureGroups: ["1": .timeExpression],
        examples: ["this morning"]
    )
    
    static let timeEarlierToday = VoicePattern(
        name: "Earlier Today Time",
        regex: #"(earlier\s+today|today)"#,
        metricType: .text,
        priority: 60,
        captureGroups: ["1": .timeExpression],
        examples: ["earlier today", "today"]
    )
    
    static let timeLastNight = VoicePattern(
        name: "Last Night Time",
        regex: #"(last\s+night|yesterday\s+evening)"#,
        metricType: .text,
        priority: 60,
        captureGroups: ["1": .timeExpression],
        examples: ["last night", "yesterday evening"]
    )
    
    // MARK: - Multi-metric Patterns
    
    static let multipleMetrics = VoicePattern(
        name: "Multiple Metrics",
        regex: #"((?:\w+\s+(?:is|was)\s+\w+(?:\s*,\s*)?)+)"#,
        metricType: .text,
        priority: 70,
        supportsMultipleMetrics: true,
        captureGroups: ["1": .textValue],
        examples: [
            "Mood is good, energy was high",
            "Water intake is 8 glasses, steps are 10000"
        ]
    )
}

// MARK: - Codable Conformance

extension VoicePattern: Codable {
    
    private enum CodingKeys: String, CodingKey {
        case id, name, regex, metricType, priority
        case supportsMultipleMetrics, captureGroups, examples
        case locale = "localeIdentifier"
        case isCustomizable, createdAt, modifiedAt
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        regex = try container.decode(String.self, forKey: .regex)
        metricType = try container.decode(MetricType.self, forKey: .metricType)
        priority = try container.decode(Int.self, forKey: .priority)
        supportsMultipleMetrics = try container.decode(Bool.self, forKey: .supportsMultipleMetrics)
        captureGroups = try container.decode([String: CaptureGroupType].self, forKey: .captureGroups)
        examples = try container.decode([String].self, forKey: .examples)
        
        let localeIdentifier = try container.decode(String.self, forKey: .locale)
        locale = Locale(identifier: localeIdentifier)
        
        isCustomizable = try container.decode(Bool.self, forKey: .isCustomizable)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(regex, forKey: .regex)
        try container.encode(metricType, forKey: .metricType)
        try container.encode(priority, forKey: .priority)
        try container.encode(supportsMultipleMetrics, forKey: .supportsMultipleMetrics)
        try container.encode(captureGroups, forKey: .captureGroups)
        try container.encode(examples, forKey: .examples)
        try container.encode(locale.identifier, forKey: .locale)
        try container.encode(isCustomizable, forKey: .isCustomizable)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(modifiedAt, forKey: .modifiedAt)
    }
}

// MARK: - Identifiable & Hashable

extension VoicePattern: Identifiable, Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public static func == (lhs: VoicePattern, rhs: VoicePattern) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - Pattern Validation

public extension VoicePattern {
    
    /// Validate that the pattern is properly configured
    func validate() throws {
        // Validate name
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ValidationError.emptyName
        }
        
        // Validate regex pattern
        do {
            _ = try NSRegularExpression(pattern: regex, options: [.caseInsensitive])
        } catch {
            throw ValidationError.invalidRegex(error.localizedDescription)
        }
        
        // Validate priority range
        guard priority >= 0 && priority <= 100 else {
            throw ValidationError.invalidPriority
        }
        
        // Validate capture groups
        for (groupNumber, groupType) in captureGroups {
            guard Int(groupNumber) != nil else {
                throw ValidationError.invalidCaptureGroupNumber(groupNumber)
            }
        }
    }
    
    enum ValidationError: LocalizedError {
        case emptyName
        case invalidRegex(String)
        case invalidPriority
        case invalidCaptureGroupNumber(String)
        
        public var errorDescription: String? {
            switch self {
            case .emptyName:
                return "Pattern name cannot be empty"
            case .invalidRegex(let message):
                return "Invalid regex pattern: \(message)"
            case .invalidPriority:
                return "Priority must be between 0 and 100"
            case .invalidCaptureGroupNumber(let group):
                return "Invalid capture group number: \(group)"
            }
        }
    }
}