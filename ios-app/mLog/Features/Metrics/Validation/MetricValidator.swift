//
//  MetricValidator.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Validation service for metric operations
public final class MetricValidator {
    
    // MARK: - Guest Mode Limits
    
    /// Maximum number of metrics allowed in guest mode
    public static let maxGuestMetrics = 5
    
    /// Maximum number of entries per day in guest mode
    public static let maxEntriesPerDay = 50
    
    // MARK: - Metric Validation
    
    /// Validate metric creation request
    /// - Parameters:
    ///   - metric: The metric to validate
    ///   - existingMetrics: Current metrics to check for duplicates
    /// - Throws: Validation errors if metric is invalid
    public static func validateMetricCreation(
        _ metric: GuestMetric,
        existingMetrics: [GuestMetric]
    ) throws {
        // Basic metric validation
        try metric.validate()
        
        // Check guest mode limits
        try validateGuestModeMetricLimit(existingMetrics: existingMetrics)
        
        // Check for duplicate names
        try validateUniqueMetricName(metric.name, existingMetrics: existingMetrics, excludingId: nil)
        
        // Validate metric configuration
        try validateMetricConfiguration(metric)
        
        // Validate display properties
        try validateDisplayProperties(metric)
    }
    
    /// Validate metric update request
    /// - Parameters:
    ///   - metric: The updated metric to validate
    ///   - existingMetrics: Current metrics to check for duplicates
    /// - Throws: Validation errors if metric is invalid
    public static func validateMetricUpdate(
        _ metric: GuestMetric,
        existingMetrics: [GuestMetric]
    ) throws {
        // Basic metric validation
        try metric.validate()
        
        // Check for duplicate names (excluding the current metric)
        try validateUniqueMetricName(metric.name, existingMetrics: existingMetrics, excludingId: metric.id)
        
        // Validate metric configuration
        try validateMetricConfiguration(metric)
        
        // Validate display properties
        try validateDisplayProperties(metric)
    }
    
    /// Validate metric deletion request
    /// - Parameters:
    ///   - metricId: ID of metric to delete
    ///   - existingMetrics: Current metrics
    ///   - hasEntries: Whether the metric has associated entries
    /// - Throws: Validation errors if deletion is not allowed
    public static func validateMetricDeletion(
        metricId: String,
        existingMetrics: [GuestMetric],
        hasEntries: Bool
    ) throws {
        // Check if metric exists
        guard existingMetrics.contains(where: { $0.id == metricId }) else {
            throw ValidationError.metricNotFound
        }
        
        // Warn about data loss if metric has entries
        if hasEntries {
            throw ValidationError.metricHasEntries
        }
    }
    
    // MARK: - Entry Validation
    
    /// Validate entry creation request
    /// - Parameters:
    ///   - entry: The entry to validate
    ///   - metric: The metric this entry belongs to
    ///   - dailyEntryCount: Number of entries already logged today
    /// - Throws: Validation errors if entry is invalid
    public static func validateEntryCreation(
        _ entry: GuestEntry,
        for metric: GuestMetric,
        dailyEntryCount: Int
    ) throws {
        // Basic entry validation
        try entry.validate()
        
        // Check guest mode daily limit
        try validateDailyEntryLimit(currentCount: dailyEntryCount)
        
        // Validate entry value against metric configuration
        try metric.validateValue(entry.value.rawValue)
        
        // Additional metric-specific validation
        try validateEntryForMetricType(entry, metric: metric)
    }
    
    /// Validate entry update request
    /// - Parameters:
    ///   - entry: The updated entry to validate
    ///   - metric: The metric this entry belongs to
    /// - Throws: Validation errors if entry is invalid
    public static func validateEntryUpdate(
        _ entry: GuestEntry,
        for metric: GuestMetric
    ) throws {
        // Basic entry validation
        try entry.validate()
        
        // Validate entry value against metric configuration
        try metric.validateValue(entry.value.rawValue)
        
        // Additional metric-specific validation
        try validateEntryForMetricType(entry, metric: metric)
    }
    
    // MARK: - Batch Operations Validation
    
    /// Validate batch metric creation
    /// - Parameters:
    ///   - metrics: Metrics to create
    ///   - existingMetrics: Current metrics
    /// - Throws: Validation errors if any metric is invalid
    public static func validateBatchMetricCreation(
        _ metrics: [GuestMetric],
        existingMetrics: [GuestMetric]
    ) throws {
        // Check if batch would exceed limit
        let totalMetrics = existingMetrics.count + metrics.count
        if totalMetrics > maxGuestMetrics {
            throw ValidationError.exceedsGuestMetricLimit(current: existingMetrics.count, attempting: metrics.count, limit: maxGuestMetrics)
        }
        
        // Validate each metric
        var allMetrics = existingMetrics
        for metric in metrics {
            try validateMetricCreation(metric, existingMetrics: allMetrics)
            allMetrics.append(metric) // Add to list for subsequent duplicate checks
        }
        
        // Check for duplicates within the batch
        try validateNoDuplicatesInBatch(metrics)
    }
    
    /// Validate batch entry creation
    /// - Parameters:
    ///   - entries: Entries to create
    ///   - metrics: Available metrics
    ///   - dailyEntryCount: Current number of entries today
    /// - Throws: Validation errors if any entry is invalid
    public static func validateBatchEntryCreation(
        _ entries: [GuestEntry],
        metrics: [GuestMetric],
        dailyEntryCount: Int
    ) throws {
        // Check if batch would exceed daily limit
        let totalEntries = dailyEntryCount + entries.count
        if totalEntries > maxEntriesPerDay {
            throw ValidationError.exceedsDailyEntryLimit(current: dailyEntryCount, attempting: entries.count, limit: maxEntriesPerDay)
        }
        
        // Validate each entry
        for entry in entries {
            guard let metric = metrics.first(where: { $0.id == entry.metricId }) else {
                throw ValidationError.metricNotFound
            }
            
            try validateEntryCreation(entry, for: metric, dailyEntryCount: dailyEntryCount)
        }
    }
    
    // MARK: - Template Validation
    
    /// Validate default metric template
    /// - Parameter template: The template to validate
    /// - Throws: Validation errors if template is invalid
    public static func validateTemplate(_ template: DefaultMetric) throws {
        try template.validate()
    }
    
    /// Validate template selection for guest mode
    /// - Parameters:
    ///   - selectedTemplates: Templates user selected
    ///   - existingMetrics: Current metrics
    /// - Throws: Validation errors if selection is invalid
    public static func validateTemplateSelection(
        _ selectedTemplates: [DefaultMetric],
        existingMetrics: [GuestMetric]
    ) throws {
        // Check if selection would exceed limit
        let totalMetrics = existingMetrics.count + selectedTemplates.count
        if totalMetrics > maxGuestMetrics {
            throw ValidationError.exceedsGuestMetricLimit(
                current: existingMetrics.count,
                attempting: selectedTemplates.count,
                limit: maxGuestMetrics
            )
        }
        
        // Validate each template
        for template in selectedTemplates {
            try validateTemplate(template)
        }
        
        // Check for duplicate names with existing metrics
        for template in selectedTemplates {
            try validateUniqueMetricName(template.name, existingMetrics: existingMetrics, excludingId: nil)
        }
        
        // Check for duplicates within selection
        let names = selectedTemplates.map { $0.name }
        let uniqueNames = Set(names)
        if names.count != uniqueNames.count {
            throw ValidationError.duplicateNamesInSelection
        }
    }
    
    // MARK: - Private Validation Helpers
    
    private static func validateGuestModeMetricLimit(existingMetrics: [GuestMetric]) throws {
        if existingMetrics.count >= maxGuestMetrics {
            throw ValidationError.exceedsGuestMetricLimit(
                current: existingMetrics.count,
                attempting: 1,
                limit: maxGuestMetrics
            )
        }
    }
    
    private static func validateUniqueMetricName(
        _ name: String,
        existingMetrics: [GuestMetric],
        excludingId: String?
    ) throws {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        let duplicate = existingMetrics.first { metric in
            guard metric.id != excludingId else { return false }
            return metric.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == trimmedName
        }
        
        if duplicate != nil {
            throw ValidationError.duplicateMetricName(name)
        }
    }
    
    private static func validateMetricConfiguration(_ metric: GuestMetric) throws {
        // Validate configuration based on metric type
        switch metric.type {
        case .numeric:
            try validateNumericConfiguration(metric.configuration as! NumericConfiguration)
        case .scale:
            try validateScaleConfiguration(metric.configuration as! ScaleConfiguration)
        case .boolean:
            try validateBooleanConfiguration(metric.configuration as! BooleanConfiguration)
        case .text:
            try validateTextConfiguration(metric.configuration as! TextConfiguration)
        case .duration:
            try validateDurationConfiguration(metric.configuration as! DurationConfiguration)
        case .photo:
            try validatePhotoConfiguration(metric.configuration as! PhotoConfiguration)
        }
    }
    
    private static func validateNumericConfiguration(_ config: NumericConfiguration) throws {
        // Validate unit length
        if config.unit.count > 20 {
            throw ValidationError.unitTooLong
        }
        
        // Validate min/max range
        if let min = config.minimumValue, let max = config.maximumValue {
            if min >= max {
                throw ValidationError.invalidRange
            }
        }
        
        // Validate decimal places
        if config.decimalPlaces < 0 || config.decimalPlaces > 3 {
            throw ValidationError.invalidDecimalPlaces
        }
    }
    
    private static func validateScaleConfiguration(_ config: ScaleConfiguration) throws {
        // Validate scale range
        if config.maximumValue <= config.minimumValue {
            throw ValidationError.invalidScaleRange
        }
        
        if config.maximumValue - config.minimumValue > 20 {
            throw ValidationError.scaleRangeTooLarge
        }
        
        // Validate labels if provided
        if let labels = config.labels {
            let expectedCount = config.maximumValue - config.minimumValue + 1
            if labels.count != expectedCount {
                throw ValidationError.incorrectLabelCount(expected: expectedCount, actual: labels.count)
            }
            
            // Check label length
            for label in labels {
                if label.count > 50 {
                    throw ValidationError.labelTooLong
                }
            }
        }
    }
    
    private static func validateBooleanConfiguration(_ config: BooleanConfiguration) throws {
        // Validate label lengths
        if config.trueLabel.count > 50 || config.falseLabel.count > 50 {
            throw ValidationError.labelTooLong
        }
        
        // Ensure labels are not empty
        if config.trueLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
           config.falseLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ValidationError.emptyLabel
        }
    }
    
    private static func validateTextConfiguration(_ config: TextConfiguration) throws {
        // Validate max length
        if config.maxLength < 0 || config.maxLength > 10000 {
            throw ValidationError.invalidTextMaxLength
        }
        
        // Validate placeholder
        if config.placeholder.count > 100 {
            throw ValidationError.placeholderTooLong
        }
    }
    
    private static func validateDurationConfiguration(_ config: DurationConfiguration) throws {
        // Validate duration range
        if let min = config.minimumDuration, let max = config.maximumDuration {
            if min >= max {
                throw ValidationError.invalidDurationRange
            }
        }
        
        // Validate reasonable limits
        if let max = config.maximumDuration {
            // Max 7 days
            if max > 7 * 24 * 3600 {
                throw ValidationError.durationRangeTooLarge
            }
        }
    }
    
    private static func validatePhotoConfiguration(_ config: PhotoConfiguration) throws {
        // Validate photo limits
        if config.maxPhotos < 1 || config.maxPhotos > 10 {
            throw ValidationError.invalidPhotoLimit
        }
    }
    
    private static func validateDisplayProperties(_ metric: GuestMetric) throws {
        // Validate color hex format
        if let colorHex = metric.colorHex {
            if !isValidHexColor(colorHex) {
                throw ValidationError.invalidColorHex
            }
        }
        
        // Validate icon name (basic check for SF Symbols format)
        if let iconName = metric.iconName {
            if iconName.isEmpty || iconName.count > 50 {
                throw ValidationError.invalidIconName
            }
        }
    }
    
    private static func validateDailyEntryLimit(currentCount: Int) throws {
        if currentCount >= maxEntriesPerDay {
            throw ValidationError.exceedsDailyEntryLimit(
                current: currentCount,
                attempting: 1,
                limit: maxEntriesPerDay
            )
        }
    }
    
    private static func validateEntryForMetricType(_ entry: GuestEntry, metric: GuestMetric) throws {
        // Additional validation based on metric type
        switch metric.type {
        case .text:
            if let textConfig = metric.configuration as? TextConfiguration {
                if let text = entry.value.rawValue as? String {
                    if !textConfig.allowsMultiline && text.contains("\n") {
                        throw ValidationError.multilineNotAllowed
                    }
                }
            }
        case .photo:
            // Photo-specific validation would go here
            break
        default:
            break
        }
    }
    
    private static func validateNoDuplicatesInBatch(_ metrics: [GuestMetric]) throws {
        let names = metrics.map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let uniqueNames = Set(names)
        
        if names.count != uniqueNames.count {
            throw ValidationError.duplicateNamesInBatch
        }
    }
    
    private static func isValidHexColor(_ hex: String) -> Bool {
        let cleanHex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        return cleanHex.count == 6 && cleanHex.allSatisfy { $0.isHexDigit }
    }
}

// MARK: - Validation Errors

public extension MetricValidator {
    enum ValidationError: LocalizedError {
        // Metric limits
        case exceedsGuestMetricLimit(current: Int, attempting: Int, limit: Int)
        case exceedsDailyEntryLimit(current: Int, attempting: Int, limit: Int)
        
        // Duplicate checking
        case duplicateMetricName(String)
        case duplicateNamesInSelection
        case duplicateNamesInBatch
        
        // Metric configuration
        case unitTooLong
        case invalidRange
        case invalidDecimalPlaces
        case invalidScaleRange
        case scaleRangeTooLarge
        case incorrectLabelCount(expected: Int, actual: Int)
        case labelTooLong
        case emptyLabel
        case invalidTextMaxLength
        case placeholderTooLong
        case invalidDurationRange
        case durationRangeTooLarge
        case invalidPhotoLimit
        
        // Display properties
        case invalidColorHex
        case invalidIconName
        
        // General
        case metricNotFound
        case metricHasEntries
        case multilineNotAllowed
        
        public var errorDescription: String? {
            switch self {
            // Metric limits
            case .exceedsGuestMetricLimit(let current, let attempting, let limit):
                return "Cannot create \(attempting) metric\(attempting == 1 ? "" : "s"). You have \(current)/\(limit) metrics. Guest mode allows up to \(limit) metrics."
                
            case .exceedsDailyEntryLimit(let current, let attempting, let limit):
                return "Cannot create \(attempting) entr\(attempting == 1 ? "y" : "ies"). You have logged \(current) entries today. Daily limit is \(limit) entries."
                
            // Duplicate checking
            case .duplicateMetricName(let name):
                return "A metric named '\(name)' already exists. Please choose a different name."
                
            case .duplicateNamesInSelection:
                return "Cannot select multiple metrics with the same name."
                
            case .duplicateNamesInBatch:
                return "Cannot create multiple metrics with the same name."
                
            // Metric configuration
            case .unitTooLong:
                return "Unit name cannot exceed 20 characters."
                
            case .invalidRange:
                return "Minimum value must be less than maximum value."
                
            case .invalidDecimalPlaces:
                return "Decimal places must be between 0 and 3."
                
            case .invalidScaleRange:
                return "Scale maximum must be greater than minimum."
                
            case .scaleRangeTooLarge:
                return "Scale range cannot exceed 20 points."
                
            case .incorrectLabelCount(let expected, let actual):
                return "Expected \(expected) labels for scale range, but got \(actual)."
                
            case .labelTooLong:
                return "Labels cannot exceed 50 characters."
                
            case .emptyLabel:
                return "Labels cannot be empty."
                
            case .invalidTextMaxLength:
                return "Text maximum length must be between 0 and 10,000 characters."
                
            case .placeholderTooLong:
                return "Placeholder text cannot exceed 100 characters."
                
            case .invalidDurationRange:
                return "Minimum duration must be less than maximum duration."
                
            case .durationRangeTooLarge:
                return "Maximum duration cannot exceed 7 days."
                
            case .invalidPhotoLimit:
                return "Photo limit must be between 1 and 10."
                
            // Display properties
            case .invalidColorHex:
                return "Invalid color format. Use 6-digit hex format (e.g., #FF0000)."
                
            case .invalidIconName:
                return "Invalid icon name. Must be a valid SF Symbol name."
                
            // General
            case .metricNotFound:
                return "Metric not found."
                
            case .metricHasEntries:
                return "Cannot delete metric that has recorded entries. This would result in data loss."
                
            case .multilineNotAllowed:
                return "This text field does not allow line breaks."
            }
        }
        
        public var recoverySuggestion: String? {
            switch self {
            case .exceedsGuestMetricLimit:
                return "Delete unused metrics or consider upgrading to a full account for unlimited metrics."
                
            case .exceedsDailyEntryLimit:
                return "Try logging fewer entries or wait until tomorrow to continue."
                
            case .duplicateMetricName:
                return "Try adding a number or descriptor to make the name unique."
                
            case .metricHasEntries:
                return "Archive the metric instead, or export your data before deleting."
                
            case .invalidColorHex:
                return "Use a color picker or enter a valid hex code like #FF0000."
                
            case .invalidIconName:
                return "Choose from the available SF Symbols or leave blank for default."
                
            default:
                return nil
            }
        }
    }
}

// MARK: - Character Extension

private extension Character {
    var isHexDigit: Bool {
        return self.isASCII && (self.isNumber || ("a"..."f").contains(self.lowercased().first!) || ("A"..."F").contains(self))
    }
}