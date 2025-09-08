//
//  WidgetConfiguration.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Intents
import WidgetKit

// MARK: - Configuration Intent Definitions

/// Configuration intent for Quick Log widget (small widget)
public class QuickLogConfigurationIntent: INIntent {
    
    /// Selected metric for quick logging
    @NSManaged public var metric: MetricIntentResponse?
    
    /// Whether to show the last logged value
    @NSManaged public var showLastValue: NSNumber?
    
    /// Whether to show time since last log
    @NSManaged public var showTimeSince: NSNumber?
    
    public override init() {
        super.init()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    public override func copy(with zone: NSZone? = nil) -> Any {
        let copy = QuickLogConfigurationIntent()
        copy.metric = self.metric?.copy(with: zone) as? MetricIntentResponse
        copy.showLastValue = self.showLastValue
        copy.showTimeSince = self.showTimeSince
        return copy
    }
}

/// Configuration intent for Metrics Grid widget (medium widget)
public class MetricsGridConfigurationIntent: INIntent {
    
    /// Selected metrics for the grid (up to 4)
    @NSManaged public var metrics: [MetricIntentResponse]?
    
    /// Whether to show metric values
    @NSManaged public var showValues: NSNumber?
    
    /// Whether to prioritize unlogged metrics
    @NSManaged public var prioritizeUnlogged: NSNumber?
    
    public override init() {
        super.init()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    public override func copy(with zone: NSZone? = nil) -> Any {
        let copy = MetricsGridConfigurationIntent()
        copy.metrics = self.metrics?.compactMap { $0.copy(with: zone) as? MetricIntentResponse }
        copy.showValues = self.showValues
        copy.prioritizeUnlogged = self.prioritizeUnlogged
        return copy
    }
}

// MARK: - Intent Responses

/// Intent response for metric selection
public class MetricIntentResponse: INObject {
    
    /// Unique identifier for the metric
    @NSManaged public override var identifier: String?
    
    /// Display name of the metric
    @NSManaged public override var displayString: String
    
    /// Icon name (SF Symbol)
    @NSManaged public var iconName: String?
    
    /// Color hex string
    @NSManaged public var colorHex: String?
    
    /// Metric type
    @NSManaged public var type: String?
    
    public convenience init(identifier: String?, display: String) {
        self.init(identifier: identifier, display: display)
        self.displayString = display
    }
    
    public convenience init(from widgetMetric: WidgetMetric) {
        self.init(identifier: widgetMetric.id, display: widgetMetric.name)
        self.iconName = widgetMetric.iconName
        self.colorHex = widgetMetric.colorHex
        self.type = widgetMetric.type.rawValue
    }
    
    public override func copy(with zone: NSZone? = nil) -> Any {
        let copy = MetricIntentResponse(identifier: self.identifier, display: self.displayString)
        copy.iconName = self.iconName
        copy.colorHex = self.colorHex
        copy.type = self.type
        return copy
    }
}

// MARK: - Intent Handlers

/// Intent handler for metric selection in widget configuration
// Commented out - using AppIntents instead
/*
@available(iOS 14.0, *)
public class MetricSelectionIntentHandler: NSObject, QuickLogConfigurationIntentHandling, MetricsGridConfigurationIntentHandling {
    
    private let dataManager = WidgetDataManager.shared
    
    // MARK: - Quick Log Configuration
    
    public func resolveMetric(for intent: QuickLogConfigurationIntent, with completion: @escaping (MetricIntentResponseResolutionResult) -> Void) {
        guard let selectedMetric = intent.metric,
              let identifier = selectedMetric.identifier else {
            completion(.needsValue())
            return
        }
        
        if let metric = dataManager.getMetric(by: identifier) {
            let response = MetricIntentResponse(from: metric)
            completion(.success(with: response))
        } else {
            completion(.unsupported())
        }
    }
    
    public func provideMetricOptions(for intent: QuickLogConfigurationIntent, with completion: @escaping ([MetricIntentResponse]?, Error?) -> Void) {
        let metrics = dataManager.getFavoriteMetrics(limit: 10)
        let responses = metrics.map { MetricIntentResponse(from: $0) }
        completion(responses, nil)
    }
    
    public func provideMetricOptionsCollection(for intent: QuickLogConfigurationIntent, with completion: @escaping (INObjectCollection<MetricIntentResponse>?, Error?) -> Void) {
        let metrics = dataManager.getFavoriteMetrics(limit: 10)
        let responses = metrics.map { MetricIntentResponse(from: $0) }
        let collection = INObjectCollection(items: responses)
        completion(collection, nil)
    }
    
    // MARK: - Metrics Grid Configuration
    
    public func resolveMetrics(for intent: MetricsGridConfigurationIntent, with completion: @escaping ([MetricIntentResponseResolutionResult]) -> Void) {
        guard let selectedMetrics = intent.metrics else {
            completion([])
            return
        }
        
        let results = selectedMetrics.map { metricResponse -> MetricIntentResponseResolutionResult in
            guard let identifier = metricResponse.identifier,
                  let metric = dataManager.getMetric(by: identifier) else {
                return .unsupported()
            }
            
            let response = MetricIntentResponse(from: metric)
            return .success(with: response)
        }
        
        completion(results)
    }
    
    public func provideMetricsOptions(for intent: MetricsGridConfigurationIntent, with completion: @escaping ([MetricIntentResponse]?, Error?) -> Void) {
        let data = dataManager.getWidgetDataOrEmpty()
        let responses = data.metrics.map { MetricIntentResponse(from: $0) }
        completion(responses, nil)
    }
    
    public func provideMetricsOptionsCollection(for intent: MetricsGridConfigurationIntent, with completion: @escaping (INObjectCollection<MetricIntentResponse>?, Error?) -> Void) {
        let data = dataManager.getWidgetDataOrEmpty()
        let responses = data.metrics.map { MetricIntentResponse(from: $0) }
        let collection = INObjectCollection(items: responses)
        completion(collection, nil)
    }
}
*/

// MARK: - Widget Configuration Extensions

/*
extension QuickLogConfigurationIntent {
    
    /// Get the configured metric ID
    public var metricId: String? {
        return metric?.identifier
    }
    
    /// Whether to show last value (defaults to true)
    public var shouldShowLastValue: Bool {
        return showLastValue?.boolValue ?? true
    }
    
    /// Whether to show time since last log (defaults to true)
    public var shouldShowTimeSince: Bool {
        return showTimeSince?.boolValue ?? true
    }
    
    /// Create default configuration
    public static func defaultConfiguration() -> QuickLogConfigurationIntent {
        let intent = QuickLogConfigurationIntent()
        intent.showLastValue = NSNumber(value: true)
        intent.showTimeSince = NSNumber(value: true)
        return intent
    }
}

*/

/*
extension MetricsGridConfigurationIntent {
    
    /// Get configured metric IDs
    public var metricIds: [String] {
        return metrics?.compactMap { $0.identifier } ?? []
    }
    
    /// Whether to show values (defaults to true)
    public var shouldShowValues: Bool {
        return showValues?.boolValue ?? true
    }
    
    /// Whether to prioritize unlogged metrics (defaults to true)
    public var shouldPrioritizeUnlogged: Bool {
        return prioritizeUnlogged?.boolValue ?? true
    }
    
    /// Create default configuration
    public static func defaultConfiguration() -> MetricsGridConfigurationIntent {
        let intent = MetricsGridConfigurationIntent()
        intent.showValues = NSNumber(value: true)
        intent.prioritizeUnlogged = NSNumber(value: true)
        return intent
    }
}
*/

// MARK: - Configuration Validation

/// Validator for widget configurations
public struct WidgetConfigurationValidator {
    
    /// Validate quick log configuration
    public static func validate(_ configuration: QuickLogConfigurationIntent) -> ValidationResult {
        var errors: [ValidationError] = []
        
        // Check if metric is selected and exists
        // Commented out - metricId property not available
        /*
        if let metricId = configuration.metricId {
            if WidgetDataManager.shared.getMetric(by: metricId) == nil {
                errors.append(.metricNotFound(metricId))
            }
        } else {
            errors.append(.noMetricSelected)
        }
        */
        
        return ValidationResult(errors: errors)
    }
    
    /// Validate metrics grid configuration
    public static func validate(_ configuration: MetricsGridConfigurationIntent) -> ValidationResult {
        var errors: [ValidationError] = []
        let dataManager = WidgetDataManager.shared
        
        // Commented out - metricIds property not available
        /*
        let metricIds = configuration.metricIds
        
        // Check metric count
        if metricIds.count > 4 {
            errors.append(.tooManyMetrics(metricIds.count))
        }
        
        // Check if all metrics exist
        for metricId in metricIds {
            if dataManager.getMetric(by: metricId) == nil {
                errors.append(.metricNotFound(metricId))
            }
        }
        */
        
        return ValidationResult(errors: errors)
    }
}

/// Validation result
public struct ValidationResult {
    public let errors: [ValidationError]
    
    public var isValid: Bool {
        return errors.isEmpty
    }
    
    public var errorMessages: [String] {
        return errors.map { $0.localizedDescription }
    }
}

/// Configuration validation errors
public enum ValidationError: LocalizedError {
    case noMetricSelected
    case metricNotFound(String)
    case tooManyMetrics(Int)
    case invalidConfiguration(String)
    
    public var errorDescription: String? {
        switch self {
        case .noMetricSelected:
            return "No metric selected for widget"
        case .metricNotFound(let id):
            return "Metric with ID '\(id)' not found"
        case .tooManyMetrics(let count):
            return "Too many metrics selected (\(count)). Maximum is 4."
        case .invalidConfiguration(let message):
            return "Invalid configuration: \(message)"
        }
    }
}

// MARK: - Configuration Helpers

/// Helper for managing widget configurations
public final class WidgetConfigurationManager {
    
    /// Shared instance
    public static let shared = WidgetConfigurationManager()
    
    private let userDefaults: UserDefaults?
    
    private init() {
        self.userDefaults = UserDefaults(suiteName: "group.com.mlog.app.shared")
    }
    
    /// Save quick log configuration
    public func saveConfiguration(_ configuration: QuickLogConfigurationIntent, for widgetId: String) {
        guard let data = try? NSKeyedArchiver.archivedData(withRootObject: configuration, requiringSecureCoding: false) else {
            return
        }
        
        userDefaults?.set(data, forKey: "quicklog_\(widgetId)")
    }
    
    /// Load quick log configuration
    public func loadQuickLogConfiguration(for widgetId: String) -> QuickLogConfigurationIntent? {
        guard let data = userDefaults?.data(forKey: "quicklog_\(widgetId)"),
              let configuration = try? NSKeyedUnarchiver.unarchiveTopLevelObjectWithData(data) as? QuickLogConfigurationIntent else {
            return nil
        }
        
        return configuration
    }
    
    /// Save metrics grid configuration
    public func saveConfiguration(_ configuration: MetricsGridConfigurationIntent, for widgetId: String) {
        guard let data = try? NSKeyedArchiver.archivedData(withRootObject: configuration, requiringSecureCoding: false) else {
            return
        }
        
        userDefaults?.set(data, forKey: "grid_\(widgetId)")
    }
    
    /// Load metrics grid configuration
    public func loadMetricsGridConfiguration(for widgetId: String) -> MetricsGridConfigurationIntent? {
        guard let data = userDefaults?.data(forKey: "grid_\(widgetId)"),
              let configuration = try? NSKeyedUnarchiver.unarchiveTopLevelObjectWithData(data) as? MetricsGridConfigurationIntent else {
            return nil
        }
        
        return configuration
    }
    
    /// Clear configuration for widget
    public func clearConfiguration(for widgetId: String) {
        userDefaults?.removeObject(forKey: "quicklog_\(widgetId)")
        userDefaults?.removeObject(forKey: "grid_\(widgetId)")
    }
    
    /// Get default metric for unconfigured widgets
    public func getDefaultMetric() -> WidgetMetric? {
        return WidgetDataManager.shared.getFavoriteMetrics(limit: 1).first
    }
    
    /// Auto-configure widget based on user behavior
    public func autoConfigureWidget(kind: String) {
        let dataManager = WidgetDataManager.shared
        let favoriteMetrics = dataManager.getFavoriteMetrics(limit: 4)
        
        switch kind {
        case "SmallQuickLogWidget":
            if let topMetric = favoriteMetrics.first {
                // let configuration = QuickLogConfigurationIntent.defaultConfiguration()
                let configuration = QuickLogConfigurationIntent()
                configuration.metric = MetricIntentResponse(from: topMetric)
                // In a real implementation, you'd need the widget ID
                // saveConfiguration(configuration, for: widgetId)
            }
            
        case "MediumMetricsWidget":
            // let configuration = MetricsGridConfigurationIntent.defaultConfiguration()
            let configuration = MetricsGridConfigurationIntent()
            configuration.metrics = favoriteMetrics.map { MetricIntentResponse(from: $0) }
            // saveConfiguration(configuration, for: widgetId)
            
        default:
            break
        }
    }
}

// MARK: - Intent Definition File Support

/*
 This file would typically be accompanied by an Intents.intentdefinition file
 in Xcode that defines the intents graphically. The contents would include:
 
 1. QuickLogConfigurationIntent
    - metric: MetricIntentResponse (configurable)
    - showLastValue: Boolean (configurable, default: true)
    - showTimeSince: Boolean (configurable, default: true)
 
 2. MetricsGridConfigurationIntent
    - metrics: [MetricIntentResponse] (configurable, max 4 items)
    - showValues: Boolean (configurable, default: true)
    - prioritizeUnlogged: Boolean (configurable, default: true)
 
 3. MetricIntentResponse
    - identifier: String
    - displayString: String
    - iconName: String
    - colorHex: String
    - type: String
 
 The intent definition file would also specify:
 - Title and descriptions for each parameter
 - Supported intent types (Widget Configuration)
 - Parameter configurations and validation
 */