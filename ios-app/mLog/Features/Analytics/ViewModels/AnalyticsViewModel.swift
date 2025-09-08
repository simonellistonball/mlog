//
//  AnalyticsViewModel.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import SwiftUI

/// ViewModel for managing analytics dashboard data and interactions
@MainActor
public final class AnalyticsViewModel: BaseViewModel {
    
    // MARK: - Dependencies
    
    private let guestRepository: GuestRepositoryProtocol
    private let logger: Logger
    
    // MARK: - Published Properties
    
    /// Current analytics statistics
    @Published public var analytics: AnalyticsStatistics?
    
    /// Currently selected date range filter
    @Published public var selectedFilter: DateRangeFilter = .week {
        didSet {
            if oldValue != selectedFilter {
                Task {
                    await refreshAnalytics()
                }
            }
        }
    }
    
    /// Available metrics for analysis
    @Published public var metrics: [GuestMetric] = []
    
    /// All entries for current session
    @Published public var entries: [GuestEntry] = []
    
    /// Currently selected metric for detailed analysis
    @Published public var selectedMetricId: String? {
        didSet {
            if oldValue != selectedMetricId {
                updateDetailedMetricAnalytics()
            }
        }
    }
    
    /// Detailed analytics for selected metric
    @Published public var detailedMetricAnalytics: MetricStatistics?
    
    /// Chart data for line chart
    @Published public var lineChartData: [ChartDataPoint] = []
    
    /// Chart data for bar chart
    @Published public var barChartData: [ChartDataPoint] = []
    
    /// Chart data for pie chart
    @Published public var pieChartData: [ChartDataPoint] = []
    
    /// Export result for sharing
    @Published public var exportResult: DataExporter.ExportResult?
    
    /// Whether analytics are being refreshed
    @Published public var isRefreshing = false
    
    /// Whether export is in progress
    @Published public var isExporting = false
    
    /// Show export options sheet
    @Published public var showExportOptions = false
    
    /// Show metric selection sheet
    @Published public var showMetricSelection = false
    
    // MARK: - Private Properties
    
    private var refreshTimer: Timer?
    private let refreshInterval: TimeInterval = 300 // 5 minutes
    
    // MARK: - Initialization
    
    public init(
        guestRepository: GuestRepositoryProtocol,
        logger: Logger = Logger.shared
    ) {
        self.guestRepository = guestRepository
        self.logger = logger
        
        super.init()
        
        setupDataBinding()
        setupPeriodicRefresh()
        
        Task {
            await loadInitialData()
        }
    }
    
    deinit {
        refreshTimer?.invalidate()
    }
    
    // MARK: - Setup Methods
    
    private func setupDataBinding() {
        // Subscribe to repository data changes
        guestRepository.metrics
            .receive(on: DispatchQueue.main)
            .sink { [weak self] metrics in
                self?.metrics = metrics
                Task { @MainActor in
                    await self?.refreshAnalytics()
                }
            }
            .store(in: &cancellables)
        
        guestRepository.entries
            .receive(on: DispatchQueue.main)
            .sink { [weak self] entries in
                self?.entries = entries
                Task { @MainActor in
                    await self?.refreshAnalytics()
                }
            }
            .store(in: &cancellables)
    }
    
    private func setupPeriodicRefresh() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAnalytics(silent: true)
            }
        }
    }
    
    // MARK: - Data Loading
    
    private func loadInitialData() async {
        setLoading(true)
        
        do {
            // Data will be loaded through repository bindings
            await refreshAnalytics()
            logger.info("AnalyticsViewModel initialized successfully")
        } catch {
            setError("Failed to load analytics data: \(error.localizedDescription)")
        }
        
        setLoading(false)
    }
    
    /// Refresh analytics data
    public func refreshAnalytics(silent: Bool = false) async {
        if !silent {
            isRefreshing = true
        }
        
        do {
            let dateRange = selectedFilter.dateRange()
            
            // Calculate analytics
            let newAnalytics = StatisticsCalculator.calculateAnalytics(
                entries: entries,
                metrics: metrics,
                dateRange: DateInterval(start: dateRange.start, end: dateRange.end),
                filter: selectedFilter
            )
            
            analytics = newAnalytics
            
            // Update chart data
            await updateChartData()
            
            // Update detailed metric analytics if a metric is selected
            updateDetailedMetricAnalytics()
            
        } catch {
            if !silent {
                setError("Failed to refresh analytics: \(error.localizedDescription)")
            } else {
                logger.error("Failed to refresh analytics silently: \(error)")
            }
        }
        
        if !silent {
            isRefreshing = false
        }
    }
    
    // MARK: - Chart Data Management
    
    private func updateChartData() async {
        guard let analytics = analytics else {
            lineChartData = []
            barChartData = []
            pieChartData = []
            return
        }
        
        let dateRange = DateInterval(start: analytics.dateRange.start, end: analytics.dateRange.end)
        
        // Update line chart data (for the most active numeric metric)
        if let topMetric = analytics.metricsByActivity.first(where: { $0.supportsNumericAnalysis }) {
            let metric = metrics.first { $0.id == topMetric.id }
            let metricEntries = entries.filter { $0.metricId == topMetric.id }
            
            if let metric = metric {
                lineChartData = ChartDataProcessor.generateLineChartData(
                    entries: metricEntries,
                    metric: metric,
                    dateRange: dateRange,
                    aggregation: getAggregationForFilter()
                )
            }
        } else {
            lineChartData = []
        }
        
        // Update bar chart data (activity by metric)
        barChartData = ChartDataProcessor.generateBarChartData(
            entries: entries,
            metrics: metrics,
            dateRange: dateRange,
            groupBy: .metric
        )
        
        // Update pie chart data (for selected metric or most active categorical metric)
        if let selectedId = selectedMetricId,
           let selectedMetric = metrics.first(where: { $0.id == selectedId }) {
            let metricEntries = entries.filter { $0.metricId == selectedId }
            pieChartData = ChartDataProcessor.generatePieChartData(
                entries: metricEntries,
                metric: selectedMetric,
                dateRange: dateRange,
                categoryBy: .value
            )
        } else if let topCategoricalMetric = analytics.metricsByActivity.first(where: { !$0.supportsNumericAnalysis }),
                  let metric = metrics.first(where: { $0.id == topCategoricalMetric.id }) {
            let metricEntries = entries.filter { $0.metricId == metric.id }
            pieChartData = ChartDataProcessor.generatePieChartData(
                entries: metricEntries,
                metric: metric,
                dateRange: dateRange,
                categoryBy: .value
            )
        } else {
            pieChartData = []
        }
    }
    
    private func updateDetailedMetricAnalytics() {
        guard let selectedId = selectedMetricId,
              let analytics = analytics else {
            detailedMetricAnalytics = nil
            return
        }
        
        detailedMetricAnalytics = analytics.statistics(for: selectedId)
    }
    
    private func getAggregationForFilter() -> DataAggregation {
        switch selectedFilter {
        case .today:
            return .hourly()
        case .week:
            return .daily()
        case .month, .threeMonths:
            return .daily()
        case .all:
            return .weekly()
        }
    }
    
    // MARK: - Metric Selection
    
    /// Select a metric for detailed analysis
    public func selectMetric(_ metricId: String?) {
        selectedMetricId = metricId
    }
    
    /// Get chart data for a specific metric
    public func getMetricChartData(_ metricId: String, chartType: ChartType) -> [ChartDataPoint] {
        guard let metric = metrics.first(where: { $0.id == metricId }),
              let analytics = analytics else {
            return []
        }
        
        let dateRange = analytics.dateRange
        let metricEntries = entries.filter { $0.metricId == metricId }
        
        switch chartType {
        case .line:
            return ChartDataProcessor.generateLineChartData(
                entries: metricEntries,
                metric: metric,
                dateRange: dateRange,
                aggregation: getAggregationForFilter()
            )
        case .bar:
            return ChartDataProcessor.generateBarChartData(
                entries: metricEntries,
                metrics: [metric],
                dateRange: dateRange,
                groupBy: .weekday
            )
        case .pie:
            return ChartDataProcessor.generatePieChartData(
                entries: metricEntries,
                metric: metric,
                dateRange: dateRange,
                categoryBy: .value
            )
        }
    }
    
    // MARK: - Export Functionality
    
    /// Show export options
    public func showExportOptionsSheet() {
        showExportOptions = true
    }
    
    /// Export data to CSV
    public func exportToCSV(scope: DataExporter.ExportScope = .allData) async {
        isExporting = true
        clearError()
        
        do {
            let result = await DataExporter.exportToCSV(
                entries: entries,
                metrics: metrics,
                scope: scope,
                includeHeaders: true
            )
            
            exportResult = result
            
            if result.success {
                logger.info("Successfully exported \(result.recordCount) entries to CSV")
            } else {
                setError("Export failed: \(result.error?.localizedDescription ?? "Unknown error")")
            }
        } catch {
            setError("Export failed: \(error.localizedDescription)")
            exportResult = DataExporter.ExportResult(success: false, fileName: "export.csv", error: error)
        }
        
        isExporting = false
    }
    
    /// Export data to JSON
    public func exportToJSON(scope: DataExporter.ExportScope = .allData) async {
        isExporting = true
        clearError()
        
        do {
            let result = await DataExporter.exportToJSON(
                entries: entries,
                metrics: metrics,
                scope: scope,
                includeMetadata: true
            )
            
            exportResult = result
            
            if result.success {
                logger.info("Successfully exported \(result.recordCount) entries to JSON")
            } else {
                setError("Export failed: \(result.error?.localizedDescription ?? "Unknown error")")
            }
        } catch {
            setError("Export failed: \(error.localizedDescription)")
            exportResult = DataExporter.ExportResult(success: false, fileName: "export.json", error: error)
        }
        
        isExporting = false
    }
    
    /// Export analytics summary
    public func exportAnalyticsSummary(format: DataExporter.ExportFormat = .csv) async {
        guard let analytics = analytics else {
            setError("No analytics data to export")
            return
        }
        
        isExporting = true
        clearError()
        
        do {
            let result = await DataExporter.exportAnalytics(analytics, format: format)
            exportResult = result
            
            if result.success {
                logger.info("Successfully exported analytics summary")
            } else {
                setError("Export failed: \(result.error?.localizedDescription ?? "Unknown error")")
            }
        } catch {
            setError("Export failed: \(error.localizedDescription)")
            exportResult = DataExporter.ExportResult(success: false, fileName: "analytics.csv", error: error)
        }
        
        isExporting = false
    }
    
    // MARK: - Utility Methods
    
    /// Get display string for current date range
    public var dateRangeDisplayString: String {
        guard let analytics = analytics else {
            return selectedFilter.displayName
        }
        
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        
        switch selectedFilter {
        case .today:
            return "Today"
        case .week, .month, .threeMonths:
            return "\(formatter.string(from: analytics.dateRange.start)) - \(formatter.string(from: analytics.dateRange.end))"
        case .all:
            return "All Time"
        }
    }
    
    /// Get color for engagement level
    public func colorForEngagementLevel(_ level: String) -> Color {
        switch level {
        case "Excellent":
            return .green
        case "Good":
            return Color.green.opacity(0.8)
        case "Moderate":
            return .orange
        case "Light":
            return Color.orange.opacity(0.8)
        default:
            return .gray
        }
    }
    
    /// Get icon for trend direction
    public func iconForTrend(_ direction: TrendDirection) -> String {
        return direction.iconName
    }
    
    /// Get color for trend direction
    public func colorForTrend(_ direction: TrendDirection) -> Color {
        switch direction {
        case .increasing:
            return .green
        case .decreasing:
            return .red
        case .stable:
            return .blue
        case .insufficient_data:
            return .gray
        }
    }
    
    /// Check if analytics has data
    public var hasData: Bool {
        return analytics?.hasData == true
    }
    
    /// Get summary statistics for dashboard cards
    public var dashboardSummary: DashboardSummary? {
        guard let analytics = analytics else { return nil }
        
        return DashboardSummary(
            totalEntries: analytics.totalEntries,
            activeMetrics: analytics.activeMetrics,
            currentStreak: analytics.overallCurrentStreak,
            averagePerDay: analytics.averageEntriesPerDay,
            engagementLevel: analytics.engagementLevel,
            engagementColor: analytics.engagementColor
        )
    }
    
    /// Get top metrics for quick insights
    public var topMetrics: [MetricStatistics] {
        return analytics?.metricsByActivity.prefix(3).compactMap { $0 } ?? []
    }
    
    /// Force refresh analytics (for pull-to-refresh)
    public func forceRefresh() async {
        await refreshAnalytics(silent: false)
    }
}

// MARK: - Supporting Types

/// Chart type enumeration
public enum ChartType {
    case line
    case bar
    case pie
}

/// Dashboard summary data
public struct DashboardSummary {
    public let totalEntries: Int
    public let activeMetrics: Int
    public let currentStreak: Int
    public let averagePerDay: Double
    public let engagementLevel: String
    public let engagementColor: String
    
    /// Display string for average per day
    public var averagePerDayDisplay: String {
        return String(format: "%.1f", averagePerDay)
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
}