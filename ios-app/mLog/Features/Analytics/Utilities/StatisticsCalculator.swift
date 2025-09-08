//
//  StatisticsCalculator.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Utility class for calculating statistics from entry data
public struct StatisticsCalculator {
    
    // MARK: - Main Statistics Calculation
    
    /// Calculate comprehensive analytics statistics for given entries and metrics
    public static func calculateAnalytics(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        dateRange: DateInterval,
        filter: DateRangeFilter
    ) -> AnalyticsStatistics {
        
        // Filter entries within date range
        let filteredEntries = entries.filter { entry in
            dateRange.contains(entry.recordedAt)
        }
        
        // Calculate metric-specific statistics
        let metricStatistics = metrics.map { metric in
            calculateMetricStatistics(
                metric: metric,
                entries: filteredEntries.filter { $0.metricId == metric.id },
                dateRange: dateRange
            )
        }
        
        // Calculate overall statistics
        let totalEntries = filteredEntries.count
        let activeMetrics = metricStatistics.filter { $0.hasData }.count
        let uniqueDaysWithEntries = calculateUniqueDaysWithEntries(filteredEntries)
        let averageEntriesPerDay = calculateAverageEntriesPerDay(filteredEntries, dateRange: dateRange)
        
        // Calculate activity patterns
        let (mostActiveWeekday, leastActiveWeekday) = calculateWeekdayActivity(filteredEntries)
        let mostProductiveHour = calculateMostProductiveHour(filteredEntries)
        
        // Calculate overall streaks
        let (currentStreak, longestStreak) = calculateOverallStreaks(filteredEntries)
        
        return AnalyticsStatistics(
            dateRange: dateRange,
            appliedFilter: filter,
            metricStatistics: metricStatistics,
            totalEntries: totalEntries,
            activeMetrics: activeMetrics,
            uniqueDaysWithEntries: uniqueDaysWithEntries,
            averageEntriesPerDay: averageEntriesPerDay,
            mostActiveWeekday: mostActiveWeekday,
            leastActiveWeekday: leastActiveWeekday,
            mostProductiveHour: mostProductiveHour,
            overallCurrentStreak: currentStreak,
            overallLongestStreak: longestStreak
        )
    }
    
    // MARK: - Metric-Specific Statistics
    
    /// Calculate statistics for a specific metric
    public static func calculateMetricStatistics(
        metric: GuestMetric,
        entries: [GuestEntry],
        dateRange: DateInterval
    ) -> MetricStatistics {
        
        let sortedEntries = entries.sorted { $0.recordedAt < $1.recordedAt }
        
        // Basic counts
        let totalEntries = entries.count
        let entriesPerDay = calculateAverageEntriesPerDay(entries, dateRange: dateRange)
        
        // Latest entry info
        let latestEntry = sortedEntries.last
        let latestValue = latestEntry?.value.rawValue
        let latestEntryDate = latestEntry?.recordedAt
        
        // Numeric analysis (for compatible metrics)
        let numericAnalysis = calculateNumericAnalysis(entries: entries, metricType: metric.type)
        
        // Streak analysis
        let streakInfo = calculateStreakInfo(entries: entries)
        
        // Trend analysis
        let trendDirection = calculateTrendDirection(entries: entries, metricType: metric.type)
        
        // Percentage change from previous period
        let percentageChange = calculatePercentageChange(entries: entries, dateRange: dateRange, metricType: metric.type)
        
        // Most common value analysis
        let (mostCommonValue, mostCommonValueCount) = calculateMostCommonValue(entries: entries)
        
        return MetricStatistics(
            id: metric.id,
            metricName: metric.name,
            metricType: metric.type,
            dateRange: dateRange,
            totalEntries: totalEntries,
            averageValue: numericAnalysis.average,
            minimumValue: numericAnalysis.minimum,
            maximumValue: numericAnalysis.maximum,
            totalValue: numericAnalysis.total,
            latestValue: latestValue,
            latestEntryDate: latestEntryDate,
            streakInfo: streakInfo,
            trendDirection: trendDirection,
            percentageChange: percentageChange,
            entriesPerDay: entriesPerDay,
            mostCommonValue: mostCommonValue,
            mostCommonValueCount: mostCommonValueCount
        )
    }
    
    // MARK: - Numeric Analysis
    
    private struct NumericAnalysis {
        let average: Double?
        let minimum: Double?
        let maximum: Double?
        let total: Double?
    }
    
    private static func calculateNumericAnalysis(entries: [GuestEntry], metricType: MetricType) -> NumericAnalysis {
        guard metricType.supportsNumericAnalysis else {
            return NumericAnalysis(average: nil, minimum: nil, maximum: nil, total: nil)
        }
        
        let numericValues = entries.compactMap { $0.value.numericValue }
        guard !numericValues.isEmpty else {
            return NumericAnalysis(average: nil, minimum: nil, maximum: nil, total: nil)
        }
        
        let total = numericValues.reduce(0, +)
        let average = total / Double(numericValues.count)
        let minimum = numericValues.min()
        let maximum = numericValues.max()
        
        return NumericAnalysis(
            average: average,
            minimum: minimum,
            maximum: maximum,
            total: total
        )
    }
    
    // MARK: - Streak Analysis
    
    /// Calculate streak information for entries
    public static func calculateStreakInfo(entries: [GuestEntry]) -> StreakInfo {
        guard !entries.isEmpty else {
            return StreakInfo()
        }
        
        // Group entries by day
        let calendar = Calendar.current
        let entriesByDay = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        let uniqueDays = Array(entriesByDay.keys).sorted()
        
        // Calculate current streak
        let (currentStreak, currentStreakStart, isActive) = calculateCurrentStreak(uniqueDays: uniqueDays)
        
        // Calculate longest streak
        let (longestStreak, longestStreakRange) = calculateLongestStreak(uniqueDays: uniqueDays)
        
        return StreakInfo(
            currentStreak: currentStreak,
            longestStreak: longestStreak,
            currentStreakStart: currentStreakStart,
            longestStreakRange: longestStreakRange,
            isActive: isActive
        )
    }
    
    private static func calculateCurrentStreak(uniqueDays: [Date]) -> (streak: Int, startDate: Date?, isActive: Bool) {
        guard !uniqueDays.isEmpty else { return (0, nil, false) }
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let sortedDays = uniqueDays.sorted()
        
        var currentStreak = 0
        var streakStart: Date?
        var currentDate = today
        
        // Check if there's an entry today
        let isActive = sortedDays.contains(today)
        
        // Start from today (or yesterday if no entry today) and work backwards
        if !isActive {
            currentDate = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        }
        
        while sortedDays.contains(currentDate) {
            if currentStreak == 0 {
                streakStart = currentDate
            }
            currentStreak += 1
            currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate
        }
        
        return (currentStreak, streakStart, isActive)
    }
    
    private static func calculateLongestStreak(uniqueDays: [Date]) -> (streak: Int, range: DateInterval?) {
        guard !uniqueDays.isEmpty else { return (0, nil) }
        
        let calendar = Calendar.current
        let sortedDays = uniqueDays.sorted()
        
        var longestStreak = 0
        var longestStreakStart: Date?
        var longestStreakEnd: Date?
        
        var currentStreakLength = 1
        var currentStreakStart = sortedDays[0]
        
        for i in 1..<sortedDays.count {
            let previousDay = sortedDays[i - 1]
            let currentDay = sortedDays[i]
            
            if calendar.dateComponents([.day], from: previousDay, to: currentDay).day == 1 {
                // Consecutive days
                currentStreakLength += 1
            } else {
                // Streak broken, check if this was the longest
                if currentStreakLength > longestStreak {
                    longestStreak = currentStreakLength
                    longestStreakStart = currentStreakStart
                    longestStreakEnd = previousDay
                }
                
                // Start new streak
                currentStreakLength = 1
                currentStreakStart = currentDay
            }
        }
        
        // Check final streak
        if currentStreakLength > longestStreak {
            longestStreak = currentStreakLength
            longestStreakStart = currentStreakStart
            longestStreakEnd = sortedDays.last
        }
        
        let range: DateInterval?
        if let start = longestStreakStart, let end = longestStreakEnd {
            range = DateInterval(start: start, end: end)
        } else {
            range = nil
        }
        
        return (longestStreak, range)
    }
    
    // MARK: - Trend Analysis
    
    /// Calculate trend direction for entries
    public static func calculateTrendDirection(entries: [GuestEntry], metricType: MetricType) -> TrendDirection {
        guard metricType.supportsTrendAnalysis else {
            return .insufficient_data
        }
        
        let numericValues = entries.compactMap { $0.value.numericValue }
        guard numericValues.count >= 3 else {
            return .insufficient_data
        }
        
        // Use simple linear regression to determine trend
        let n = Double(numericValues.count)
        let x = Array(0..<numericValues.count).map(Double.init)
        let y = numericValues
        
        let sumX = x.reduce(0, +)
        let sumY = y.reduce(0, +)
        let sumXY = zip(x, y).map(*).reduce(0, +)
        let sumX2 = x.map { $0 * $0 }.reduce(0, +)
        
        // Calculate slope of regression line
        let denominator = n * sumX2 - sumX * sumX
        guard denominator != 0 else { return .stable }
        
        let slope = (n * sumXY - sumX * sumY) / denominator
        
        // Determine trend based on slope
        let threshold = 0.1 // Minimum slope to consider as trending
        if slope > threshold {
            return .increasing
        } else if slope < -threshold {
            return .decreasing
        } else {
            return .stable
        }
    }
    
    // MARK: - Activity Patterns
    
    private static func calculateUniqueDaysWithEntries(_ entries: [GuestEntry]) -> Int {
        let calendar = Calendar.current
        let uniqueDays = Set(entries.map { calendar.startOfDay(for: $0.recordedAt) })
        return uniqueDays.count
    }
    
    private static func calculateAverageEntriesPerDay(_ entries: [GuestEntry], dateRange: DateInterval) -> Double {
        guard !entries.isEmpty else { return 0 }
        
        let daysDuration = dateRange.duration / (24 * 60 * 60)
        let totalDays = max(1, daysDuration) // Avoid division by zero
        
        return Double(entries.count) / totalDays
    }
    
    private static func calculateWeekdayActivity(_ entries: [GuestEntry]) -> (mostActive: String?, leastActive: String?) {
        guard !entries.isEmpty else { return (nil, nil) }
        
        let calendar = Calendar.current
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEEE" // Full weekday name
        
        // Count entries by weekday
        var weekdayCounts: [String: Int] = [:]
        for entry in entries {
            let weekday = weekdayFormatter.string(from: entry.recordedAt)
            weekdayCounts[weekday, default: 0] += 1
        }
        
        guard !weekdayCounts.isEmpty else { return (nil, nil) }
        
        let sortedWeekdays = weekdayCounts.sorted { $0.value > $1.value }
        let mostActive = sortedWeekdays.first?.key
        let leastActive = sortedWeekdays.last?.key
        
        return (mostActive, leastActive)
    }
    
    private static func calculateMostProductiveHour(_ entries: [GuestEntry]) -> Int? {
        guard !entries.isEmpty else { return nil }
        
        let calendar = Calendar.current
        
        // Count entries by hour
        var hourCounts: [Int: Int] = [:]
        for entry in entries {
            let hour = calendar.component(.hour, from: entry.recordedAt)
            hourCounts[hour, default: 0] += 1
        }
        
        return hourCounts.max { $0.value < $1.value }?.key
    }
    
    private static func calculateOverallStreaks(_ entries: [GuestEntry]) -> (current: Int, longest: Int) {
        guard !entries.isEmpty else { return (0, 0) }
        
        let calendar = Calendar.current
        let entriesByDay = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        let uniqueDays = Array(entriesByDay.keys).sorted()
        let (currentStreak, _, _) = calculateCurrentStreak(uniqueDays: uniqueDays)
        let (longestStreak, _) = calculateLongestStreak(uniqueDays: uniqueDays)
        
        return (currentStreak, longestStreak)
    }
    
    // MARK: - Percentage Change Calculation
    
    private static func calculatePercentageChange(
        entries: [GuestEntry],
        dateRange: DateInterval,
        metricType: MetricType
    ) -> Double? {
        guard metricType.supportsNumericAnalysis else { return nil }
        
        let calendar = Calendar.current
        let currentPeriodDuration = dateRange.duration
        
        // Calculate start of previous period
        let previousPeriodStart = calendar.date(byAdding: .second, value: -Int(currentPeriodDuration), to: dateRange.start)
        guard let previousStart = previousPeriodStart else { return nil }
        
        let previousPeriodRange = DateInterval(start: previousStart, end: dateRange.start)
        
        // Filter entries for each period
        let currentEntries = entries.filter { dateRange.contains($0.recordedAt) }
        let previousEntries = entries.filter { previousPeriodRange.contains($0.recordedAt) }
        
        // Calculate averages
        let currentValues = currentEntries.compactMap { $0.value.numericValue }
        let previousValues = previousEntries.compactMap { $0.value.numericValue }
        
        guard !currentValues.isEmpty && !previousValues.isEmpty else { return nil }
        
        let currentAverage = currentValues.reduce(0, +) / Double(currentValues.count)
        let previousAverage = previousValues.reduce(0, +) / Double(previousValues.count)
        
        guard previousAverage != 0 else { return nil }
        
        return ((currentAverage - previousAverage) / previousAverage) * 100
    }
    
    // MARK: - Most Common Value Analysis
    
    private static func calculateMostCommonValue(entries: [GuestEntry]) -> (value: Any?, count: Int) {
        guard !entries.isEmpty else { return (nil, 0) }
        
        // Count occurrences of each value
        var valueCounts: [String: Int] = [:]
        
        for entry in entries {
            let valueString = entry.value.stringValue
            valueCounts[valueString, default: 0] += 1
        }
        
        guard let mostCommon = valueCounts.max(by: { $0.value < $1.value }) else {
            return (nil, 0)
        }
        
        // Try to convert back to appropriate type
        let mostCommonValue: Any
        if let intValue = Int(mostCommon.key) {
            mostCommonValue = intValue
        } else if let doubleValue = Double(mostCommon.key) {
            mostCommonValue = doubleValue
        } else if mostCommon.key == "true" {
            mostCommonValue = true
        } else if mostCommon.key == "false" {
            mostCommonValue = false
        } else {
            mostCommonValue = mostCommon.key
        }
        
        return (mostCommonValue, mostCommon.value)
    }
    
    // MARK: - Utility Methods
    
    /// Calculate completion rate for a metric over a date range
    public static func calculateCompletionRate(
        entries: [GuestEntry],
        dateRange: DateInterval,
        expectedFrequency: ExpectedFrequency = .daily
    ) -> Double {
        let calendar = Calendar.current
        let entriesByDay = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        let daysWithEntries = entriesByDay.count
        let totalExpectedDays: Int
        
        switch expectedFrequency {
        case .daily:
            totalExpectedDays = Int(dateRange.duration / (24 * 60 * 60))
        case .weekly:
            totalExpectedDays = max(1, Int(dateRange.duration / (7 * 24 * 60 * 60)))
        case .monthly:
            let monthsInRange = calendar.dateComponents([.month], from: dateRange.start, to: dateRange.end).month ?? 1
            totalExpectedDays = max(1, monthsInRange)
        }
        
        guard totalExpectedDays > 0 else { return 0 }
        return Double(daysWithEntries) / Double(totalExpectedDays) * 100
    }
    
    /// Calculate correlation between two metrics
    public static func calculateCorrelation(entries1: [GuestEntry], entries2: [GuestEntry]) -> Double? {
        // Group entries by day for both metrics
        let calendar = Calendar.current
        
        let entries1ByDay = Dictionary(grouping: entries1) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        let entries2ByDay = Dictionary(grouping: entries2) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        // Find common days
        let commonDays = Set(entries1ByDay.keys).intersection(Set(entries2ByDay.keys))
        guard commonDays.count >= 3 else { return nil } // Need at least 3 data points
        
        // Calculate average values for each day
        var values1: [Double] = []
        var values2: [Double] = []
        
        for day in commonDays {
            let dayEntries1 = entries1ByDay[day]?.compactMap { $0.value.numericValue } ?? []
            let dayEntries2 = entries2ByDay[day]?.compactMap { $0.value.numericValue } ?? []
            
            guard !dayEntries1.isEmpty && !dayEntries2.isEmpty else { continue }
            
            let avg1 = dayEntries1.reduce(0, +) / Double(dayEntries1.count)
            let avg2 = dayEntries2.reduce(0, +) / Double(dayEntries2.count)
            
            values1.append(avg1)
            values2.append(avg2)
        }
        
        guard values1.count == values2.count && values1.count >= 3 else { return nil }
        
        // Calculate Pearson correlation coefficient
        let n = Double(values1.count)
        let sum1 = values1.reduce(0, +)
        let sum2 = values2.reduce(0, +)
        let sum1Sq = values1.map { $0 * $0 }.reduce(0, +)
        let sum2Sq = values2.map { $0 * $0 }.reduce(0, +)
        let sum1_2 = zip(values1, values2).map(*).reduce(0, +)
        
        let numerator = n * sum1_2 - sum1 * sum2
        let denominator = sqrt((n * sum1Sq - sum1 * sum1) * (n * sum2Sq - sum2 * sum2))
        
        guard denominator != 0 else { return nil }
        
        return numerator / denominator
    }
}

// MARK: - Expected Frequency

/// Expected frequency for a metric (used in completion rate calculations)
public enum ExpectedFrequency {
    case daily
    case weekly
    case monthly
}