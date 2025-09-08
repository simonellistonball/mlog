//
//  DefaultMetric.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Default metric templates for new guest sessions
public struct DefaultMetric: Identifiable {
    
    // MARK: - Properties
    
    public let name: String
    public let description: String
    public let type: MetricType
    public let configuration: MetricConfiguration
    public let colorHex: String
    public let iconName: String
    public let displayOrder: Int
    
    // MARK: - Identifiable
    
    public var id: String {
        return name.lowercased().replacingOccurrences(of: " ", with: "_")
    }
    
    /// Convert to OnboardingMetric enum case if available
    public var onboardingMetricKey: String? {
        switch name.lowercased() {
        case "mood": return "mood"
        case "energy level", "energy": return "energy"
        case "water intake", "water": return "water"  
        case "exercise": return "exercise"
        case "sleep duration", "sleep": return "sleep"
        case "stress": return "stress"
        case "productivity": return "productivity"
        case "gratitude": return "gratitude"
        case "social time": return "social_time"
        case "screen time": return "screen_time"
        default: return nil
        }
    }
    
    // MARK: - Initialization
    
    public init(
        name: String,
        description: String,
        type: MetricType,
        configuration: MetricConfiguration,
        colorHex: String,
        iconName: String,
        displayOrder: Int
    ) {
        self.name = name
        self.description = description
        self.type = type
        self.configuration = configuration
        self.colorHex = colorHex
        self.iconName = iconName
        self.displayOrder = displayOrder
    }
    
    // MARK: - Conversion to GuestMetric
    
    /// Convert default metric to GuestMetric instance
    public func toGuestMetric() -> GuestMetric {
        return GuestMetric(
            name: name,
            description: description,
            type: type,
            configuration: configuration,
            displayOrder: displayOrder,
            colorHex: colorHex,
            iconName: iconName
        )
    }
}

// MARK: - Default Metric Templates

public extension DefaultMetric {
    
    /// Collection of all default metric templates
    static let allTemplates: [DefaultMetric] = [
        .mood,
        .energyLevel,
        .waterIntake,
        .exercise,
        .sleepDuration
    ]
    
    /// Default Mood metric template
    static let mood = DefaultMetric(
        name: "Mood",
        description: "How are you feeling today?",
        type: .scale,
        configuration: ScaleConfiguration(
            minimumValue: 1,
            maximumValue: 10,
            labels: [
                "Terrible",      // 1
                "Very Bad",      // 2
                "Bad",           // 3
                "Poor",          // 4
                "OK",            // 5
                "Good",          // 6
                "Pretty Good",   // 7
                "Great",         // 8
                "Excellent",     // 9
                "Perfect"        // 10
            ],
            showNumericValues: true
        ),
        colorHex: "#FF6B6B",
        iconName: "face.smiling",
        displayOrder: 0
    )
    
    /// Default Energy Level metric template
    static let energyLevel = DefaultMetric(
        name: "Energy Level",
        description: "Your energy level throughout the day",
        type: .scale,
        configuration: ScaleConfiguration(
            minimumValue: 1,
            maximumValue: 5,
            labels: [
                "Exhausted",     // 1
                "Low",           // 2
                "Moderate",      // 3
                "High",          // 4
                "Energized"      // 5
            ],
            showNumericValues: true
        ),
        colorHex: "#4ECDC4",
        iconName: "bolt.fill",
        displayOrder: 1
    )
    
    /// Default Water Intake metric template
    static let waterIntake = DefaultMetric(
        name: "Water Intake",
        description: "Glasses of water consumed today",
        type: .numeric,
        configuration: NumericConfiguration(
            unit: "glasses",
            minimumValue: 0,
            maximumValue: 20,
            allowsDecimals: false,
            decimalPlaces: 0
        ),
        colorHex: "#45B7D1",
        iconName: "drop.fill",
        displayOrder: 2
    )
    
    /// Default Exercise metric template
    static let exercise = DefaultMetric(
        name: "Exercise",
        description: "Did you exercise today?",
        type: .boolean,
        configuration: BooleanConfiguration(
            trueLabel: "Exercised",
            falseLabel: "No Exercise"
        ),
        colorHex: "#96CEB4",
        iconName: "figure.run",
        displayOrder: 3
    )
    
    /// Default Sleep Duration metric template
    static let sleepDuration = DefaultMetric(
        name: "Sleep Duration",
        description: "How long did you sleep last night?",
        type: .duration,
        configuration: DurationConfiguration(
            unit: .hours,
            minimumDuration: 0,
            maximumDuration: 24 * 3600 // 24 hours in seconds
        ),
        colorHex: "#A8A8F0",
        iconName: "bed.double.fill",
        displayOrder: 4
    )
}

// MARK: - Additional Templates

public extension DefaultMetric {
    
    /// Get templates for specific metric types
    static func templates(for type: MetricType) -> [DefaultMetric] {
        return allTemplates.filter { $0.type == type }
    }
    
    /// Get templates by category
    static let wellnessTemplates: [DefaultMetric] = [.mood, .energyLevel, .sleepDuration]
    static let healthTemplates: [DefaultMetric] = [.waterIntake, .exercise]
    
    /// Category-specific template arrays for onboarding
    static let recommended: [DefaultMetric] = allTemplates
    static let popular: [DefaultMetric] = allTemplates
    static let health: [DefaultMetric] = healthTemplates
    static let wellness: [DefaultMetric] = wellnessTemplates
    static let allCases: [DefaultMetric] = allTemplates
    
    /// Additional template suggestions that users can choose from
    static let additionalTemplates: [DefaultMetric] = [
        // Health & Fitness
        DefaultMetric(
            name: "Steps",
            description: "Number of steps taken today",
            type: .numeric,
            configuration: NumericConfiguration(
                unit: "steps",
                minimumValue: 0,
                maximumValue: 50000,
                allowsDecimals: false
            ),
            colorHex: "#FF9500",
            iconName: "figure.walk",
            displayOrder: 10
        ),
        
        DefaultMetric(
            name: "Weight",
            description: "Daily weight measurement",
            type: .numeric,
            configuration: NumericConfiguration(
                unit: "kg",
                minimumValue: 0,
                maximumValue: 300,
                allowsDecimals: true,
                decimalPlaces: 1
            ),
            colorHex: "#AF52DE",
            iconName: "scalemass.fill",
            displayOrder: 11
        ),
        
        // Mental Health
        DefaultMetric(
            name: "Anxiety Level",
            description: "Rate your anxiety level",
            type: .scale,
            configuration: ScaleConfiguration(
                minimumValue: 1,
                maximumValue: 10,
                labels: [
                    "None", "Very Low", "Low", "Mild", "Moderate",
                    "High", "Very High", "Severe", "Very Severe", "Extreme"
                ]
            ),
            colorHex: "#FF3B30",
            iconName: "brain.head.profile",
            displayOrder: 12
        ),
        
        DefaultMetric(
            name: "Stress Level",
            description: "How stressed are you feeling?",
            type: .scale,
            configuration: ScaleConfiguration(
                minimumValue: 1,
                maximumValue: 5,
                labels: ["Very Low", "Low", "Moderate", "High", "Very High"]
            ),
            colorHex: "#FF6347",
            iconName: "exclamationmark.triangle.fill",
            displayOrder: 13
        ),
        
        // Habits & Activities
        DefaultMetric(
            name: "Meditation",
            description: "Time spent meditating",
            type: .duration,
            configuration: DurationConfiguration(
                unit: .minutes,
                minimumDuration: 0,
                maximumDuration: 7200 // 2 hours
            ),
            colorHex: "#32D74B",
            iconName: "leaf.fill",
            displayOrder: 14
        ),
        
        DefaultMetric(
            name: "Reading",
            description: "Time spent reading",
            type: .duration,
            configuration: DurationConfiguration(
                unit: .minutes,
                minimumDuration: 0,
                maximumDuration: 14400 // 4 hours
            ),
            colorHex: "#8E8E93",
            iconName: "book.fill",
            displayOrder: 15
        ),
        
        DefaultMetric(
            name: "Screen Time",
            description: "Hours of screen time",
            type: .duration,
            configuration: DurationConfiguration(
                unit: .hours,
                minimumDuration: 0,
                maximumDuration: 86400 // 24 hours
            ),
            colorHex: "#007AFF",
            iconName: "tv.fill",
            displayOrder: 16
        ),
        
        // Nutrition
        DefaultMetric(
            name: "Fruits & Vegetables",
            description: "Servings of fruits and vegetables",
            type: .numeric,
            configuration: NumericConfiguration(
                unit: "servings",
                minimumValue: 0,
                maximumValue: 20,
                allowsDecimals: false
            ),
            colorHex: "#34C759",
            iconName: "leaf.arrow.circlepath",
            displayOrder: 17
        ),
        
        DefaultMetric(
            name: "Caffeine Intake",
            description: "Cups of coffee or caffeinated drinks",
            type: .numeric,
            configuration: NumericConfiguration(
                unit: "cups",
                minimumValue: 0,
                maximumValue: 20,
                allowsDecimals: false
            ),
            colorHex: "#8B4513",
            iconName: "cup.and.saucer.fill",
            displayOrder: 18
        ),
        
        // Daily Habits
        DefaultMetric(
            name: "Vitamins Taken",
            description: "Did you take your vitamins?",
            type: .boolean,
            configuration: BooleanConfiguration(
                trueLabel: "Taken",
                falseLabel: "Not Taken"
            ),
            colorHex: "#FFD60A",
            iconName: "pills.fill",
            displayOrder: 19
        ),
        
        DefaultMetric(
            name: "Journal Entry",
            description: "Daily journal or notes",
            type: .text,
            configuration: TextConfiguration(
                maxLength: 1000,
                allowsMultiline: true,
                placeholder: "Write about your day..."
            ),
            colorHex: "#FF9500",
            iconName: "square.and.pencil",
            displayOrder: 20
        )
    ]
}

// MARK: - Template Categories

public extension DefaultMetric {
    
    /// Categorized template collections for easier browsing
    enum TemplateCategory: String, CaseIterable {
        case essential = "Essential"
        case health = "Health & Fitness"
        case mental = "Mental Health"
        case habits = "Daily Habits"
        case nutrition = "Nutrition"
        case custom = "Custom"
        
        var displayName: String {
            return rawValue
        }
        
        var icon: String {
            switch self {
            case .essential:
                return "star.fill"
            case .health:
                return "heart.fill"
            case .mental:
                return "brain.head.profile"
            case .habits:
                return "checkmark.circle.fill"
            case .nutrition:
                return "leaf.fill"
            case .custom:
                return "plus.circle.fill"
            }
        }
        
        var templates: [DefaultMetric] {
            switch self {
            case .essential:
                return DefaultMetric.allTemplates
            case .health:
                return [
                    DefaultMetric.exercise,
                    DefaultMetric.waterIntake,
                    DefaultMetric.sleepDuration
                ] + DefaultMetric.additionalTemplates.filter { 
                    ["Steps", "Weight", "Exercise"].contains($0.name) 
                }
            case .mental:
                return [DefaultMetric.mood] + DefaultMetric.additionalTemplates.filter { 
                    ["Anxiety Level", "Stress Level", "Meditation"].contains($0.name) 
                }
            case .habits:
                return DefaultMetric.additionalTemplates.filter { 
                    ["Reading", "Meditation", "Vitamins Taken", "Journal Entry"].contains($0.name) 
                }
            case .nutrition:
                return DefaultMetric.additionalTemplates.filter { 
                    ["Water Intake", "Fruits & Vegetables", "Caffeine Intake"].contains($0.name) 
                }
            case .custom:
                return [] // Custom templates are created by users
            }
        }
    }
}

// MARK: - Template Utilities

public extension DefaultMetric {
    
    /// Validate that a default metric template is properly configured
    func validate() throws {
        // Validate name
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ValidationError.emptyName
        }
        
        guard name.count <= 100 else {
            throw ValidationError.nameTooLong
        }
        
        // Validate description
        if description.count > 500 {
            throw ValidationError.descriptionTooLong
        }
        
        // Validate color hex
        guard isValidHexColor(colorHex) else {
            throw ValidationError.invalidColorHex
        }
        
        // Validate configuration matches type
        guard configuration.configType == type else {
            throw ValidationError.configurationTypeMismatch
        }
        
        // Validate display order
        guard displayOrder >= 0 else {
            throw ValidationError.invalidDisplayOrder
        }
    }
    
    /// Check if hex color string is valid
    private func isValidHexColor(_ hex: String) -> Bool {
        let cleanHex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        return cleanHex.count == 6 && cleanHex.allSatisfy { $0.isHexDigit }
    }
}

// MARK: - Validation Errors

public extension DefaultMetric {
    enum ValidationError: LocalizedError {
        case emptyName
        case nameTooLong
        case descriptionTooLong
        case invalidColorHex
        case configurationTypeMismatch
        case invalidDisplayOrder
        
        public var errorDescription: String? {
            switch self {
            case .emptyName:
                return "Template name cannot be empty"
            case .nameTooLong:
                return "Template name cannot exceed 100 characters"
            case .descriptionTooLong:
                return "Template description cannot exceed 500 characters"
            case .invalidColorHex:
                return "Invalid hex color format"
            case .configurationTypeMismatch:
                return "Configuration type does not match metric type"
            case .invalidDisplayOrder:
                return "Display order must be non-negative"
            }
        }
    }
}

// MARK: - Character Extension

private extension Character {
    var isHexDigit: Bool {
        return self.isASCII && (self.isNumber || ("a"..."f").contains(self.lowercased().first!))
    }
}