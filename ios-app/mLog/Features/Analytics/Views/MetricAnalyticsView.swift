//
//  MetricAnalyticsView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// View for displaying detailed analytics for a specific metric
public struct MetricAnalyticsView: View {
    
    // MARK: - Properties
    
    /// The metric to analyze
    let metric: GuestMetric
    
    /// Analytics view model
    @ObservedObject var viewModel: AnalyticsViewModel
    
    // MARK: - UI State
    
    @State private var selectedChartType: ChartType = .line
    @State private var selectedTimeframe: DateRangeFilter = .week
    @State private var showingExportSheet = false
    @State private var showingEntryHistory = false
    
    // MARK: - Environment
    
    @Environment(\.presentationMode) var presentationMode
    
    // MARK: - Body
    
    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                // Header section with metric info
                headerSection
                
                // Statistics cards
                statisticsSection
                
                // Chart section
                chartSection
                
                // Insights section
                insightsSection
                
                // Recent entries preview
                recentEntriesSection
            }
            .padding()
        }
        .navigationTitle(metric.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                toolbarMenu
            }
        }
        .sheet(isPresented: $showingExportSheet) {
            exportSheet
        }
        .sheet(isPresented: $showingEntryHistory) {
            entryHistorySheet
        }
        .onAppear {
            viewModel.selectMetric(metric.id)
        }
        .refreshable {
            await viewModel.forceRefresh()
        }
    }
    
    // MARK: - Header Section
    
    @ViewBuilder
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Metric info
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        if let iconName = metric.iconName {
                            Image(systemName: iconName)
                                .font(.title2)
                                .foregroundColor(colorForMetric)
                        }
                        
                        Text(metric.name)
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                    
                    Text(metric.type.displayName)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    if let description = metric.description {
                        Text(description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(3)
                    }
                }
                
                Spacer()
                
                // Metric status
                metricStatusBadge
            }
            
            // Time frame selector
            timeframeSelector
        }
        .padding()
        .background(Color.secondary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    // MARK: - Statistics Section
    
    @ViewBuilder
    private var statisticsSection: some View {
        if let metricStats = viewModel.detailedMetricAnalytics {
            VStack(alignment: .leading, spacing: 12) {
                Text("Statistics")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                if metricStats.hasData {
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 12) {
                        StatisticCardView(
                            value: "\(metricStats.totalEntries)",
                            title: "Total Entries",
                            subtitle: viewModel.selectedFilter.displayName.lowercased(),
                            iconName: "list.number",
                            colorTheme: .blue,
                            size: .small
                        )
                        
                        if metricStats.supportsNumericAnalysis, let average = metricStats.averageValue {
                            StatisticCardView(
                                value: metricStats.averageValueDisplay,
                                title: "Average",
                                iconName: "chart.line.uptrend.xyaxis",
                                colorTheme: .green,
                                size: .small
                            )
                        }
                        
                        StatisticCardView.streak(
                            metricStats.streakInfo.currentStreak,
                            isActive: metricStats.streakInfo.isActive,
                            colorTheme: .orange
                        )
                        
                        if metricStats.supportsNumericAnalysis {
                            if let minimum = metricStats.minimumValue {
                                StatisticCardView(
                                    value: String(format: "%.1f", minimum),
                                    title: "Minimum",
                                    iconName: "arrow.down",
                                    colorTheme: .minimal,
                                    size: .small
                                )
                            }
                            
                            if let maximum = metricStats.maximumValue {
                                StatisticCardView(
                                    value: String(format: "%.1f", maximum),
                                    title: "Maximum",
                                    iconName: "arrow.up",
                                    colorTheme: .minimal,
                                    size: .small
                                )
                            }
                            
                            if let total = metricStats.totalValue {
                                StatisticCardView(
                                    value: metricStats.totalValueDisplay,
                                    title: "Total",
                                    iconName: "sum",
                                    colorTheme: .minimal,
                                    size: .small
                                )
                            }
                        }
                    }
                } else {
                    EmptyAnalyticsStateView.noEntries(
                        title: "No Entries for \(metric.name)",
                        message: "Start logging entries for this metric to see statistics",
                        actionTitle: "Log Entry",
                        action: {
                            // Navigate to logging for this metric
                        }
                    )
                    .frame(height: 150)
                }
            }
        }
    }
    
    // MARK: - Chart Section
    
    @ViewBuilder
    private var chartSection: some View {
        if let metricStats = viewModel.detailedMetricAnalytics, metricStats.hasData {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Visualization")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    chartTypeSelector
                }
                
                // Chart content
                let chartData = viewModel.getMetricChartData(metric.id, chartType: selectedChartType)
                
                if !chartData.isEmpty {
                    switch selectedChartType {
                    case .line:
                        LineChartView(
                            dataPoints: chartData,
                            title: "",
                            height: 200,
                            fillArea: true,
                            colorScheme: ChartColorScheme.custom(colorForMetric)
                        )
                        
                    case .bar:
                        BarChartView(
                            dataPoints: chartData,
                            title: "",
                            height: 200,
                            colorScheme: ChartColorScheme.custom(colorForMetric)
                        )
                        
                    case .pie:
                        if metric.type == .boolean || metric.type == .scale {
                            PieChartView(
                                dataPoints: chartData,
                                title: "",
                                size: 180,
                                showLegend: true
                            )
                        } else {
                            Text("Pie chart not available for this metric type")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .frame(height: 180)
                        }
                    }
                } else {
                    EmptyAnalyticsStateView.noCharts(
                        title: "Insufficient Data",
                        message: "More entries needed to generate charts"
                    )
                    .frame(height: 200)
                }
            }
        }
    }
    
    // MARK: - Insights Section
    
    @ViewBuilder
    private var insightsSection: some View {
        if let metricStats = viewModel.detailedMetricAnalytics, metricStats.hasData {
            VStack(alignment: .leading, spacing: 12) {
                Text("Insights")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                VStack(spacing: 8) {
                    // Trend insight
                    insightRow(
                        icon: viewModel.iconForTrend(metricStats.trendDirection),
                        title: "Trend",
                        value: metricStats.trendDirection.displayName,
                        color: viewModel.colorForTrend(metricStats.trendDirection)
                    )
                    
                    // Frequency insight
                    insightRow(
                        icon: "calendar",
                        title: "Entry Frequency",
                        value: String(format: "%.1f per day", metricStats.entriesPerDay),
                        color: .blue
                    )
                    
                    // Streak insight
                    if metricStats.streakInfo.currentStreak > 0 {
                        insightRow(
                            icon: metricStats.streakInfo.isActive ? "flame.fill" : "flame",
                            title: "Current Streak",
                            value: metricStats.streakInfo.currentStreakDisplay,
                            color: metricStats.streakInfo.isActive ? .orange : .secondary
                        )
                    }
                    
                    // Longest streak insight
                    if metricStats.streakInfo.longestStreak > 0 {
                        insightRow(
                            icon: "trophy",
                            title: "Longest Streak",
                            value: metricStats.streakInfo.longestStreakDisplay,
                            color: .yellow
                        )
                    }
                    
                    // Most common value (for discrete metrics)
                    if metricStats.mostCommonValue != nil && metricStats.mostCommonValueCount > 0 {
                        let displayValue = metric.configuration.displayString(for: metricStats.mostCommonValue!)
                        let frequency = String(format: "%.0f%%", metricStats.mostCommonValueFrequency)
                        
                        insightRow(
                            icon: "star",
                            title: "Most Common",
                            value: "\(displayValue) (\(frequency))",
                            color: .purple
                        )
                    }
                    
                    // Latest entry
                    if let latestDate = metricStats.latestEntryDate {
                        let formatter = RelativeDateTimeFormatter()
                        let relativeTime = formatter.localizedString(for: latestDate, relativeTo: Date())
                        
                        insightRow(
                            icon: "clock",
                            title: "Last Entry",
                            value: relativeTime,
                            color: .secondary
                        )
                    }
                }
                .padding()
                .background(Color.secondary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
    
    // MARK: - Recent Entries Section
    
    @ViewBuilder
    private var recentEntriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Entries")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button("View All") {
                    showingEntryHistory = true
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }
            
            // Recent entries preview (last 3-5 entries)
            recentEntriesPreview
        }
    }
    
    @ViewBuilder
    private var recentEntriesPreview: some View {
        let metricEntries = viewModel.entries
            .filter { $0.metricId == metric.id }
            .sorted { $0.recordedAt > $1.recordedAt }
            .prefix(5)
        
        if !metricEntries.isEmpty {
            VStack(spacing: 8) {
                ForEach(Array(metricEntries), id: \.id) { entry in
                    entryRow(entry)
                }
            }
        } else {
            EmptyAnalyticsStateView.noEntries(
                title: "No Entries Yet",
                message: "Log your first entry for this metric",
                actionTitle: "Log Entry"
            ) {
                // Navigate to logging
            }
            .frame(height: 100)
        }
    }
    
    // MARK: - Helper Views
    
    @ViewBuilder
    private var metricStatusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(metric.isActive ? Color.green : Color.gray)
                .frame(width: 6, height: 6)
            
            Text(metric.isActive ? "Active" : "Inactive")
                .font(.caption2)
                .foregroundColor(metric.isActive ? .green : .gray)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.secondary.opacity(0.1))
        )
    }
    
    @ViewBuilder
    private var timeframeSelector: some View {
        HStack {
            Text("Timeframe:")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Picker("Timeframe", selection: $selectedTimeframe) {
                ForEach(DateRangeFilter.allCases, id: \.self) { filter in
                    Text(filter.displayName).tag(filter)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: selectedTimeframe) { newValue in
                viewModel.selectedFilter = newValue
            }
        }
    }
    
    @ViewBuilder
    private var chartTypeSelector: some View {
        HStack(spacing: 0) {
            ForEach([ChartType.line, ChartType.bar, ChartType.pie], id: \.self) { type in
                Button(action: {
                    selectedChartType = type
                }) {
                    Image(systemName: iconForChartType(type))
                        .font(.caption)
                        .foregroundColor(selectedChartType == type ? .white : .secondary)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(selectedChartType == type ? colorForMetric : Color.clear)
                        )
                }
                .buttonStyle(PlainButtonStyle())
                
                if type != ChartType.pie {
                    Divider()
                        .frame(height: 20)
                }
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.1))
        )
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
    private func entryRow(_ entry: GuestEntry) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.displayString(using: metric))
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Text(entry.timeDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if entry.hasNotes {
                Image(systemName: "note.text")
                    .font(.caption)
                    .foregroundColor(.blue)
            }
            
            if entry.hasLocation {
                Image(systemName: "location")
                    .font(.caption)
                    .foregroundColor(.green)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.05))
        )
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
                showingEntryHistory = true
            }) {
                Label("Entry History", systemImage: "clock")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
    }
    
    // MARK: - Sheets
    
    @ViewBuilder
    private var exportSheet: some View {
        NavigationView {
            ExportOptionsView(viewModel: viewModel)
                .navigationTitle("Export \(metric.name)")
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
    
    @ViewBuilder
    private var entryHistorySheet: some View {
        NavigationView {
            EntryHistoryView(
                entries: viewModel.entries.filter { $0.metricId == metric.id },
                metric: metric
            )
            .navigationTitle("\(metric.name) History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        showingEntryHistory = false
                    }
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private var colorForMetric: Color {
        if let colorHex = metric.colorHex {
            return Color(hex: colorHex)
        } else {
            return .blue
        }
    }
    
    private func iconForChartType(_ type: ChartType) -> String {
        switch type {
        case .line:
            return "chart.xyaxis.line"
        case .bar:
            return "chart.bar"
        case .pie:
            return "chart.pie"
        }
    }
}


// MARK: - Preview

#Preview {
    NavigationView {
        MetricAnalyticsView(
            metric: GuestMetric(
                name: "Mood",
                description: "How are you feeling today?",
                type: .scale,
                colorHex: "#FF6B6B",
                iconName: "face.smiling"
            ),
            viewModel: AnalyticsViewModel(
                guestRepository: MockGuestRepository()
            )
        )
    }
}

// Mock for preview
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