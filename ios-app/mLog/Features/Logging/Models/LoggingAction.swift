//
//  LoggingAction.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Represents a quick action for logging metric values
public struct LoggingAction: Codable, Identifiable, Equatable, Hashable {
    
    // MARK: - Properties
    
    /// Unique identifier for the action
    public let id: String
    
    /// Associated metric ID
    public let metricId: String
    
    /// Display title for the action
    public let title: String
    
    /// Optional subtitle for additional context
    public let subtitle: String?
    
    /// Icon name (SF Symbol)
    public let iconName: String
    
    /// Background color hex code
    public let colorHex: String
    
    /// Predefined value to log when action is triggered
    public let defaultValue: EntryValue
    
    /// Whether this action supports custom value input
    public let allowsCustomValue: Bool
    
    /// Display order for sorting actions
    public let displayOrder: Int
    
    /// Whether this action is currently enabled
    public let isEnabled: Bool
    
    /// Optional confirmation message before logging
    public let confirmationMessage: String?
    
    /// Haptic feedback type for this action
    public let hapticFeedbackType: HapticFeedbackType
    
    // MARK: - Initialization
    
    public init(
        id: String = UUID().uuidString,
        metricId: String,
        title: String,
        subtitle: String? = nil,
        iconName: String,
        colorHex: String,
        defaultValue: EntryValue,
        allowsCustomValue: Bool = false,
        displayOrder: Int = 0,
        isEnabled: Bool = true,
        confirmationMessage: String? = nil,
        hapticFeedbackType: HapticFeedbackType = .light
    ) {
        self.id = id
        self.metricId = metricId
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.colorHex = colorHex
        self.defaultValue = defaultValue
        self.allowsCustomValue = allowsCustomValue
        self.displayOrder = displayOrder
        self.isEnabled = isEnabled
        self.confirmationMessage = confirmationMessage
        self.hapticFeedbackType = hapticFeedbackType
    }
    
    // MARK: - Computed Properties
    
    /// Display text combining title and subtitle
    public var displayText: String {
        if let subtitle = subtitle {
            return "\(title)\n\(subtitle)"
        }
        return title
    }
    
    /// Value display string
    public var valueDisplayString: String {
        switch defaultValue {
        case .numeric(let value):
            return String(format: "%.1f", value)
        case .scale(let value):
            return String(value)
        case .boolean(let value):
            return value ? "✓" : "✗"
        case .text(let value):
            return value.isEmpty ? "Add Note" : value
        case .duration(let interval):
            return formatDuration(interval)
        case .photo:
            return "📷"
        case .null:
            return "Log"
        }
    }
    
    /// Whether this action requires confirmation
    public var requiresConfirmation: Bool {
        return confirmationMessage != nil
    }
    
    // MARK: - Methods
    
    /// Validate the action configuration
    public func validate() throws {
        guard !id.isEmpty else {
            throw ValidationError.emptyId
        }
        
        guard !metricId.isEmpty else {
            throw ValidationError.emptyMetricId
        }
        
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ValidationError.emptyTitle
        }
        
        guard title.count <= 50 else {
            throw ValidationError.titleTooLong
        }
        
        if let subtitle = subtitle, subtitle.count > 100 {
            throw ValidationError.subtitleTooLong
        }
        
        guard !iconName.isEmpty else {
            throw ValidationError.emptyIconName
        }
        
        guard isValidHexColor(colorHex) else {
            throw ValidationError.invalidColorHex
        }
        
        try defaultValue.validate()
    }
    
    /// Create an entry with this action's default value
    public func createEntry(at date: Date = Date(), sessionId: String, notes: String? = nil) -> GuestEntry {
        return GuestEntry(
            metricId: metricId,
            value: defaultValue,
            recordedAt: date,
            notes: notes,
            sessionId: sessionId
        )
    }
    
    /// Create a copy with updated properties
    public func updating(
        title: String? = nil,
        subtitle: String? = nil,
        iconName: String? = nil,
        colorHex: String? = nil,
        defaultValue: EntryValue? = nil,
        allowsCustomValue: Bool? = nil,
        displayOrder: Int? = nil,
        isEnabled: Bool? = nil,
        confirmationMessage: String? = nil,
        hapticFeedbackType: HapticFeedbackType? = nil
    ) -> LoggingAction {
        return LoggingAction(
            id: self.id,
            metricId: self.metricId,
            title: title ?? self.title,
            subtitle: subtitle ?? self.subtitle,
            iconName: iconName ?? self.iconName,
            colorHex: colorHex ?? self.colorHex,
            defaultValue: defaultValue ?? self.defaultValue,
            allowsCustomValue: allowsCustomValue ?? self.allowsCustomValue,
            displayOrder: displayOrder ?? self.displayOrder,
            isEnabled: isEnabled ?? self.isEnabled,
            confirmationMessage: confirmationMessage ?? self.confirmationMessage,
            hapticFeedbackType: hapticFeedbackType ?? self.hapticFeedbackType
        )
    }
    
    // MARK: - Static Factory Methods
    
    /// Create default quick actions for a metric
    public static func defaultActions(for metric: GuestMetric) -> [LoggingAction] {
        switch metric.type {
        case .scale:
            return createScaleActions(for: metric)
        case .numeric:
            return createNumericActions(for: metric)
        case .boolean:
            return createBooleanActions(for: metric)
        case .text:
            return createTextActions(for: metric)
        case .duration:
            return createDurationActions(for: metric)
        case .photo:
            return createPhotoActions(for: metric)
        }
    }
    
    // MARK: - Private Helpers
    
    private func isValidHexColor(_ hex: String) -> Bool {
        let pattern = "^#[0-9A-Fa-f]{6}$"
        let regex = try? NSRegularExpression(pattern: pattern)
        let range = NSRange(location: 0, length: hex.utf16.count)
        return regex?.firstMatch(in: hex, options: [], range: range) != nil
    }
    
    private func formatDuration(_ interval: TimeInterval) -> String {
        let hours = Int(interval) / 3600
        let minutes = Int(interval) % 3600 / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
    
    // MARK: - Scale Action Factory
    
    private static func createScaleActions(for metric: GuestMetric) -> [LoggingAction] {
        guard let config = metric.configuration as? ScaleConfiguration else { return [] }
        
        var actions: [LoggingAction] = []
        let range = config.minimumValue...config.maximumValue
        
        // Create actions for key points on the scale
        if range.count <= 5 {
            // Small scale - create action for each value
            for value in range {
                let label = config.labelForValue(value) ?? String(value)
                let action = LoggingAction(
                    metricId: metric.id,
                    title: label,
                    subtitle: String(value),
                    iconName: getScaleIcon(value, range: range),
                    colorHex: metric.colorHex ?? "#007AFF",
                    defaultValue: .scale(value),
                    displayOrder: value - config.minimumValue,
                    hapticFeedbackType: .light
                )
                actions.append(action)
            }
        } else {
            // Large scale - create actions for low, medium, high
            let low = config.minimumValue
            let mid = (config.minimumValue + config.maximumValue) / 2
            let high = config.maximumValue
            
            let lowAction = LoggingAction(
                metricId: metric.id,
                title: config.labelForValue(low) ?? "Low",
                subtitle: String(low),
                iconName: "arrow.down.circle",
                colorHex: "#FF6B6B",
                defaultValue: .scale(low),
                displayOrder: 0,
                hapticFeedbackType: .light
            )
            
            let midAction = LoggingAction(
                metricId: metric.id,
                title: config.labelForValue(mid) ?? "Medium",
                subtitle: String(mid),
                iconName: "minus.circle",
                colorHex: "#FFE66D",
                defaultValue: .scale(mid),
                displayOrder: 1,
                hapticFeedbackType: .light
            )
            
            let highAction = LoggingAction(
                metricId: metric.id,
                title: config.labelForValue(high) ?? "High",
                subtitle: String(high),
                iconName: "arrow.up.circle",
                colorHex: "#4ECDC4",
                defaultValue: .scale(high),
                displayOrder: 2,
                hapticFeedbackType: .light
            )
            
            actions = [lowAction, midAction, highAction]
        }
        
        return actions
    }
    
    // MARK: - Numeric Action Factory
    
    private static func createNumericActions(for metric: GuestMetric) -> [LoggingAction] {
        guard let config = metric.configuration as? NumericConfiguration else { return [] }
        
        var actions: [LoggingAction] = []
        
        // Create common increment actions
        let increments: [Double] = config.allowsDecimals ? [0.5, 1.0, 2.0] : [1.0, 2.0, 5.0]
        
        for (index, increment) in increments.enumerated() {
            let action = LoggingAction(
                metricId: metric.id,
                title: "+\(formatNumber(increment))",
                subtitle: config.unit,
                iconName: getNumericIcon(increment),
                colorHex: metric.colorHex ?? "#007AFF",
                defaultValue: .numeric(increment),
                displayOrder: index,
                hapticFeedbackType: .light
            )
            actions.append(action)
        }
        
        return actions
    }
    
    // MARK: - Boolean Action Factory
    
    private static func createBooleanActions(for metric: GuestMetric) -> [LoggingAction] {
        guard let config = metric.configuration as? BooleanConfiguration else { return [] }
        
        let trueAction = LoggingAction(
            metricId: metric.id,
            title: config.trueLabel,
            subtitle: nil,
            iconName: "checkmark.circle.fill",
            colorHex: "#4ECDC4",
            defaultValue: .boolean(true),
            displayOrder: 0,
            hapticFeedbackType: .success
        )
        
        let falseAction = LoggingAction(
            metricId: metric.id,
            title: config.falseLabel,
            subtitle: nil,
            iconName: "xmark.circle.fill",
            colorHex: "#FF6B6B",
            defaultValue: .boolean(false),
            displayOrder: 1,
            hapticFeedbackType: .light
        )
        
        return [trueAction, falseAction]
    }
    
    // MARK: - Text Action Factory
    
    private static func createTextActions(for metric: GuestMetric) -> [LoggingAction] {
        let action = LoggingAction(
            metricId: metric.id,
            title: "Add Note",
            subtitle: "Tap to write",
            iconName: "text.cursor",
            colorHex: metric.colorHex ?? "#007AFF",
            defaultValue: .text(""),
            allowsCustomValue: true,
            displayOrder: 0,
            hapticFeedbackType: .light
        )
        
        return [action]
    }
    
    // MARK: - Duration Action Factory
    
    private static func createDurationActions(for metric: GuestMetric) -> [LoggingAction] {
        let commonDurations: [TimeInterval] = [
            15 * 60,    // 15 minutes
            30 * 60,    // 30 minutes
            60 * 60,    // 1 hour
            120 * 60    // 2 hours
        ]
        
        var actions: [LoggingAction] = []
        
        for (index, duration) in commonDurations.enumerated() {
            let action = LoggingAction(
                metricId: metric.id,
                title: formatDurationTitle(duration),
                subtitle: nil,
                iconName: "clock",
                colorHex: metric.colorHex ?? "#007AFF",
                defaultValue: .duration(duration),
                displayOrder: index,
                hapticFeedbackType: .light
            )
            actions.append(action)
        }
        
        return actions
    }
    
    // MARK: - Photo Action Factory
    
    private static func createPhotoActions(for metric: GuestMetric) -> [LoggingAction] {
        let cameraAction = LoggingAction(
            metricId: metric.id,
            title: "Take Photo",
            subtitle: nil,
            iconName: "camera",
            colorHex: metric.colorHex ?? "#007AFF",
            defaultValue: .photo(""),
            allowsCustomValue: true,
            displayOrder: 0,
            hapticFeedbackType: .light
        )
        
        let libraryAction = LoggingAction(
            metricId: metric.id,
            title: "Choose Photo",
            subtitle: nil,
            iconName: "photo.on.rectangle",
            colorHex: metric.colorHex ?? "#007AFF",
            defaultValue: .photo(""),
            allowsCustomValue: true,
            displayOrder: 1,
            hapticFeedbackType: .light
        )
        
        return [cameraAction, libraryAction]
    }
    
    // MARK: - Helper Functions
    
    private static func getScaleIcon(_ value: Int, range: ClosedRange<Int>) -> String {
        let percentage = Double(value - range.lowerBound) / Double(range.upperBound - range.lowerBound)
        
        switch percentage {
        case 0.0..<0.33:
            return "arrow.down.circle"
        case 0.33..<0.67:
            return "minus.circle"
        default:
            return "arrow.up.circle"
        }
    }
    
    private static func getNumericIcon(_ value: Double) -> String {
        switch value {
        case 0.5:
            return "plus.circle"
        case 1.0:
            return "plus.circle.fill"
        case 2.0:
            return "plus.square.fill"
        case 5.0:
            return "plus.rectangle.fill"
        default:
            return "plus"
        }
    }
    
    private static func formatNumber(_ number: Double) -> String {
        if number.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(number))
        } else {
            return String(format: "%.1f", number)
        }
    }
    
    private static func formatDurationTitle(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Haptic Feedback Type

/// Types of haptic feedback for logging actions
public enum HapticFeedbackType: String, Codable, CaseIterable {
    case light
    case medium
    case heavy
    case success
    case warning
    case error
    
    public var displayName: String {
        switch self {
        case .light:
            return "Light"
        case .medium:
            return "Medium"
        case .heavy:
            return "Heavy"
        case .success:
            return "Success"
        case .warning:
            return "Warning"
        case .error:
            return "Error"
        }
    }
}

// MARK: - Validation Errors

public extension LoggingAction {
    enum ValidationError: LocalizedError {
        case emptyId
        case emptyMetricId
        case emptyTitle
        case titleTooLong
        case subtitleTooLong
        case emptyIconName
        case invalidColorHex
        
        public var errorDescription: String? {
            switch self {
            case .emptyId:
                return "Action ID cannot be empty"
            case .emptyMetricId:
                return "Metric ID cannot be empty"
            case .emptyTitle:
                return "Action title cannot be empty"
            case .titleTooLong:
                return "Action title cannot exceed 50 characters"
            case .subtitleTooLong:
                return "Action subtitle cannot exceed 100 characters"
            case .emptyIconName:
                return "Icon name cannot be empty"
            case .invalidColorHex:
                return "Invalid color hex format"
            }
        }
    }
}

// MARK: - Collection Extensions

public extension Collection where Element == LoggingAction {
    
    /// Filter enabled actions
    var enabled: [LoggingAction] {
        return filter { $0.isEnabled }
    }
    
    /// Sort by display order
    var sortedByDisplayOrder: [LoggingAction] {
        return sorted { $0.displayOrder < $1.displayOrder }
    }
    
    /// Group by metric ID
    var groupedByMetric: [String: [LoggingAction]] {
        return Dictionary(grouping: self, by: { $0.metricId })
    }
    
    /// Find action by ID
    func action(withId id: String) -> LoggingAction? {
        return first { $0.id == id }
    }
    
    /// Filter actions for a specific metric
    func actions(forMetric metricId: String) -> [LoggingAction] {
        return filter { $0.metricId == metricId }
    }
}