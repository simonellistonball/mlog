//
//  ChartDataProcessor.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Charts

/// Utility class for processing entry data into chart-friendly formats
public struct ChartDataProcessor {
    
    // MARK: - Chart Data Generation
    
    /// Generate line chart data points from entries
    public static func generateLineChartData(
        entries: [GuestEntry],
        metric: GuestMetric,
        dateRange: DateInterval,
        aggregation: DataAggregation = .daily()
    ) -> [ChartDataPoint] {
        
        guard metric.type.supportsNumericAnalysis else { return [] }
        
        let filteredEntries = entries.filter { entry in
            entry.metricId == metric.id && dateRange.contains(entry.recordedAt)
        }.sorted { $0.recordedAt < $1.recordedAt }
        
        guard !filteredEntries.isEmpty else { return [] }
        
        // Group entries by aggregation period
        let groupedEntries = groupEntriesByPeriod(filteredEntries, aggregation: aggregation)
        
        // Convert to chart data points
        var chartPoints: [ChartDataPoint] = []
        
        for (periodStart, periodEntries) in groupedEntries.sorted(by: { $0.key < $1.key }) {
            let numericValues = periodEntries.compactMap { $0.value.numericValue }
            guard !numericValues.isEmpty else { continue }
            
            let aggregatedValue: Double
            switch aggregation.statisticType {
            case .average:
                aggregatedValue = numericValues.reduce(0, +) / Double(numericValues.count)
            case .sum:
                aggregatedValue = numericValues.reduce(0, +)
            case .maximum:
                aggregatedValue = numericValues.max() ?? 0
            case .minimum:
                aggregatedValue = numericValues.min() ?? 0
            case .count:
                aggregatedValue = Double(numericValues.count)
            }
            
            let chartPoint = ChartDataPoint(
                x: periodStart.timeIntervalSince1970,
                y: aggregatedValue,
                label: formatValueForDisplay(aggregatedValue, metric: metric),
                category: metric.name,
                date: periodStart,
                originalValue: .numeric(aggregatedValue)
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints
    }
    
    /// Generate bar chart data points from entries
    public static func generateBarChartData(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        dateRange: DateInterval,
        groupBy: BarChartGrouping = .metric
    ) -> [ChartDataPoint] {
        
        let filteredEntries = entries.filter { dateRange.contains($0.recordedAt) }
        
        switch groupBy {
        case .metric:
            return generateBarChartByMetric(entries: filteredEntries, metrics: metrics)
        case .weekday:
            return generateBarChartByWeekday(entries: filteredEntries, metrics: metrics)
        case .hour:
            return generateBarChartByHour(entries: filteredEntries, metrics: metrics)
        case .period:
            return generateBarChartByPeriod(entries: filteredEntries, metrics: metrics, dateRange: dateRange)
        }
    }
    
    /// Generate pie chart data points from entries
    public static func generatePieChartData(
        entries: [GuestEntry],
        metric: GuestMetric,
        dateRange: DateInterval,
        categoryBy: PieChartCategory = .value
    ) -> [ChartDataPoint] {
        
        let filteredEntries = entries.filter { entry in
            entry.metricId == metric.id && dateRange.contains(entry.recordedAt)
        }
        
        guard !filteredEntries.isEmpty else { return [] }
        
        switch categoryBy {
        case .value:
            return generatePieChartByValue(entries: filteredEntries, metric: metric)
        case .timeOfDay:
            return generatePieChartByTimeOfDay(entries: filteredEntries)
        case .weekday:
            return generatePieChartByWeekday(entries: filteredEntries)
        }
    }
    
    // MARK: - Data Aggregation Methods
    
    private static func groupEntriesByPeriod(
        _ entries: [GuestEntry],
        aggregation: DataAggregation
    ) -> [Date: [GuestEntry]] {
        
        let calendar = Calendar.current
        
        return Dictionary(grouping: entries) { entry in
            switch aggregation {
            case .hourly:
                var components = calendar.dateComponents([.year, .month, .day, .hour], from: entry.recordedAt)
                components.minute = 0
                components.second = 0
                return calendar.date(from: components) ?? entry.recordedAt
                
            case .daily:
                return calendar.startOfDay(for: entry.recordedAt)
                
            case .weekly:
                let weekInterval = calendar.dateInterval(of: .weekOfYear, for: entry.recordedAt)
                return weekInterval?.start ?? entry.recordedAt
                
            case .monthly:
                let monthInterval = calendar.dateInterval(of: .month, for: entry.recordedAt)
                return monthInterval?.start ?? entry.recordedAt
            }
        }
    }
    
    // MARK: - Bar Chart Generators
    
    private static func generateBarChartByMetric(
        entries: [GuestEntry],
        metrics: [GuestMetric]
    ) -> [ChartDataPoint] {
        
        var chartPoints: [ChartDataPoint] = []
        
        for metric in metrics {
            let metricEntries = entries.filter { $0.metricId == metric.id }
            guard !metricEntries.isEmpty else { continue }
            
            let value: Double
            if metric.type.supportsNumericAnalysis {
                let numericValues = metricEntries.compactMap { $0.value.numericValue }
                value = numericValues.isEmpty ? 0 : numericValues.reduce(0, +) / Double(numericValues.count)
            } else {
                value = Double(metricEntries.count)
            }
            
            let chartPoint = ChartDataPoint(
                x: Double(metrics.firstIndex(where: { $0.id == metric.id }) ?? 0),
                y: value,
                label: metric.name,
                category: metric.name,
                date: Date(),
                originalValue: .numeric(value)
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints
    }
    
    private static func generateBarChartByWeekday(
        entries: [GuestEntry],
        metrics: [GuestMetric]
    ) -> [ChartDataPoint] {
        
        let calendar = Calendar.current
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEE" // Mon, Tue, etc.
        
        // Group entries by weekday
        let entriesByWeekday = Dictionary(grouping: entries) { entry in
            calendar.component(.weekday, from: entry.recordedAt)
        }
        
        var chartPoints: [ChartDataPoint] = []
        
        // Process each weekday (1 = Sunday, 2 = Monday, etc.)
        for weekday in 1...7 {
            let weekdayEntries = entriesByWeekday[weekday] ?? []
            let count = Double(weekdayEntries.count)
            
            // Create a sample date for this weekday to get the name
            let sampleDate = calendar.date(bySetting: .weekday, value: weekday, of: Date()) ?? Date()
            let weekdayName = weekdayFormatter.string(from: sampleDate)
            
            let chartPoint = ChartDataPoint(
                x: Double(weekday),
                y: count,
                label: weekdayName,
                category: "Weekday",
                date: sampleDate,
                originalValue: .numeric(count)
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints.sorted { $0.x < $1.x }
    }
    
    private static func generateBarChartByHour(
        entries: [GuestEntry],
        metrics: [GuestMetric]
    ) -> [ChartDataPoint] {
        
        let calendar = Calendar.current
        
        // Group entries by hour
        let entriesByHour = Dictionary(grouping: entries) { entry in
            calendar.component(.hour, from: entry.recordedAt)
        }
        
        var chartPoints: [ChartDataPoint] = []
        
        for hour in 0...23 {
            let hourEntries = entriesByHour[hour] ?? []
            let count = Double(hourEntries.count)
            
            let hourLabel = hour == 0 ? "12 AM" : 
                          hour < 12 ? "\(hour) AM" : 
                          hour == 12 ? "12 PM" : 
                          "\(hour - 12) PM"
            
            let chartPoint = ChartDataPoint(
                x: Double(hour),
                y: count,
                label: hourLabel,
                category: "Hour",
                date: Date(),
                originalValue: .numeric(count)
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints.filter { $0.y > 0 } // Only show hours with data
    }
    
    private static func generateBarChartByPeriod(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        dateRange: DateInterval
    ) -> [ChartDataPoint] {
        
        let calendar = Calendar.current
        let groupedEntries = Dictionary(grouping: entries) { entry in
            calendar.startOfDay(for: entry.recordedAt)
        }
        
        var chartPoints: [ChartDataPoint] = []
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMM d"
        
        for (date, dayEntries) in groupedEntries.sorted(by: { $0.key < $1.key }) {
            let count = Double(dayEntries.count)
            let dateLabel = dateFormatter.string(from: date)
            
            let chartPoint = ChartDataPoint(
                x: date.timeIntervalSince1970,
                y: count,
                label: dateLabel,
                category: "Daily",
                date: date,
                originalValue: .numeric(count)
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints
    }
    
    // MARK: - Pie Chart Generators
    
    private static func generatePieChartByValue(
        entries: [GuestEntry],
        metric: GuestMetric
    ) -> [ChartDataPoint] {
        
        // Count occurrences of each value
        var valueCounts: [String: Int] = [:]
        
        for entry in entries {
            let valueString: String
            switch metric.type {
            case .boolean:
                if let boolValue = entry.value.rawValue as? Bool {
                    valueString = metric.configuration.displayString(for: boolValue)
                } else {
                    valueString = "Unknown"
                }
            case .scale:
                if let scaleValue = entry.value.rawValue as? Int {
                    valueString = metric.configuration.displayString(for: scaleValue)
                } else {
                    valueString = "Unknown"
                }
            default:
                valueString = metric.configuration.displayString(for: entry.value.rawValue)
            }
            
            valueCounts[valueString, default: 0] += 1
        }
        
        var chartPoints: [ChartDataPoint] = []
        let total = Double(entries.count)
        
        for (i, (value, count)) in valueCounts.enumerated() {
            let percentage = Double(count) / total * 100
            
            let chartPoint = ChartDataPoint(
                x: Double(i),
                y: percentage,
                label: value,
                category: value,
                date: Date(),
                originalValue: .numeric(Double(count))
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints.sorted { $0.y > $1.y } // Sort by percentage descending
    }
    
    private static func generatePieChartByTimeOfDay(entries: [GuestEntry]) -> [ChartDataPoint] {
        let calendar = Calendar.current
        
        // Define time periods
        let timePeriods = [
            ("Morning", 6..<12),
            ("Afternoon", 12..<17),
            ("Evening", 17..<21),
            ("Night", 21..<24),
            ("Late Night", 0..<6)
        ]
        
        var periodCounts: [String: Int] = [:]
        
        for entry in entries {
            let hour = calendar.component(.hour, from: entry.recordedAt)
            
            for (periodName, hourRange) in timePeriods {
                if hourRange.contains(hour) {
                    periodCounts[periodName, default: 0] += 1
                    break
                }
            }
        }
        
        var chartPoints: [ChartDataPoint] = []
        let total = Double(entries.count)
        
        for (i, (period, count)) in periodCounts.enumerated() {
            guard count > 0 else { continue }
            
            let percentage = Double(count) / total * 100
            
            let chartPoint = ChartDataPoint(
                x: Double(i),
                y: percentage,
                label: period,
                category: period,
                date: Date(),
                originalValue: .numeric(Double(count))
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints.sorted { $0.y > $1.y }
    }
    
    private static func generatePieChartByWeekday(entries: [GuestEntry]) -> [ChartDataPoint] {
        let calendar = Calendar.current
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEEE"
        
        var weekdayCounts: [String: Int] = [:]
        
        for entry in entries {
            let weekday = weekdayFormatter.string(from: entry.recordedAt)
            weekdayCounts[weekday, default: 0] += 1
        }
        
        var chartPoints: [ChartDataPoint] = []
        let total = Double(entries.count)
        
        for (i, (weekday, count)) in weekdayCounts.enumerated() {
            let percentage = Double(count) / total * 100
            
            let chartPoint = ChartDataPoint(
                x: Double(i),
                y: percentage,
                label: weekday,
                category: weekday,
                date: Date(),
                originalValue: .numeric(Double(count))
            )
            
            chartPoints.append(chartPoint)
        }
        
        return chartPoints.sorted { $0.y > $1.y }
    }
    
    // MARK: - Utility Methods
    
    private static func formatValueForDisplay(_ value: Double, metric: GuestMetric) -> String {
        return metric.configuration.displayString(for: value)
    }
    
    /// Fill missing data points with zero values or interpolated values
    public static func fillMissingDataPoints(
        _ points: [ChartDataPoint],
        dateRange: DateInterval,
        fillStrategy: FillStrategy = .zero
    ) -> [ChartDataPoint] {
        
        guard !points.isEmpty else { return [] }
        
        let calendar = Calendar.current
        let sortedPoints = points.sorted { $0.date < $1.date }
        
        var filledPoints: [ChartDataPoint] = []
        var currentDate = calendar.startOfDay(for: dateRange.start)
        let endDate = calendar.startOfDay(for: dateRange.end)
        
        var pointIndex = 0
        
        while currentDate <= endDate {
            // Check if we have a data point for this date
            if pointIndex < sortedPoints.count,
               calendar.isDate(sortedPoints[pointIndex].date, inSameDayAs: currentDate) {
                filledPoints.append(sortedPoints[pointIndex])
                pointIndex += 1
            } else {
                // Fill missing data point
                let filledValue: Double
                switch fillStrategy {
                case .zero:
                    filledValue = 0
                case .interpolate:
                    filledValue = interpolateValue(at: currentDate, from: sortedPoints)
                case .previousValue:
                    filledValue = filledPoints.last?.y ?? 0
                }
                
                let filledPoint = ChartDataPoint(
                    x: currentDate.timeIntervalSince1970,
                    y: filledValue,
                    date: currentDate,
                    originalValue: .numeric(filledValue)
                )
                
                filledPoints.append(filledPoint)
            }
            
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
        }
        
        return filledPoints
    }
    
    private static func interpolateValue(at date: Date, from points: [ChartDataPoint]) -> Double {
        let sortedPoints = points.sorted { $0.date < $1.date }
        
        guard sortedPoints.count >= 2 else {
            return sortedPoints.first?.y ?? 0
        }
        
        // Find surrounding points
        var beforePoint: ChartDataPoint?
        var afterPoint: ChartDataPoint?
        
        for point in sortedPoints {
            if point.date <= date {
                beforePoint = point
            } else if afterPoint == nil {
                afterPoint = point
                break
            }
        }
        
        guard let before = beforePoint, let after = afterPoint else {
            return sortedPoints.first?.y ?? 0
        }
        
        // Linear interpolation
        let timeDiff = after.date.timeIntervalSince(before.date)
        let targetTimeDiff = date.timeIntervalSince(before.date)
        let ratio = targetTimeDiff / timeDiff
        
        return before.y + (after.y - before.y) * ratio
    }
    
    /// Smooth data points using moving average
    public static func smoothDataPoints(_ points: [ChartDataPoint], windowSize: Int = 3) -> [ChartDataPoint] {
        guard points.count > windowSize else { return points }
        
        let sortedPoints = points.sorted { $0.date < $1.date }
        var smoothedPoints: [ChartDataPoint] = []
        
        for i in 0..<sortedPoints.count {
            let windowStart = max(0, i - windowSize / 2)
            let windowEnd = min(sortedPoints.count - 1, i + windowSize / 2)
            
            let windowPoints = Array(sortedPoints[windowStart...windowEnd])
            let averageY = windowPoints.map { $0.y }.reduce(0, +) / Double(windowPoints.count)
            
            let smoothedPoint = ChartDataPoint(
                x: sortedPoints[i].x,
                y: averageY,
                label: sortedPoints[i].label,
                category: sortedPoints[i].category,
                date: sortedPoints[i].date,
                originalValue: sortedPoints[i].originalValue
            )
            
            smoothedPoints.append(smoothedPoint)
        }
        
        return smoothedPoints
    }
}

// MARK: - Supporting Enums

/// Data aggregation options for charts
public enum DataAggregation {
    case hourly(statisticType: StatisticType = .average)
    case daily(statisticType: StatisticType = .average)
    case weekly(statisticType: StatisticType = .average)
    case monthly(statisticType: StatisticType = .average)
    
    var statisticType: StatisticType {
        switch self {
        case .hourly(let type), .daily(let type), .weekly(let type), .monthly(let type):
            return type
        }
    }
}

/// Statistic calculation type
public enum StatisticType {
    case average
    case sum
    case maximum
    case minimum
    case count
}

/// Bar chart grouping options
public enum BarChartGrouping {
    case metric
    case weekday
    case hour
    case period
}

/// Pie chart category options
public enum PieChartCategory {
    case value
    case timeOfDay
    case weekday
}

/// Fill strategy for missing data points
public enum FillStrategy {
    case zero
    case interpolate
    case previousValue
}