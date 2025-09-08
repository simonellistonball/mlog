//
//  QuickLogIntent.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import AppIntents
import WidgetKit
import SwiftUI

// MARK: - Quick Log App Intent

/// App intent for quickly logging a metric value from widgets
@available(iOS 16.0, *)
public struct QuickLogAppIntent: AppIntent {
    static public var title: LocalizedStringResource = "Quick Log Metric"
    static public var description = IntentDescription("Quickly log a value for a specific metric")
    
    /// The metric to log
    @Parameter(title: "Metric")
    public var metric: MetricEntity
    
    /// Optional value to log (for numeric/scale metrics)
    @Parameter(title: "Value", default: nil)
    public var value: Double?
    
    /// Optional boolean value (for boolean metrics)
    @Parameter(title: "Boolean Value", default: nil)
    public var boolValue: Bool?
    
    /// Optional text value (for text metrics)
    @Parameter(title: "Text Value", default: nil)
    public var textValue: String?
    
    public init() {}
    
    public init(metric: MetricEntity, value: Double? = nil, boolValue: Bool? = nil, textValue: String? = nil) {
        self.metric = metric
        self.value = value
        self.boolValue = boolValue
        self.textValue = textValue
    }
    
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let dataManager = WidgetDataManager.shared
        
        // Get the metric details
        guard let widgetMetric = dataManager.getMetric(by: metric.id) else {
            throw QuickLogError.metricNotFound
        }
        
        // Determine the value to log based on metric type
        let logValue: Any
        
        switch widgetMetric.type {
        case .boolean:
            if let boolValue = boolValue {
                logValue = boolValue
            } else {
                // Toggle the last value or default to true
                let lastBoolValue = parseLastBooleanValue(from: widgetMetric.lastValue)
                logValue = !lastBoolValue
            }
            
        case .numeric, .duration:
            if let value = value {
                logValue = value
            } else {
                // Increment the last value or default to 1
                let lastNumericValue = parseLastNumericValue(from: widgetMetric.lastValue)
                logValue = lastNumericValue + 1.0
            }
            
        case .scale:
            if let value = value {
                logValue = max(1, min(10, Int(value))) // Ensure scale is 1-10
            } else {
                logValue = 5 // Default to middle value
            }
            
        case .text:
            logValue = textValue ?? "Quick log entry"
            
        case .photo:
            throw QuickLogError.photoNotSupported
        }
        
        // Log the value
        let success = dataManager.logQuickEntry(metricId: metric.id, value: logValue)
        
        if success {
            // Update widget timelines
            dataManager.requestWidgetRefresh()
            
            // Return success dialog
            return .result(dialog: IntentDialog("Logged \(formatValue(logValue, for: widgetMetric)) for \(widgetMetric.name)"))
        } else {
            throw QuickLogError.loggingFailed
        }
    }
    
    // MARK: - Helper Methods
    
    private func parseLastBooleanValue(from lastValue: String?) -> Bool {
        guard let lastValue = lastValue?.lowercased() else { return false }
        return lastValue == "yes" || lastValue == "true" || lastValue == "1"
    }
    
    private func parseLastNumericValue(from lastValue: String?) -> Double {
        guard let lastValue = lastValue,
              let value = Double(lastValue.components(separatedBy: " ").first ?? "") else {
            return 0.0
        }
        return value
    }
    
    private func formatValue(_ value: Any, for metric: WidgetMetric) -> String {
        switch metric.type {
        case .boolean:
            return (value as? Bool) == true ? "Yes" : "No"
        case .numeric:
            let numValue = value as? Double ?? 0
            let unit = metric.unit.isEmpty ? "" : " \(metric.unit)"
            return "\(Int(numValue))\(unit)"
        case .scale:
            return "\(value)/10"
        case .text:
            return "\"\(value)\""
        default:
            return "\(value)"
        }
    }
}

// MARK: - Metric Entity

/// Entity representing a metric for use in intents
@available(iOS 16.0, *)
public struct MetricEntity: AppEntity {
    public static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Metric")
    public static var defaultQuery = MetricEntityQuery()
    
    public let id: String
    public let name: String
    public let iconName: String
    public let colorHex: String
    public let type: WidgetMetricType
    
    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: LocalizedStringResource(stringLiteral: type.rawValue.capitalized),
            image: .init(systemName: iconName.isEmpty ? type.defaultIcon : iconName)
        )
    }
    
    public init(id: String, name: String, iconName: String, colorHex: String, type: WidgetMetricType) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.type = type
    }
    
    public init(from widgetMetric: WidgetMetric) {
        self.id = widgetMetric.id
        self.name = widgetMetric.name
        self.iconName = widgetMetric.iconName
        self.colorHex = widgetMetric.colorHex
        self.type = widgetMetric.type
    }
}

// MARK: - Metric Entity Query

/// Query provider for metric entities
@available(iOS 16.0, *)
public struct MetricEntityQuery: EntityQuery {
    public init() {}
    
    public func entities(for identifiers: [String]) async throws -> [MetricEntity] {
        let dataManager = WidgetDataManager.shared
        let allMetrics = dataManager.getWidgetDataOrEmpty().metrics
        
        return identifiers.compactMap { id in
            guard let metric = allMetrics.first(where: { $0.id == id }) else { return nil }
            return MetricEntity(from: metric)
        }
    }
    
    public func suggestedEntities() async throws -> [MetricEntity] {
        let dataManager = WidgetDataManager.shared
        let favoriteMetrics = dataManager.getFavoriteMetrics(limit: 10)
        
        return favoriteMetrics.map { MetricEntity(from: $0) }
    }
    
    public func defaultResult() async -> MetricEntity? {
        let dataManager = WidgetDataManager.shared
        guard let defaultMetric = dataManager.getFavoriteMetrics(limit: 1).first else { return nil }
        return MetricEntity(from: defaultMetric)
    }
}

// MARK: - Quick Log Errors

public enum QuickLogError: LocalizedError {
    case metricNotFound
    case photoNotSupported
    case loggingFailed
    case invalidValue
    
    public var errorDescription: String? {
        switch self {
        case .metricNotFound:
            return "The selected metric could not be found"
        case .photoNotSupported:
            return "Photo metrics are not supported for quick logging"
        case .loggingFailed:
            return "Failed to log the entry"
        case .invalidValue:
            return "The provided value is invalid for this metric type"
        }
    }
}

// MARK: - URL Scheme Handler

/// Handler for processing widget deep links
public final class WidgetURLHandler {
    
    /// Shared instance
    public static let shared = WidgetURLHandler()
    
    private init() {}
    
    /// Handle incoming URL from widget
    public func handleURL(_ url: URL) -> Bool {
        guard url.scheme == "mlog" else { return false }
        
        switch url.host {
        case "quicklog":
            return handleQuickLog(url: url)
        case "increment":
            return handleIncrement(url: url)
        case "decrement":
            return handleDecrement(url: url)
        case "metric":
            return handleMetricView(url: url)
        case "open":
            return handleAppOpen(url: url)
        case "logging":
            return handleLoggingView(url: url)
        case "analytics":
            return handleAnalyticsView(url: url)
        default:
            return false
        }
    }
    
    // MARK: - URL Handlers
    
    private func handleQuickLog(url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let metricId = components.queryItems?.first(where: { $0.name == "metricId" })?.value else {
            return false
        }
        
        // Navigate to quick log for the specific metric
        NotificationCenter.default.post(
            name: .widgetQuickLog,
            object: nil,
            userInfo: ["metricId": metricId]
        )
        
        return true
    }
    
    private func handleIncrement(url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let metricId = components.queryItems?.first(where: { $0.name == "metricId" })?.value else {
            return false
        }
        
        let amount = components.queryItems?.first(where: { $0.name == "amount" })?.value.flatMap(Double.init) ?? 1.0
        
        // Handle increment action
        NotificationCenter.default.post(
            name: .widgetIncrement,
            object: nil,
            userInfo: ["metricId": metricId, "amount": amount]
        )
        
        return true
    }
    
    private func handleDecrement(url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let metricId = components.queryItems?.first(where: { $0.name == "metricId" })?.value else {
            return false
        }
        
        let amount = components.queryItems?.first(where: { $0.name == "amount" })?.value.flatMap(Double.init) ?? 1.0
        
        // Handle decrement action
        NotificationCenter.default.post(
            name: .widgetDecrement,
            object: nil,
            userInfo: ["metricId": metricId, "amount": amount]
        )
        
        return true
    }
    
    private func handleMetricView(url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let metricId = components.queryItems?.first(where: { $0.name == "id" })?.value else {
            return false
        }
        
        // Navigate to metric detail view
        NotificationCenter.default.post(
            name: .widgetOpenMetric,
            object: nil,
            userInfo: ["metricId": metricId]
        )
        
        return true
    }
    
    private func handleAppOpen(url: URL) -> Bool {
        // Simply opening the app - no additional action needed
        NotificationCenter.default.post(name: .widgetOpenApp, object: nil)
        return true
    }
    
    private func handleLoggingView(url: URL) -> Bool {
        // Navigate to logging view
        NotificationCenter.default.post(name: .widgetOpenLogging, object: nil)
        return true
    }
    
    private func handleAnalyticsView(url: URL) -> Bool {
        // Navigate to analytics view
        NotificationCenter.default.post(name: .widgetOpenAnalytics, object: nil)
        return true
    }
}

// MARK: - Notification Names

extension NSNotification.Name {
    public static let widgetQuickLog = NSNotification.Name("WidgetQuickLog")
    public static let widgetIncrement = NSNotification.Name("WidgetIncrement")
    public static let widgetDecrement = NSNotification.Name("WidgetDecrement")
    public static let widgetOpenMetric = NSNotification.Name("WidgetOpenMetric")
    public static let widgetOpenApp = NSNotification.Name("WidgetOpenApp")
    public static let widgetOpenLogging = NSNotification.Name("WidgetOpenLogging")
    public static let widgetOpenAnalytics = NSNotification.Name("WidgetOpenAnalytics")
}

// MARK: - Interactive Widget Actions (iOS 17+)

@available(iOS 17.0, *)
extension QuickLogAppIntent {
    
    /// Create intent for toggle action (boolean metrics)
    public static func toggleIntent(for metricId: String) -> QuickLogAppIntent {
        let dataManager = WidgetDataManager.shared
        guard let metric = dataManager.getMetric(by: metricId) else {
            return QuickLogAppIntent()
        }
        
        let entity = MetricEntity(from: metric)
        return QuickLogAppIntent(metric: entity, boolValue: nil) // Will auto-toggle
    }
    
    /// Create intent for increment action (numeric metrics)
    public static func incrementIntent(for metricId: String, by amount: Double = 1.0) -> QuickLogAppIntent {
        let dataManager = WidgetDataManager.shared
        guard let metric = dataManager.getMetric(by: metricId) else {
            return QuickLogAppIntent()
        }
        
        let entity = MetricEntity(from: metric)
        let currentValue = parseNumericValue(from: metric.lastValue) ?? 0.0
        return QuickLogAppIntent(metric: entity, value: currentValue + amount)
    }
    
    /// Create intent for scale rating action
    public static func rateIntent(for metricId: String, rating: Int) -> QuickLogAppIntent {
        let dataManager = WidgetDataManager.shared
        guard let metric = dataManager.getMetric(by: metricId) else {
            return QuickLogAppIntent()
        }
        
        let entity = MetricEntity(from: metric)
        return QuickLogAppIntent(metric: entity, value: Double(max(1, min(10, rating))))
    }
    
    private static func parseNumericValue(from lastValue: String?) -> Double? {
        guard let lastValue = lastValue,
              let value = Double(lastValue.components(separatedBy: " ").first ?? "") else {
            return nil
        }
        return value
    }
}

// MARK: - Button Configurations for Interactive Widgets

@available(iOS 17.0, *)
public struct WidgetButtonConfiguration {
    
    /// Create a toggle button for boolean metrics
    public static func toggleButton(for metric: WidgetMetric) -> some View {
        Button(intent: QuickLogAppIntent.toggleIntent(for: metric.id)) {
            HStack(spacing: 4) {
                Image(systemName: metric.loggedToday ? "checkmark.circle.fill" : "circle")
                    .font(.caption)
                
                Text(metric.name)
                    .font(.caption2)
            }
        }
        .buttonStyle(.plain)
        .foregroundColor(Color(hex: metric.colorHex))
    }
    
    /// Create increment/decrement buttons for numeric metrics
    public static func stepperButtons(for metric: WidgetMetric) -> some View {
        HStack(spacing: 8) {
            Button(intent: QuickLogAppIntent.incrementIntent(for: metric.id, by: -1)) {
                Image(systemName: "minus.circle")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
            
            Text(metric.displayText)
                .font(.caption2)
                .fontWeight(.medium)
                .lineLimit(1)
            
            Button(intent: QuickLogAppIntent.incrementIntent(for: metric.id, by: 1)) {
                Image(systemName: "plus.circle")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundColor(Color(hex: metric.colorHex))
        }
    }
    
    /// Create rating buttons for scale metrics
    public static func ratingButtons(for metric: WidgetMetric) -> some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { rating in
                Button(intent: QuickLogAppIntent.rateIntent(for: metric.id, rating: rating)) {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                }
                .buttonStyle(.plain)
                .foregroundColor(rating <= getCurrentRating(for: metric) ? Color(hex: metric.colorHex) : .secondary.opacity(0.3))
            }
        }
    }
    
    private static func getCurrentRating(for metric: WidgetMetric) -> Int {
        guard let lastValue = metric.lastValue,
              let rating = Int(lastValue.components(separatedBy: "/").first ?? "") else {
            return 0
        }
        return rating
    }
}

// MARK: - Widget Intent Shortcuts

/// Provides shortcuts for common widget actions
public final class WidgetIntentShortcuts {
    
    /// Get shortcuts for Siri
    @available(iOS 16.0, *)
    public static func getShortcuts() -> [QuickLogAppIntent] {
        let dataManager = WidgetDataManager.shared
        let favoriteMetrics = dataManager.getFavoriteMetrics(limit: 5)
        
        return favoriteMetrics.map { metric in
            let entity = MetricEntity(from: metric)
            return QuickLogAppIntent(metric: entity)
        }
    }
    
    /// Donate shortcuts to system
    @available(iOS 16.0, *)
    public static func donateShortcuts() {
        let shortcuts = getShortcuts()
        // In a real implementation, you would donate these to the system
        // using INVoiceShortcutCenter or AppShortcutsProvider
    }
}

// MARK: - Legacy Intent Support (iOS 14-15)

/*
/// Legacy intent for iOS 14-15 compatibility
public class LegacyQuickLogIntent: INIntent {
    
    @NSManaged public var metricId: String?
    @NSManaged public var value: NSNumber?
    @NSManaged public var boolValue: NSNumber?
    @NSManaged public var textValue: String?
    
    public override init() {
        super.init()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    /// Handle the intent
    public func handle(completion: @escaping (INIntentResponse) -> Void) {
        guard let metricId = metricId else {
            completion(INIntentResponse(code: .failure, userActivity: nil))
            return
        }
        
        let dataManager = WidgetDataManager.shared
        
        // Determine value to log
        let logValue: Any
        if let boolValue = boolValue {
            logValue = boolValue.boolValue
        } else if let value = value {
            logValue = value.doubleValue
        } else if let textValue = textValue {
            logValue = textValue
        } else {
            logValue = 1.0 // Default
        }
        
        // Log the value
        let success = dataManager.logQuickEntry(metricId: metricId, value: logValue)
        
        if success {
            dataManager.requestWidgetRefresh()
            completion(INIntentResponse(code: .success, userActivity: nil))
        } else {
            completion(INIntentResponse(code: .failure, userActivity: nil))
        }
    }
}
*/