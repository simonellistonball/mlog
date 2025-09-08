//
//  AnalyticsStatistics.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

// MARK: - Date Range Filter

/// Filter options for analytics data
public enum DateRangeFilter: String, CaseIterable, Codable {
    case today = "today"
    case week = "week"
    case month = "month"
    case threeMonths = "three_months"
    case all = "all"
    
    public var displayName: String {
        switch self {
        case .today:
            return "Today"
        case .week:
            return "This Week"
        case .month:
            return "This Month"
        case .threeMonths:
            return "3 Months"
        case .all:
            return "All Time"
        }
    }
    
    /// Get the date range for this filter
    public func dateRange() -> (start: Date, end: Date) {
        let calendar = Calendar.current
        let now = Date()
        let endDate = calendar.endOfDay(for: now) ?? now
        
        let startDate: Date
        switch self {
        case .today:
            startDate = calendar.startOfDay(for: now)
        case .week:
            startDate = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .month:
            startDate = calendar.dateInterval(of: .month, for: now)?.start ?? now
        case .threeMonths:
            startDate = calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .all:
            // Return a very old date to include everything
            startDate = calendar.date(byAdding: .year, value: -10, to: now) ?? now
        }
        
        return (start: startDate, end: endDate)
    }
}

// MARK: - Trend Direction

/// Direction of a trend over time
public enum TrendDirection: Codable {
    case increasing
    case decreasing
    case stable
    case insufficient_data
    
    public var displayName: String {
        switch self {
        case .increasing:
            return "Increasing"
        case .decreasing:
            return "Decreasing"
        case .stable:
            return "Stable"
        case .insufficient_data:
            return "No Trend"
        }
    }
    
    public var iconName: String {
        switch self {
        case .increasing:
            return "arrow.up.right"
        case .decreasing:
            return "arrow.down.right"
        case .stable:
            return "arrow.right"
        case .insufficient_data:
            return "questionmark"
        }
    }
    
    public var color: String {
        switch self {
        case .increasing:
            return "#34C759" // Green
        case .decreasing:
            return "#FF3B30" // Red
        case .stable:
            return "#007AFF" // Blue
        case .insufficient_data:
            return "#8E8E93" // Gray
        }
    }
}

// MARK: - Streak Information

/// Information about a streak (consecutive days of activity)
public struct StreakInfo: Codable, Equatable {
    /// Current active streak count (in days)
    public let currentStreak: Int
    
    /// Longest streak ever recorded (in days)
    public let longestStreak: Int
    
    /// Start date of current streak
    public let currentStreakStart: Date?
    
    /// Date range of longest streak
    public let longestStreakRange: DateInterval?
    
    /// Whether the streak is still active (entry logged today)
    public let isActive: Bool
    
    public init(
        currentStreak: Int = 0,
        longestStreak: Int = 0,
        currentStreakStart: Date? = nil,
        longestStreakRange: DateInterval? = nil,
        isActive: Bool = false
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.currentStreakStart = currentStreakStart
        self.longestStreakRange = longestStreakRange
        self.isActive = isActive
    }
    
    /// Display string for current streak
    public var currentStreakDisplay: String {
        if currentStreak == 0 {
            return "No streak"
        } else if currentStreak == 1 {
            return "1 day"
        } else {
            return "\(currentStreak) days"
        }
    }
    
    /// Display string for longest streak
    public var longestStreakDisplay: String {
        if longestStreak == 0 {
            return "No streak"
        } else if longestStreak == 1 {
            return "1 day"
        } else {
            return "\(longestStreak) days"
        }
    }
}

// MARK: - Metric Statistics

/// Statistical data for a specific metric
public struct MetricStatistics: Codable, Identifiable, Equatable {
    /// Metric identifier
    public let id: String
    
    /// Metric name for display
    public let metricName: String
    
    /// Metric type
    public let metricType: MetricType
    
    /// Date range this statistic covers
    public let dateRange: DateInterval
    
    /// Total number of entries
    public let totalEntries: Int
    
    /// Average value (for numeric metrics)
    public let averageValue: Double?
    
    /// Minimum value (for numeric metrics)
    public let minimumValue: Double?
    
    /// Maximum value (for numeric metrics)
    public let maximumValue: Double?
    
    /// Sum of all values (for numeric metrics)
    public let totalValue: Double?
    
    /// Most recent entry value
    public let latestValue: MetricValue?
    
    /// Most recent entry date
    public let latestEntryDate: Date?
    
    /// Streak information
    public let streakInfo: StreakInfo
    
    /// Trend analysis
    public let trendDirection: TrendDirection
    
    /// Percentage change from previous period
    public let percentageChange: Double?
    
    /// Entries per day average
    public let entriesPerDay: Double
    
    /// Most common value (for discrete metrics)
    public let mostCommonValue: MetricValue?
    
    /// Frequency of most common value
    public let mostCommonValueCount: Int
    
    public init(
        id: String,
        metricName: String,
        metricType: MetricType,
        dateRange: DateInterval,
        totalEntries: Int = 0,
        averageValue: Double? = nil,
        minimumValue: Double? = nil,
        maximumValue: Double? = nil,
        totalValue: Double? = nil,
        latestValue: Any? = nil,
        latestEntryDate: Date? = nil,
        streakInfo: StreakInfo = StreakInfo(),
        trendDirection: TrendDirection = .insufficient_data,
        percentageChange: Double? = nil,
        entriesPerDay: Double = 0.0,
        mostCommonValue: Any? = nil,
        mostCommonValueCount: Int = 0
    ) {
        self.id = id
        self.metricName = metricName
        self.metricType = metricType
        self.dateRange = dateRange
        self.totalEntries = totalEntries
        self.averageValue = averageValue
        self.minimumValue = minimumValue
        self.maximumValue = maximumValue
        self.totalValue = totalValue
        self.latestValue = latestValue.map { MetricValue(from: $0) }
        self.latestEntryDate = latestEntryDate
        self.streakInfo = streakInfo
        self.trendDirection = trendDirection
        self.percentageChange = percentageChange
        self.entriesPerDay = entriesPerDay
        self.mostCommonValue = mostCommonValue.map { MetricValue(from: $0) }
        self.mostCommonValueCount = mostCommonValueCount
    }
    
    /// Whether this metric has any data
    public var hasData: Bool {
        return totalEntries > 0
    }
    
    /// Whether this metric supports numeric analysis
    public var supportsNumericAnalysis: Bool {
        return metricType.supportsNumericAnalysis
    }
    
    /// Display string for average value
    public var averageValueDisplay: String {
        guard let average = averageValue else { return "N/A" }
        
        switch metricType {
        case .numeric:
            return String(format: "%.1f", average)
        case .scale:
            return String(format: "%.1f", average)
        case .duration:
            let hours = Int(average / 3600)
            let minutes = Int((average.truncatingRemainder(dividingBy: 3600)) / 60)
            return "\(hours)h \(minutes)m"
        default:
            return "N/A"
        }
    }
    
    /// Display string for total value
    public var totalValueDisplay: String {
        guard let total = totalValue else { return "N/A" }
        
        switch metricType {
        case .numeric:
            return String(format: "%.1f", total)
        case .duration:
            let hours = Int(total / 3600)
            let minutes = Int((total.truncatingRemainder(dividingBy: 3600)) / 60)
            return "\(hours)h \(minutes)m"
        default:
            return String(format: "%.1f", total)
        }
    }
    
    /// Display string for percentage change
    public var percentageChangeDisplay: String {
        guard let change = percentageChange else { return "N/A" }
        
        let sign = change >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.1f", change))%"
    }
    
    /// Color for percentage change display
    public var percentageChangeColor: String {
        guard let change = percentageChange else { return "#8E8E93" }
        
        if change > 0 {
            return "#34C759" // Green
        } else if change < 0 {
            return "#FF3B30" // Red
        } else {
            return "#8E8E93" // Gray
        }
    }
    
    /// Frequency percentage for most common value
    public var mostCommonValueFrequency: Double {
        guard totalEntries > 0 else { return 0 }
        return Double(mostCommonValueCount) / Double(totalEntries) * 100
    }
}

// MARK: - Overall Analytics Statistics

/// Overall analytics statistics across all metrics
public struct AnalyticsStatistics: Codable, Equatable {
    /// Date range this analytics covers
    public let dateRange: DateInterval
    
    /// Filter used to generate this data
    public let appliedFilter: DateRangeFilter
    
    /// Statistics for individual metrics
    public let metricStatistics: [MetricStatistics]
    
    /// Total entries across all metrics
    public let totalEntries: Int
    
    /// Number of active metrics (metrics with entries)
    public let activeMetrics: Int
    
    /// Total number of unique days with entries
    public let uniqueDaysWithEntries: Int
    
    /// Average entries per day
    public let averageEntriesPerDay: Double
    
    /// Most active day of the week
    public let mostActiveWeekday: String?
    
    /// Least active day of the week
    public let leastActiveWeekday: String?
    
    /// Most productive hour of the day (24-hour format)
    public let mostProductiveHour: Int?
    
    /// Current overall streak (days with at least one entry)
    public let overallCurrentStreak: Int
    
    /// Longest overall streak
    public let overallLongestStreak: Int
    
    /// When this analytics data was computed
    public let generatedAt: Date
    
    public init(
        dateRange: DateInterval,
        appliedFilter: DateRangeFilter,
        metricStatistics: [MetricStatistics] = [],
        totalEntries: Int = 0,
        activeMetrics: Int = 0,
        uniqueDaysWithEntries: Int = 0,
        averageEntriesPerDay: Double = 0.0,
        mostActiveWeekday: String? = nil,
        leastActiveWeekday: String? = nil,
        mostProductiveHour: Int? = nil,
        overallCurrentStreak: Int = 0,
        overallLongestStreak: Int = 0,
        generatedAt: Date = Date()
    ) {
        self.dateRange = dateRange
        self.appliedFilter = appliedFilter
        self.metricStatistics = metricStatistics
        self.totalEntries = totalEntries
        self.activeMetrics = activeMetrics
        self.uniqueDaysWithEntries = uniqueDaysWithEntries
        self.averageEntriesPerDay = averageEntriesPerDay
        self.mostActiveWeekday = mostActiveWeekday
        self.leastActiveWeekday = leastActiveWeekday
        self.mostProductiveHour = mostProductiveHour
        self.overallCurrentStreak = overallCurrentStreak
        self.overallLongestStreak = overallLongestStreak
        self.generatedAt = generatedAt
    }
    
    /// Whether there is any data to display
    public var hasData: Bool {
        return totalEntries > 0
    }
    
    /// Get statistics for a specific metric
    public func statistics(for metricId: String) -> MetricStatistics? {
        return metricStatistics.first { $0.id == metricId }
    }
    
    /// Get metrics sorted by total entries (most active first)
    public var metricsByActivity: [MetricStatistics] {
        return metricStatistics.sorted { $0.totalEntries > $1.totalEntries }
    }
    
    /// Get metrics with numeric data sorted by average value
    public var numericMetricsByAverage: [MetricStatistics] {
        return metricStatistics
            .filter { $0.supportsNumericAnalysis && $0.averageValue != nil }
            .sorted { ($0.averageValue ?? 0) > ($1.averageValue ?? 0) }
    }
    
    /// Display string for current overall streak
    public var overallCurrentStreakDisplay: String {
        if overallCurrentStreak == 0 {
            return "No streak"
        } else if overallCurrentStreak == 1 {
            return "1 day"
        } else {
            return "\(overallCurrentStreak) days"
        }
    }
    
    /// Display string for longest overall streak
    public var overallLongestStreakDisplay: String {
        if overallLongestStreak == 0 {
            return "No streak"
        } else if overallLongestStreak == 1 {
            return "1 day"
        } else {
            return "\(overallLongestStreak) days"
        }
    }
    
    /// Display string for most productive hour
    public var mostProductiveHourDisplay: String {
        guard let hour = mostProductiveHour else { return "N/A" }
        
        if hour == 0 {
            return "12:00 AM"
        } else if hour < 12 {
            return "\(hour):00 AM"
        } else if hour == 12 {
            return "12:00 PM"
        } else {
            return "\(hour - 12):00 PM"
        }
    }
    
    /// Summary text for the analytics period
    public var periodSummary: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        
        switch appliedFilter {
        case .today:
            return "Today"
        case .week:
            return "This week"
        case .month:
            return "This month"
        case .threeMonths:
            return "Last 3 months"
        case .all:
            return "All time"
        }
    }
    
    /// Engagement level based on entries per day
    public var engagementLevel: String {
        if averageEntriesPerDay >= 5 {
            return "Excellent"
        } else if averageEntriesPerDay >= 3 {
            return "Good"
        } else if averageEntriesPerDay >= 1 {
            return "Moderate"
        } else if averageEntriesPerDay > 0 {
            return "Light"
        } else {
            return "None"
        }
    }
    
    /// Color for engagement level
    public var engagementColor: String {
        switch engagementLevel {
        case "Excellent":
            return "#34C759" // Green
        case "Good":
            return "#30D158" // Light Green
        case "Moderate":
            return "#FF9F0A" // Orange
        case "Light":
            return "#FF6B35" // Red-Orange
        default:
            return "#8E8E93" // Gray
        }
    }
}

// MARK: - Chart Data Point

/// Data point for chart visualization
public struct ChartDataPoint: Codable, Identifiable, Equatable {
    /// Unique identifier
    public let id: String
    
    /// X-axis value (typically date)
    public let x: Double
    
    /// Y-axis value (the metric value)
    public let y: Double
    
    /// Optional label for display
    public let label: String?
    
    /// Optional category for grouping
    public let category: String?
    
    /// Original entry date
    public let date: Date
    
    /// Original metric value (for reference)
    public let originalValue: MetricValue
    
    public init(
        id: String = UUID().uuidString,
        x: Double,
        y: Double,
        label: String? = nil,
        category: String? = nil,
        date: Date,
        originalValue: MetricValue
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.label = label
        self.category = category
        self.date = date
        self.originalValue = originalValue
    }
    
    /// Display string for this data point
    public var displayValue: String {
        if let label = label {
            return label
        } else {
            return String(format: "%.1f", y)
        }
    }
}

// MARK: - Calendar Extensions

private extension Calendar {
    func startOfDay(for date: Date) -> Date {
        return self.startOfDay(for: date)
    }
    
    func endOfDay(for date: Date) -> Date {
        var components = DateComponents()
        components.day = 1
        components.second = -1
        return self.date(byAdding: components, to: startOfDay(for: date)) ?? date
    }
}

// MARK: - Collection Extensions

public extension Collection where Element == MetricStatistics {
    /// Filter statistics that have data
    var withData: [MetricStatistics] {
        return filter { $0.hasData }
    }
    
    /// Filter statistics that support numeric analysis
    var numericMetrics: [MetricStatistics] {
        return filter { $0.supportsNumericAnalysis }
    }
    
    /// Get total entries across all metrics
    var totalEntriesCount: Int {
        return reduce(0) { $0 + $1.totalEntries }
    }
}

public extension Collection where Element == ChartDataPoint {
    /// Sort data points by date
    var sortedByDate: [ChartDataPoint] {
        return sorted { $0.date < $1.date }
    }
    
    /// Group data points by category
    var groupedByCategory: [String: [ChartDataPoint]] {
        return Dictionary(grouping: self) { $0.category ?? "Unknown" }
    }
}

// MARK: - MetricValue Wrapper

/// Type-safe wrapper for metric values that can be encoded/decoded
public enum MetricValue: Codable, Equatable {
    case numeric(Double)
    case integer(Int)
    case boolean(Bool)
    case text(String)
    case duration(TimeInterval)
    
    public init(from value: Any) {
        switch value {
        case let doubleValue as Double:
            self = .numeric(doubleValue)
        case let intValue as Int:
            self = .integer(intValue)
        case let boolValue as Bool:
            self = .boolean(boolValue)
        case let stringValue as String:
            self = .text(stringValue)
        case let timeInterval as TimeInterval:
            self = .duration(timeInterval)
        default:
            // Default to string representation
            self = .text(String(describing: value))
        }
    }
    
    public var anyValue: Any {
        switch self {
        case .numeric(let value): return value
        case .integer(let value): return value
        case .boolean(let value): return value
        case .text(let value): return value
        case .duration(let value): return value
        }
    }
    
    public var displayString: String {
        switch self {
        case .numeric(let value): return String(format: "%.2f", value)
        case .integer(let value): return String(value)
        case .boolean(let value): return value ? "Yes" : "No"
        case .text(let value): return value
        case .duration(let value): return String(format: "%.1f seconds", value)
        }
    }
}