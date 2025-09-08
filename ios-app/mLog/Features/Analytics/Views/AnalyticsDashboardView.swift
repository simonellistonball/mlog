//
//  AnalyticsDashboardView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Main analytics dashboard view displaying comprehensive data insights
public struct AnalyticsDashboardView: View {
    
    // MARK: - Dependencies
    
    @StateObject private var viewModel: AnalyticsViewModel
    
    // MARK: - UI State
    
    @State private var selectedTab: DashboardTab = .overview
    @State private var showingExportSheet = false
    @State private var showingFilterSheet = false
    
    // MARK: - Initialization
    
    public init(guestRepository: GuestRepositoryProtocol) {
        self._viewModel = StateObject(wrappedValue: AnalyticsViewModel(guestRepository: guestRepository))
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Tab selector
                tabSelector
                
                // Content based on selected tab
                TabView(selection: $selectedTab) {
                    overviewTab
                        .tag(DashboardTab.overview)
                    
                    chartsTab
                        .tag(DashboardTab.charts)
                    
                    metricsTab
                        .tag(DashboardTab.metrics)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            .navigationTitle("Analytics")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    toolbarMenu
                }
            }
            .refreshable {
                await viewModel.forceRefresh()
            }
            .sheet(isPresented: $showingExportSheet) {
                exportOptionsSheet
            }
            .sheet(isPresented: $showingFilterSheet) {
                filterSheet
            }
            .alert("Export Error", isPresented: .constant(viewModel.exportResult?.success == false)) {
                Button("OK") {
                    viewModel.exportResult = nil
                }
            } message: {
                Text(viewModel.exportResult?.error?.localizedDescription ?? "Unknown export error")
            }
        }
        .onAppear {
            Task {
                await viewModel.refreshAnalytics()
            }
        }
    }
    
    // MARK: - Tab Selector
    
    @ViewBuilder
    private var tabSelector: some View {
        HStack {
            ForEach(DashboardTab.allCases, id: \.self) { tab in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = tab
                    }
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: tab.iconName)
                            .font(.title2)
                        
                        Text(tab.title)
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(selectedTab == tab ? .blue : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .background(Color.secondary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }
    
    // MARK: - Overview Tab
    
    @ViewBuilder
    private var overviewTab: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                // Date range and filter info
                dateRangeSection
                
                // Summary cards
                summaryCardsSection
                
                // Quick insights
                quickInsightsSection
                
                // Top metrics
                topMetricsSection
            }
            .padding()
        }
        .refreshable {
            await viewModel.forceRefresh()
        }
    }
    
    // MARK: - Charts Tab
    
    @ViewBuilder
    private var chartsTab: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                // Line chart section
                if !viewModel.lineChartData.isEmpty {
                    chartSection(
                        title: "Trend Analysis",
                        subtitle: "Activity over time",
                        chart: AnyView(
                            LineChartView(
                                dataPoints: viewModel.lineChartData,
                                height: 200,
                                fillArea: true,
                                colorScheme: .blue
                            )
                        )
                    )
                }
                
                // Bar chart section
                if !viewModel.barChartData.isEmpty {
                    chartSection(
                        title: "Activity Comparison",
                        subtitle: "Entries by metric",
                        chart: AnyView(
                            BarChartView(
                                dataPoints: viewModel.barChartData,
                                height: 200,
                                colorScheme: .green,
                                multiColor: true
                            )
                        )
                    )
                }
                
                // Pie chart section
                if !viewModel.pieChartData.isEmpty {
                    chartSection(
                        title: "Distribution Analysis",
                        subtitle: "Value breakdown",
                        chart: AnyView(
                            PieChartView(
                                dataPoints: viewModel.pieChartData,
                                size: 180,
                                showLegend: true
                            )
                        )
                    )
                }
                
                // Empty state for charts
                if viewModel.lineChartData.isEmpty && viewModel.barChartData.isEmpty && viewModel.pieChartData.isEmpty {
                    EmptyAnalyticsStateView(
                        icon: "chart.xyaxis.line",
                        title: "No Chart Data",
                        message: "Start logging entries to see visual analytics",
                        actionTitle: nil,
                        action: nil
                    )
                    .frame(minHeight: 300)
                }
            }
            .padding()
        }
    }
    
    // MARK: - Metrics Tab
    
    @ViewBuilder
    private var metricsTab: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                if let analytics = viewModel.analytics, analytics.hasData {
                    ForEach(analytics.metricStatistics.filter { $0.hasData }, id: \.id) { metricStats in
                        metricStatisticsCard(metricStats)
                            .onTapGesture {
                                viewModel.selectMetric(metricStats.id)
                            }
                    }
                } else {
                    EmptyAnalyticsStateView(
                        icon: "chart.bar",
                        title: "No Metrics Data",
                        message: "Create metrics and log entries to see detailed statistics",
                        actionTitle: nil,
                        action: nil
                    )
                    .frame(minHeight: 300)
                }
            }
            .padding()
        }
    }
    
    // MARK: - Date Range Section
    
    @ViewBuilder
    private var dateRangeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Analytics Period")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(viewModel.dateRangeDisplayString)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button("Change") {
                    showingFilterSheet = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            
            if viewModel.isRefreshing {
                ProgressView("Updating analytics...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    // MARK: - Summary Cards Section
    
    @ViewBuilder
    private var summaryCardsSection: some View {
        if let summary = viewModel.dashboardSummary {
            VStack(alignment: .leading, spacing: 12) {
                Text("Summary")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    StatisticCardView.entryCount(
                        summary.totalEntries,
                        period: "total entries",
                        colorTheme: .blue
                    )
                    
                    StatisticCardView(
                        value: "\(summary.activeMetrics)",
                        title: "Active Metrics",
                        subtitle: "being tracked",
                        iconName: "chart.bar.fill",
                        colorTheme: .green
                    )
                    
                    StatisticCardView.streak(
                        summary.currentStreak,
                        isActive: true,
                        colorTheme: .orange
                    )
                    
                    StatisticCardView(
                        value: summary.averagePerDayDisplay,
                        title: "Daily Average",
                        subtitle: "entries per day",
                        iconName: "calendar",
                        colorTheme: .purple
                    )
                }
            }
        }
    }
    
    // MARK: - Quick Insights Section
    
    @ViewBuilder
    private var quickInsightsSection: some View {
        if let analytics = viewModel.analytics, analytics.hasData {
            VStack(alignment: .leading, spacing: 12) {
                Text("Quick Insights")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                VStack(spacing: 8) {
                    insightRow(
                        icon: "figure.run",
                        title: "Engagement Level",
                        value: analytics.engagementLevel,
                        color: viewModel.colorForEngagementLevel(analytics.engagementLevel)
                    )
                    
                    if let mostActive = analytics.mostActiveWeekday {
                        insightRow(
                            icon: "calendar",
                            title: "Most Active Day",
                            value: mostActive,
                            color: .blue
                        )
                    }
                    
                    let productiveHour = analytics.mostProductiveHourDisplay
                    if !productiveHour.isEmpty {
                        insightRow(
                            icon: "clock",
                            title: "Most Productive Hour",
                            value: productiveHour,
                            color: .green
                        )
                    }
                    
                    insightRow(
                        icon: "chart.line.uptrend.xyaxis",
                        title: "Unique Days Tracked",
                        value: "\(analytics.uniqueDaysWithEntries) days",
                        color: .orange
                    )
                }
                .padding()
                .background(Color.secondary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
    
    // MARK: - Top Metrics Section
    
    @ViewBuilder
    private var topMetricsSection: some View {
        if !viewModel.topMetrics.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Top Metrics")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    NavigationLink("View All") {
                        // Navigate to full metrics view
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(viewModel.topMetrics.prefix(3), id: \.id) { metric in
                        topMetricCard(metric)
                            .onTapGesture {
                                viewModel.selectMetric(metric.id)
                                selectedTab = .metrics
                            }
                    }
                }
            }
        }
    }
    
    // MARK: - Helper Views
    
    @ViewBuilder
    private func chartSection(title: String, subtitle: String, chart: AnyView) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            chart
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    @ViewBuilder
    private func insightRow(icon: String, title: String, value: String, color: Color) -> some View {
        HStack {
            Image(systemName: icon)
                .font(.callout)
                .foregroundColor(color)
                .frame(width: 20)
            
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(color)
        }
    }
    
    @ViewBuilder
    private func topMetricCard(_ metric: MetricStatistics) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(metric.metricName)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
                .lineLimit(1)
            
            Text("\(metric.totalEntries) entries")
                .font(.caption)
                .foregroundColor(.secondary)
            
            if metric.supportsNumericAnalysis, let average = metric.averageValue {
                HStack {
                    Text("Avg:")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    Text(metric.averageValueDisplay)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    @ViewBuilder
    private func metricStatisticsCard(_ metric: MetricStatistics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.metricName)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(metric.metricType.displayName)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Trend indicator
                HStack(spacing: 4) {
                    Image(systemName: viewModel.iconForTrend(metric.trendDirection))
                        .font(.caption)
                        .foregroundColor(viewModel.colorForTrend(metric.trendDirection))
                    
                    Text(metric.trendDirection.displayName)
                        .font(.caption2)
                        .foregroundColor(viewModel.colorForTrend(metric.trendDirection))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(viewModel.colorForTrend(metric.trendDirection).opacity(0.1))
                )
            }
            
            // Statistics grid
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                StatisticCardView(
                    value: "\(metric.totalEntries)",
                    title: "Entries",
                    colorTheme: .minimal,
                    size: .small
                )
                
                if metric.supportsNumericAnalysis {
                    StatisticCardView(
                        value: metric.averageValueDisplay,
                        title: "Average",
                        colorTheme: .minimal,
                        size: .small
                    )
                }
                
                StatisticCardView(
                    value: metric.streakInfo.currentStreakDisplay,
                    title: "Streak",
                    colorTheme: .minimal,
                    size: .small
                )
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    // MARK: - Toolbar Menu
    
    @ViewBuilder
    private var toolbarMenu: some View {
        Menu {
            Button(action: {
                Task { await viewModel.forceRefresh() }
            }) {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            
            Button(action: {
                showingExportSheet = true
            }) {
                Label("Export Data", systemImage: "square.and.arrow.up")
            }
            
            Button(action: {
                showingFilterSheet = true
            }) {
                Label("Change Date Range", systemImage: "calendar")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .disabled(viewModel.isLoading)
    }
    
    // MARK: - Export Options Sheet
    
    @ViewBuilder
    private var exportOptionsSheet: some View {
        NavigationView {
            ExportOptionsView(viewModel: viewModel)
                .navigationTitle("Export Data")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            showingExportSheet = false
                        }
                    }
                }
        }
    }
    
    // MARK: - Filter Sheet
    
    @ViewBuilder
    private var filterSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Select Date Range")
                    .font(.headline)
                    .padding(.horizontal)
                
                ForEach(DateRangeFilter.allCases, id: \.self) { filter in
                    Button(action: {
                        viewModel.selectedFilter = filter
                        showingFilterSheet = false
                    }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(filter.displayName)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                                
                                Text(getFilterDescription(filter))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            if viewModel.selectedFilter == filter {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                        .padding()
                        .background(Color.secondary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal)
                }
                
                Spacer()
            }
            .navigationTitle("Date Range")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        showingFilterSheet = false
                    }
                }
            }
        }
    }
    
    private func getFilterDescription(_ filter: DateRangeFilter) -> String {
        let dateRange = filter.dateRange()
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        
        switch filter {
        case .today:
            return "Today only"
        case .week:
            return "Last 7 days"
        case .month:
            return "Last 30 days"
        case .threeMonths:
            return "Last 3 months"
        case .all:
            return "All available data"
        }
    }
}

// MARK: - Dashboard Tab

/// Available tabs in the analytics dashboard
private enum DashboardTab: CaseIterable {
    case overview
    case charts
    case metrics
    
    var title: String {
        switch self {
        case .overview: return "Overview"
        case .charts: return "Charts"
        case .metrics: return "Metrics"
        }
    }
    
    var iconName: String {
        switch self {
        case .overview: return "chart.pie"
        case .charts: return "chart.xyaxis.line"
        case .metrics: return "list.bullet"
        }
    }
}

// MARK: - Preview

private struct MockGuestRepository: GuestRepositoryProtocol {
        func initializeSession() async throws -> GuestSession { GuestSession() }
        func getCurrentSession() async throws -> GuestSession? { nil }
        func extendSession(_ session: GuestSession) async throws -> GuestSession { session }
        func endCurrentSession() async throws { }
        
        var currentSession: AnyPublisher<GuestSession?, Never> { Just(nil).eraseToAnyPublisher() }
        var metrics: AnyPublisher<[GuestMetric], Never> { Just([]).eraseToAnyPublisher() }
        var entries: AnyPublisher<[GuestEntry], Never> { Just([]).eraseToAnyPublisher() }
        var sessionStatus: AnyPublisher<SessionStatus, Never> { Just(.none).eraseToAnyPublisher() }
        
        func createMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
        func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
        func deleteMetric(_ metricId: String) async throws { }
        func getMetric(id: String) async throws -> GuestMetric? { nil }
        func getMetrics(includeInactive: Bool) async throws -> [GuestMetric] { [] }
        func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric] { [] }
        func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] { metrics }
        
        func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry { entry }
        func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry { entry }
        func deleteEntry(_ entryId: String) async throws { }
        func getEntry(id: String) async throws -> GuestEntry? { nil }
        func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
        func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
        func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry] { [] }
        func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry] { entries }
        func deleteEntries(_ entryIds: [String]) async throws { }
        
        func exportGuestData() async throws -> GuestDataExport { GuestDataExport(session: GuestSession(), metrics: [], entries: []) }
        func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws { }
        func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int { 0 }
        func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? { nil }
        func getLatestEntries() async throws -> [String: GuestEntry] { [:] }
        func cleanupExpiredData() async throws -> Int { 0 }
        func getStorageUsage() async throws -> StorageUsage { StorageUsage(totalSize: 0, sessionSize: 0, metricsSize: 0, entriesSize: 0, sessionCount: 0, metricsCount: 0, entriesCount: 0, databaseFileSize: 0) }
        func optimizeStorage() async throws { }
}

#Preview {
    AnalyticsDashboardView(guestRepository: MockGuestRepository())
}