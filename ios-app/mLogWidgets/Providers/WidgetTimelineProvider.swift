//
//  WidgetTimelineProvider.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import WidgetKit
import SwiftUI
import Intents

// MARK: - Timeline Entry Types

/// Base timeline entry for quick log widgets
public struct QuickLogEntry: TimelineEntry {
    public let date: Date
    public let metric: WidgetMetric?
    public let configuration: QuickLogConfigurationIntent
    public let isPlaceholder: Bool
    
    public init(
        date: Date,
        metric: WidgetMetric? = nil,
        configuration: QuickLogConfigurationIntent,
        isPlaceholder: Bool = false
    ) {
        self.date = date
        self.metric = metric
        self.configuration = configuration
        self.isPlaceholder = isPlaceholder
    }
}

/// Timeline entry for metrics grid widget
public struct MetricsGridEntry: TimelineEntry {
    public let date: Date
    public let metrics: [WidgetMetric]
    public let configuration: MetricsGridConfigurationIntent
    public let isPlaceholder: Bool
    
    public init(
        date: Date,
        metrics: [WidgetMetric] = [],
        configuration: MetricsGridConfigurationIntent,
        isPlaceholder: Bool = false
    ) {
        self.date = date
        self.metrics = metrics
        self.configuration = configuration
        self.isPlaceholder = isPlaceholder
    }
}

/// Timeline entry for activity widget
public struct ActivityEntry: TimelineEntry {
    public let date: Date
    public let recentEntries: [WidgetEntry]
    public let favoriteMetrics: [WidgetMetric]
    public let statistics: WidgetStatistics?
    public let isPlaceholder: Bool
    
    public init(
        date: Date,
        recentEntries: [WidgetEntry] = [],
        favoriteMetrics: [WidgetMetric] = [],
        statistics: WidgetStatistics? = nil,
        isPlaceholder: Bool = false
    ) {
        self.date = date
        self.recentEntries = recentEntries
        self.favoriteMetrics = favoriteMetrics
        self.statistics = statistics
        self.isPlaceholder = isPlaceholder
    }
}

// MARK: - Quick Log Timeline Provider

/// Timeline provider for small quick log widget
public struct QuickLogTimelineProvider: IntentTimelineProvider {
    public typealias Entry = QuickLogEntry
    public typealias Intent = QuickLogConfigurationIntent
    
    private let dataManager = WidgetDataManager.shared
    
    public func placeholder(in context: Context) -> QuickLogEntry {
        return QuickLogEntry(
            date: Date(),
            metric: SharedWidgetData.sample.favoriteMetrics.first,
            configuration: QuickLogConfigurationIntent(),
            isPlaceholder: true
        )
    }
    
    public func getSnapshot(
        for configuration: QuickLogConfigurationIntent,
        in context: Context,
        completion: @escaping (QuickLogEntry) -> Void
    ) {
        let entry: QuickLogEntry
        
        if context.isPreview {
            entry = QuickLogEntry(
                date: Date(),
                metric: SharedWidgetData.sample.favoriteMetrics.first,
                configuration: configuration,
                isPlaceholder: true
            )
        } else {
            let metric = getConfiguredMetric(from: configuration)
            entry = QuickLogEntry(
                date: Date(),
                metric: metric,
                configuration: configuration
            )
        }
        
        completion(entry)
    }
    
    public func getTimeline(
        for configuration: QuickLogConfigurationIntent,
        in context: Context,
        completion: @escaping (Timeline<QuickLogEntry>) -> Void
    ) {
        let metric = getConfiguredMetric(from: configuration)
        let currentDate = Date()
        
        // Create timeline entries
        var entries: [QuickLogEntry] = []
        
        // Current entry
        entries.append(QuickLogEntry(
            date: currentDate,
            metric: metric,
            configuration: configuration
        ))
        
        // Future entries with updated data (every 15 minutes)
        for minuteOffset in stride(from: 15, to: 60, by: 15) {
            if let futureDate = Calendar.current.date(byAdding: .minute, value: minuteOffset, to: currentDate) {
                entries.append(QuickLogEntry(
                    date: futureDate,
                    metric: getConfiguredMetric(from: configuration), // Refresh data
                    configuration: configuration
                ))
            }
        }
        
        // Create timeline with refresh policy
        let refreshDate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate) ?? currentDate
        let timeline = Timeline(entries: entries, policy: .after(refreshDate))
        
        completion(timeline)
    }
    
    private func getConfiguredMetric(from configuration: QuickLogConfigurationIntent) -> WidgetMetric? {
        // Get metric from configuration intent
        if let metricIdentifier = configuration.metric?.identifier {
            return dataManager.getMetric(by: metricIdentifier)
        }
        
        // Fall back to default or first favorite
        if let defaultMetricId = dataManager.loadWidgetPreferences()?.defaultSmallWidgetMetric {
            return dataManager.getMetric(by: defaultMetricId)
        }
        
        return dataManager.getFavoriteMetrics(limit: 1).first
    }
}

// MARK: - Metrics Grid Timeline Provider

/// Timeline provider for medium metrics grid widget
public struct MetricsGridTimelineProvider: IntentTimelineProvider {
    public typealias Entry = MetricsGridEntry
    public typealias Intent = MetricsGridConfigurationIntent
    
    private let dataManager = WidgetDataManager.shared
    
    public func placeholder(in context: Context) -> MetricsGridEntry {
        return MetricsGridEntry(
            date: Date(),
            metrics: Array(SharedWidgetData.sample.favoriteMetrics.prefix(4)),
            configuration: MetricsGridConfigurationIntent(),
            isPlaceholder: true
        )
    }
    
    public func getSnapshot(
        for configuration: MetricsGridConfigurationIntent,
        in context: Context,
        completion: @escaping (MetricsGridEntry) -> Void
    ) {
        let entry: MetricsGridEntry
        
        if context.isPreview {
            entry = MetricsGridEntry(
                date: Date(),
                metrics: Array(SharedWidgetData.sample.favoriteMetrics.prefix(4)),
                configuration: configuration,
                isPlaceholder: true
            )
        } else {
            let metrics = getConfiguredMetrics(from: configuration)
            entry = MetricsGridEntry(
                date: Date(),
                metrics: metrics,
                configuration: configuration
            )
        }
        
        completion(entry)
    }
    
    public func getTimeline(
        for configuration: MetricsGridConfigurationIntent,
        in context: Context,
        completion: @escaping (Timeline<MetricsGridEntry>) -> Void
    ) {
        let currentDate = Date()
        var entries: [MetricsGridEntry] = []
        
        // Current entry
        entries.append(MetricsGridEntry(
            date: currentDate,
            metrics: getConfiguredMetrics(from: configuration),
            configuration: configuration
        ))
        
        // Future entries
        for minuteOffset in stride(from: 15, to: 120, by: 15) {
            if let futureDate = Calendar.current.date(byAdding: .minute, value: minuteOffset, to: currentDate) {
                entries.append(MetricsGridEntry(
                    date: futureDate,
                    metrics: getConfiguredMetrics(from: configuration),
                    configuration: configuration
                ))
            }
        }
        
        let refreshDate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate) ?? currentDate
        let timeline = Timeline(entries: entries, policy: .after(refreshDate))
        
        completion(timeline)
    }
    
    private func getConfiguredMetrics(from configuration: MetricsGridConfigurationIntent) -> [WidgetMetric] {
        // Get metrics from configuration intent
        if let configuredMetrics = configuration.metrics?.compactMap({ metricIntent in
            return dataManager.getMetric(by: metricIntent.identifier ?? "")
        }), !configuredMetrics.isEmpty {
            return Array(configuredMetrics.prefix(4))
        }
        
        // Fall back to favorites
        return dataManager.getFavoriteMetrics(limit: 4)
    }
}

// MARK: - Activity Timeline Provider

/// Timeline provider for large activity widget
public struct ActivityTimelineProvider: TimelineProvider {
    public typealias Entry = ActivityEntry
    
    private let dataManager = WidgetDataManager.shared
    
    public func placeholder(in context: Context) -> ActivityEntry {
        let sample = SharedWidgetData.sample
        return ActivityEntry(
            date: Date(),
            recentEntries: Array(sample.recentEntries.prefix(3)),
            favoriteMetrics: Array(sample.favoriteMetrics.prefix(2)),
            statistics: sample.statistics,
            isPlaceholder: true
        )
    }
    
    public func getSnapshot(in context: Context, completion: @escaping (ActivityEntry) -> Void) {
        let entry: ActivityEntry
        
        if context.isPreview {
            let sample = SharedWidgetData.sample
            entry = ActivityEntry(
                date: Date(),
                recentEntries: Array(sample.recentEntries.prefix(3)),
                favoriteMetrics: Array(sample.favoriteMetrics.prefix(2)),
                statistics: sample.statistics,
                isPlaceholder: true
            )
        } else {
            let data = dataManager.getWidgetDataOrEmpty()
            entry = ActivityEntry(
                date: Date(),
                recentEntries: Array(data.recentEntries.prefix(3)),
                favoriteMetrics: Array(data.favoriteMetrics.prefix(2)),
                statistics: data.statistics
            )
        }
        
        completion(entry)
    }
    
    public func getTimeline(in context: Context, completion: @escaping (Timeline<ActivityEntry>) -> Void) {
        let currentDate = Date()
        var entries: [ActivityEntry] = []
        
        let data = dataManager.getWidgetDataOrEmpty()
        
        // Current entry
        entries.append(ActivityEntry(
            date: currentDate,
            recentEntries: Array(data.recentEntries.prefix(3)),
            favoriteMetrics: Array(data.favoriteMetrics.prefix(2)),
            statistics: data.statistics
        ))
        
        // Future entries
        for minuteOffset in stride(from: 15, to: 180, by: 15) {
            if let futureDate = Calendar.current.date(byAdding: .minute, value: minuteOffset, to: currentDate) {
                let refreshedData = dataManager.getWidgetDataOrEmpty()
                entries.append(ActivityEntry(
                    date: futureDate,
                    recentEntries: Array(refreshedData.recentEntries.prefix(3)),
                    favoriteMetrics: Array(refreshedData.favoriteMetrics.prefix(2)),
                    statistics: refreshedData.statistics
                ))
            }
        }
        
        let refreshDate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate) ?? currentDate
        let timeline = Timeline(entries: entries, policy: .after(refreshDate))
        
        completion(timeline)
    }
}

// MARK: - Timeline Refresh Manager

/// Helper class for managing widget timeline refreshes
public final class WidgetTimelineManager {
    
    /// Shared instance
    public static let shared = WidgetTimelineManager()
    
    private init() {}
    
    /// Refresh all widget timelines
    public func refreshAllTimelines() {
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    /// Refresh specific widget timeline
    public func refreshTimeline(for kind: String) {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
    
    /// Get current widget relevances for smart stacking
    public func getCurrentRelevances() -> [String: TimelineEntryRelevance] {
        let now = Date()
        var relevances: [String: TimelineEntryRelevance] = [:]
        
        // Higher relevance during typical logging times
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        
        let score: Float
        switch hour {
        case 7...9, 12...13, 18...20: // Typical meal/activity times
            score = 10.0
        case 6, 10...11, 14...17, 21...22: // Secondary active times
            score = 7.0
        default: // Night/early morning
            score = 3.0
        }
        
        relevances["SmallQuickLogWidget"] = TimelineEntryRelevance(score: score)
        relevances["MediumMetricsWidget"] = TimelineEntryRelevance(score: score)
        relevances["LargeActivityWidget"] = TimelineEntryRelevance(score: score * 0.8) // Slightly lower for large widget
        
        return relevances
    }
    
    /// Schedule intelligent refresh based on user patterns
    public func scheduleIntelligentRefresh() {
        let calendar = Calendar.current
        let now = Date()
        
        // Schedule refresh for next typical logging time
        var nextRefreshComponents = DateComponents()
        let currentHour = calendar.component(.hour, from: now)
        
        switch currentHour {
        case 0...6:
            nextRefreshComponents.hour = 7 // Morning
        case 7...11:
            nextRefreshComponents.hour = 12 // Lunch
        case 12...17:
            nextRefreshComponents.hour = 18 // Evening
        default:
            nextRefreshComponents.hour = 7 // Next morning
            nextRefreshComponents.day = calendar.component(.day, from: now) + 1
        }
        
        if let nextRefresh = calendar.date(from: nextRefreshComponents) {
            // In a full implementation, you would schedule this refresh
            // For now, we'll just log the intended schedule
            print("Next intelligent refresh scheduled for: \(nextRefresh)")
        }
    }
    
    /// Update widget data and refresh based on app activity
    public func updateFromAppActivity(
        metrics: [GuestMetric],
        entries: [GuestEntry],
        favoriteMetricIds: Set<String>
    ) {
        // Update shared data
        WidgetDataManager.shared.updateFromGuestData(
            metrics: metrics,
            entries: entries,
            favoriteMetricIds: favoriteMetricIds
        )
        
        // Immediate refresh for recent activity
        refreshAllTimelines()
        
        // Schedule intelligent future refresh
        scheduleIntelligentRefresh()
    }
}