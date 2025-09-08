//
//  SharedWidgetData.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

// MARK: - Lightweight Guest Models for Widget

/// Lightweight version of GuestMetric for widget use
public struct GuestMetric: Codable, Identifiable {
    public let id: String
    public let name: String
    public let type: String
    public let colorHex: String?
    public let iconName: String?
    
    public init(id: String, name: String, type: String, colorHex: String? = nil, iconName: String? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.colorHex = colorHex
        self.iconName = iconName
    }
}

/// Lightweight version of GuestEntry for widget use
public struct GuestEntry: Codable, Identifiable {
    public let id: String
    public let metricId: String
    public let value: Double
    public let recordedAt: Date
    
    public init(id: String, metricId: String, value: Double, recordedAt: Date) {
        self.id = id
        self.metricId = metricId
        self.value = value
        self.recordedAt = recordedAt
    }
}

// MARK: - Widget Metric Model

/// Simplified metric model optimized for widget display
public struct WidgetMetric: Codable, Identifiable, Equatable, Hashable {
    public let id: String
    public let name: String
    public let iconName: String
    public let colorHex: String
    public let type: WidgetMetricType
    public let unit: String
    public let isFavorite: Bool
    public let lastValue: String?
    public let lastLoggedAt: Date?
    
    public init(
        id: String,
        name: String,
        iconName: String,
        colorHex: String,
        type: WidgetMetricType,
        unit: String,
        isFavorite: Bool = false,
        lastValue: String? = nil,
        lastLoggedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.type = type
        self.unit = unit
        self.isFavorite = isFavorite
        self.lastValue = lastValue
        self.lastLoggedAt = lastLoggedAt
    }
    
    /// Display name with value if available
    public var displayText: String {
        if let lastValue = lastValue {
            return unit.isEmpty ? lastValue : "\(lastValue) \(unit)"
        }
        return name
    }
    
    /// Whether this metric was logged today
    public var loggedToday: Bool {
        guard let lastLoggedAt = lastLoggedAt else { return false }
        return Calendar.current.isDateInToday(lastLoggedAt)
    }
    
    /// Time since last log in a readable format
    public var timeSinceLastLog: String? {
        guard let lastLoggedAt = lastLoggedAt else { return nil }
        
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: lastLoggedAt, relativeTo: Date())
    }
}

// MARK: - Widget Metric Type

/// Simplified metric type for widgets
public enum WidgetMetricType: String, Codable, CaseIterable, Sendable {
    case numeric = "NUMERIC"
    case scale = "SCALE"
    case boolean = "BOOLEAN"
    case text = "TEXT"
    case duration = "DURATION"
    case photo = "PHOTO"
    
    /// Default input method for this type in widgets
    public var defaultInputMethod: WidgetInputMethod {
        switch self {
        case .boolean:
            return .toggle
        case .scale:
            return .picker
        case .numeric:
            return .stepper
        case .duration:
            return .stepper
        case .text:
            return .textField
        case .photo:
            return .camera
        }
    }
    
    /// Whether this type supports quick increment/decrement
    public var supportsQuickAdjust: Bool {
        switch self {
        case .numeric, .scale:
            return true
        case .boolean, .text, .duration, .photo:
            return false
        }
    }
}

// MARK: - Widget Entry Model

/// Represents a recent log entry for widget display
public struct WidgetEntry: Codable, Identifiable, Equatable, Hashable {
    public let id: String
    public let metricId: String
    public let metricName: String
    public let value: String
    public let timestamp: Date
    public let iconName: String
    public let colorHex: String
    
    public init(
        id: String,
        metricId: String,
        metricName: String,
        value: String,
        timestamp: Date,
        iconName: String,
        colorHex: String
    ) {
        self.id = id
        self.metricId = metricId
        self.metricName = metricName
        self.value = value
        self.timestamp = timestamp
        self.iconName = iconName
        self.colorHex = colorHex
    }
    
    /// Relative time description
    public var timeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
    
    /// Whether this entry was logged today
    public var isToday: Bool {
        Calendar.current.isDateInToday(timestamp)
    }
}

// MARK: - Widget Statistics

/// Basic statistics for widget display
public struct WidgetStatistics: Codable, Equatable {
    public let totalMetrics: Int
    public let totalEntries: Int
    public let todayEntries: Int
    public let currentStreak: Int
    public let longestStreak: Int
    
    public init(
        totalMetrics: Int,
        totalEntries: Int,
        todayEntries: Int,
        currentStreak: Int,
        longestStreak: Int
    ) {
        self.totalMetrics = totalMetrics
        self.totalEntries = totalEntries
        self.todayEntries = todayEntries
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
    }
    
    /// Get the most relevant statistic for display
    public var primaryStatistic: String {
        if todayEntries > 0 {
            return "\(todayEntries) logged today"
        } else if currentStreak > 0 {
            return "\(currentStreak) day streak"
        } else {
            return "\(totalEntries) total logs"
        }
    }
}

// MARK: - Shared Widget Data Container

/// Main container for all widget-related data
public struct SharedWidgetData: Codable, Equatable {
    public let metrics: [WidgetMetric]
    public let recentEntries: [WidgetEntry]
    public let favoriteMetrics: [WidgetMetric]
    public let statistics: WidgetStatistics
    public let lastUpdated: Date
    
    public init(
        metrics: [WidgetMetric],
        recentEntries: [WidgetEntry],
        favoriteMetrics: [WidgetMetric],
        statistics: WidgetStatistics,
        lastUpdated: Date = Date()
    ) {
        self.metrics = metrics
        self.recentEntries = recentEntries
        self.favoriteMetrics = favoriteMetrics
        self.statistics = statistics
        self.lastUpdated = lastUpdated
    }
    
    /// Get metrics sorted by last logged date (most recent first)
    public var metricsByRecentActivity: [WidgetMetric] {
        return metrics.sorted { metric1, metric2 in
            let date1 = metric1.lastLoggedAt ?? Date.distantPast
            let date2 = metric2.lastLoggedAt ?? Date.distantPast
            return date1 > date2
        }
    }
    
    /// Get today's entries
    public var todayEntries: [WidgetEntry] {
        return recentEntries.filter { $0.isToday }
    }
    
    /// Get the most active metric (by entry count)
    public var mostActiveMetric: WidgetMetric? {
        let metricEntryCounts = Dictionary(
            recentEntries.map { ($0.metricId, 1) },
            uniquingKeysWith: +
        )
        
        guard let mostActiveMetricId = metricEntryCounts.max(by: { $0.value < $1.value })?.key else {
            return nil
        }
        
        return metrics.first { $0.id == mostActiveMetricId }
    }
    
    /// Whether data is stale and needs refresh
    public var isStale: Bool {
        let staleInterval: TimeInterval = 15 * 60 // 15 minutes
        return Date().timeIntervalSince(lastUpdated) > staleInterval
    }
}

// MARK: - Widget Input Method

/// Enum representing different input methods for widgets
public enum WidgetInputMethod: String, Codable, CaseIterable {
    case toggle = "toggle"
    case stepper = "stepper"
    case picker = "picker"
    case textField = "textField"
    case camera = "camera"
    
    /// Display name for this input method
    public var displayName: String {
        switch self {
        case .toggle:
            return "Toggle"
        case .stepper:
            return "Stepper"
        case .picker:
            return "Picker"
        case .textField:
            return "Text Input"
        case .camera:
            return "Camera"
        }
    }
}

// MARK: - Widget Action

/// Represents an action that can be performed from a widget
public enum WidgetAction: Equatable, Hashable {
    case quickLog(metricId: String)
    case quickIncrement(metricId: String, amount: Double = 1.0)
    case quickDecrement(metricId: String, amount: Double = 1.0)
    case openMetric(metricId: String)
    case openApp
    case openLogging
    case openAnalytics
    
    /// URL scheme for deep linking
    public var urlScheme: String {
        let baseScheme = "mlog"
        
        switch self {
        case .quickLog(let metricId):
            return "\(baseScheme)://quicklog?metricId=\(metricId)"
        case .quickIncrement(let metricId, let amount):
            return "\(baseScheme)://increment?metricId=\(metricId)&amount=\(amount)"
        case .quickDecrement(let metricId, let amount):
            return "\(baseScheme)://decrement?metricId=\(metricId)&amount=\(amount)"
        case .openMetric(let metricId):
            return "\(baseScheme)://metric?id=\(metricId)"
        case .openApp:
            return "\(baseScheme)://open"
        case .openLogging:
            return "\(baseScheme)://logging"
        case .openAnalytics:
            return "\(baseScheme)://analytics"
        }
    }
    
    /// Create URL for this action
    public var url: URL? {
        return URL(string: urlScheme)
    }
}

// MARK: - Extension for Guest Models Integration

extension SharedWidgetData {
    /// Create from guest models
    public static func from(
        guestMetrics: [GuestMetric],
        guestEntries: [GuestEntry],
        favoriteMetricIds: Set<String> = []
    ) -> SharedWidgetData {
        
        // Convert guest metrics to widget metrics
        let widgetMetrics = guestMetrics.map { metric in
            let lastEntry = guestEntries
                .filter { $0.metricId == metric.id }
                .sorted { $0.recordedAt > $1.recordedAt }
                .first
            
            return WidgetMetric(
                id: metric.id,
                name: metric.name,
                iconName: metric.iconName ?? "chart.line.uptrend.xyaxis",
                colorHex: metric.colorHex ?? "#007AFF",
                type: WidgetMetricType(rawValue: metric.type) ?? .numeric,
                unit: extractUnit(from: metric),
                isFavorite: favoriteMetricIds.contains(metric.id),
                lastValue: lastEntry != nil ? String(lastEntry!.value) : nil,
                lastLoggedAt: lastEntry?.recordedAt
            )
        }
        
        // Convert recent entries
        let recentEntries = guestEntries
            .sorted { $0.recordedAt > $1.recordedAt }
            .prefix(10)
            .compactMap { entry -> WidgetEntry? in
                guard let metric = guestMetrics.first(where: { $0.id == entry.metricId }) else {
                    return nil
                }
                
                return WidgetEntry(
                    id: entry.id,
                    metricId: entry.metricId,
                    metricName: metric.name,
                    value: String(entry.value),
                    timestamp: entry.recordedAt,
                    iconName: metric.iconName ?? "chart.line.uptrend.xyaxis",
                    colorHex: metric.colorHex ?? "#007AFF"
                )
            }
        
        // Filter favorite metrics
        let favoriteMetrics = widgetMetrics.filter { $0.isFavorite }
        
        // Calculate statistics
        let todayEntries = guestEntries.filter { Calendar.current.isDateInToday($0.recordedAt) }
        let statistics = WidgetStatistics(
            totalMetrics: guestMetrics.count,
            totalEntries: guestEntries.count,
            todayEntries: todayEntries.count,
            currentStreak: calculateCurrentStreak(from: guestEntries),
            longestStreak: calculateLongestStreak(from: guestEntries)
        )
        
        return SharedWidgetData(
            metrics: widgetMetrics,
            recentEntries: Array(recentEntries),
            favoriteMetrics: favoriteMetrics,
            statistics: statistics
        )
    }
    
    private static func extractUnit(from metric: GuestMetric) -> String {
        // Simplified - no configuration in lightweight model
        return ""
    }
    
    private static func calculateCurrentStreak(from entries: [GuestEntry]) -> Int {
        guard !entries.isEmpty else { return 0 }
        
        let calendar = Calendar.current
        var currentDate = calendar.startOfDay(for: Date())
        var streak = 0
        
        // Group entries by date
        let entriesByDate = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        // Count consecutive days with entries
        while entriesByDate[currentDate] != nil {
            streak += 1
            currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate
        }
        
        return streak
    }
    
    private static func calculateLongestStreak(from entries: [GuestEntry]) -> Int {
        guard !entries.isEmpty else { return 0 }
        
        let calendar = Calendar.current
        let entriesByDate = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        let sortedDates = entriesByDate.keys.sorted()
        guard !sortedDates.isEmpty else { return 0 }
        
        var longestStreak = 1
        var currentStreak = 1
        
        for i in 1..<sortedDates.count {
            let previousDate = sortedDates[i - 1]
            let currentDate = sortedDates[i]
            
            if let nextDay = calendar.date(byAdding: .day, value: 1, to: previousDate),
               calendar.isDate(nextDay, inSameDayAs: currentDate) {
                currentStreak += 1
                longestStreak = max(longestStreak, currentStreak)
            } else {
                currentStreak = 1
            }
        }
        
        return longestStreak
    }
}

// MARK: - Default Data

extension SharedWidgetData {
    /// Empty data for when no data is available
    public static var empty: SharedWidgetData {
        return SharedWidgetData(
            metrics: [],
            recentEntries: [],
            favoriteMetrics: [],
            statistics: WidgetStatistics(
                totalMetrics: 0,
                totalEntries: 0,
                todayEntries: 0,
                currentStreak: 0,
                longestStreak: 0
            )
        )
    }
    
    /// Sample data for previews and testing
    public static var sample: SharedWidgetData {
        let sampleMetrics = [
            WidgetMetric(
                id: "water",
                name: "Water Intake",
                iconName: "drop.fill",
                colorHex: "#007AFF",
                type: .numeric,
                unit: "glasses",
                isFavorite: true,
                lastValue: "8",
                lastLoggedAt: Date().addingTimeInterval(-3600)
            ),
            WidgetMetric(
                id: "mood",
                name: "Mood",
                iconName: "face.smiling.fill",
                colorHex: "#34C759",
                type: .scale,
                unit: "",
                isFavorite: true,
                lastValue: "7",
                lastLoggedAt: Date().addingTimeInterval(-7200)
            ),
            WidgetMetric(
                id: "exercise",
                name: "Exercise",
                iconName: "figure.run",
                colorHex: "#FF9500",
                type: .boolean,
                unit: "",
                isFavorite: false,
                lastValue: "Yes",
                lastLoggedAt: Date().addingTimeInterval(-10800)
            ),
            WidgetMetric(
                id: "sleep",
                name: "Sleep",
                iconName: "moon.fill",
                colorHex: "#5856D6",
                type: .duration,
                unit: "hours",
                isFavorite: true,
                lastValue: "7.5",
                lastLoggedAt: Date().addingTimeInterval(-86400)
            )
        ]
        
        let sampleEntries = [
            WidgetEntry(
                id: "1",
                metricId: "water",
                metricName: "Water Intake",
                value: "8 glasses",
                timestamp: Date().addingTimeInterval(-3600),
                iconName: "drop.fill",
                colorHex: "#007AFF"
            ),
            WidgetEntry(
                id: "2",
                metricId: "mood",
                metricName: "Mood",
                value: "7/10",
                timestamp: Date().addingTimeInterval(-7200),
                iconName: "face.smiling.fill",
                colorHex: "#34C759"
            ),
            WidgetEntry(
                id: "3",
                metricId: "exercise",
                metricName: "Exercise",
                value: "Yes",
                timestamp: Date().addingTimeInterval(-10800),
                iconName: "figure.run",
                colorHex: "#FF9500"
            )
        ]
        
        return SharedWidgetData(
            metrics: sampleMetrics,
            recentEntries: sampleEntries,
            favoriteMetrics: sampleMetrics.filter { $0.isFavorite },
            statistics: WidgetStatistics(
                totalMetrics: 4,
                totalEntries: 15,
                todayEntries: 3,
                currentStreak: 5,
                longestStreak: 12
            )
        )
    }
}