//
//  MetricDetailView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// View for displaying detailed metric information and analytics
public struct MetricDetailView: View {
    
    // MARK: - Properties
    
    private let metric: GuestMetric
    @ObservedObject private var viewModel: MetricsViewModel
    
    // UI State
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    @State private var selectedTimeRange: TimeRange = .week
    
    // MARK: - Time Range Options
    
    public enum TimeRange: String, CaseIterable {
        case week = "7 Days"
        case month = "30 Days"
        case all = "All Time"
        
        var days: Int? {
            switch self {
            case .week: return 7
            case .month: return 30
            case .all: return nil
            }
        }
        
        var displayName: String {
            return rawValue
        }
    }
    
    // MARK: - Initialization
    
    public init(metric: GuestMetric, viewModel: MetricsViewModel) {
        self.metric = metric
        self.viewModel = viewModel
    }
    
    // MARK: - Body
    
    public var body: some View {
        ZStack {
            Colors.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    // Header Section
                    headerSection
                    
                    // Statistics Section
                    statisticsSection
                    
                    // Configuration Section
                    configurationSection
                    
                    // Analytics Section (if supported)
                    if metric.supportsAnalysis {
                        analyticsSection
                    }
                    
                    // Recent Entries Section
                    recentEntriesSection
                    
                    // Actions Section
                    actionsSection
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.lg)
            }
        }
        .navigationTitle(metric.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") {
                        showingEditSheet = true
                    }
                    
                    Button(metric.isActive ? "Deactivate" : "Activate", 
                           systemImage: metric.isActive ? "pause" : "play") {
                        Task {
                            await viewModel.toggleMetricActive(metric.id)
                        }
                    }
                    
                    Divider()
                    
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        showingDeleteAlert = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundColor(Colors.primary)
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            MetricEditView(
                metric: metric,
                onCancel: {
                    showingEditSheet = false
                },
                onSave: { updatedMetric in
                    Task {
                        await viewModel.updateMetric(updatedMetric)
                        showingEditSheet = false
                    }
                }
            )
        }
        .alert("Delete Metric", isPresented: $showingDeleteAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                Task {
                    await viewModel.deleteMetric(metric.id)
                    // Navigation back would be handled by the parent view
                }
            }
        } message: {
            Text("Are you sure you want to delete '\(metric.name)'? This action cannot be undone and all associated data will be lost.")
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        MLCard {
            VStack(spacing: Spacing.md) {
                // Main Info
                HStack(spacing: Spacing.md) {
                    // Icon
                    Image(systemName: metric.displayIcon)
                        .font(.system(size: 40))
                        .foregroundColor(metric.colorHex.map { Color(hex: $0) } ?? Colors.primary)
                        .frame(width: 60, height: 60)
                        .background(Colors.surfaceSecondary)
                        .cornerRadius(Spacing.radiusLG)
                    
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(metric.name)
                            .font(Typography.title2(.bold))
                            .foregroundColor(Colors.textPrimary)
                            .lineLimit(2)
                        
                        HStack(spacing: Spacing.sm) {
                            Text(metric.type.displayName)
                                .font(Typography.body(.medium))
                                .foregroundColor(Colors.textSecondary)
                            
                            if !metric.isActive {
                                Text("• Inactive")
                                    .font(Typography.body(.medium))
                                    .foregroundColor(Colors.warning)
                            }
                        }
                    }
                    
                    Spacer()
                }
                
                // Description
                if let description = metric.description, !description.isEmpty {
                    HStack {
                        Text(description)
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                            .multilineTextAlignment(.leading)
                        
                        Spacer()
                    }
                }
                
                // Quick Stats
                quickStatsView
            }
            .padding(Spacing.md)
        }
    }
    
    private var quickStatsView: some View {
        HStack(spacing: Spacing.lg) {
            quickStatItem(
                title: "Entries",
                value: "0", // This would be populated from actual data
                icon: "list.bullet"
            )
            
            Divider()
                .frame(height: 30)
            
            quickStatItem(
                title: "Days Tracked",
                value: "0", // This would be populated from actual data
                icon: "calendar"
            )
            
            if metric.supportsAnalysis {
                Divider()
                    .frame(height: 30)
                
                quickStatItem(
                    title: "Average",
                    value: "--", // This would be calculated from actual data
                    icon: "function"
                )
            }
        }
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.md)
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
    }
    
    private func quickStatItem(title: String, value: String, icon: String) -> some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .foregroundColor(Colors.primary)
                .font(.title3)
            
            Text(value)
                .font(Typography.headline(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Text(title)
                .font(Typography.caption2(.medium))
                .foregroundColor(Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Statistics Section
    
    private var statisticsSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "Statistics",
                    icon: "chart.bar"
                )
                
                // Time Range Selector
                timeRangePicker
                
                // Stats Grid
                statsGrid
            }
            .padding(Spacing.md)
        }
    }
    
    private var timeRangePicker: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(TimeRange.allCases, id: \.self) { range in
                Button {
                    selectedTimeRange = range
                } label: {
                    Text(range.displayName)
                        .font(Typography.footnote(.medium))
                        .foregroundColor(selectedTimeRange == range ? Colors.onPrimary : Colors.textPrimary)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, Spacing.sm)
                        .background(
                            selectedTimeRange == range ? Colors.primary : Colors.surfaceSecondary
                        )
                        .cornerRadius(Spacing.radiusSM)
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            Spacer()
        }
    }
    
    private var statsGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: Spacing.md) {
            statCard("Total Entries", value: "0", icon: "list.bullet")
            statCard("Days with Entries", value: "0", icon: "calendar.badge.checkmark")
            
            if metric.supportsAnalysis {
                statCard("Average", value: "--", icon: "function")
                statCard("Trend", value: "Stable", icon: "chart.line.uptrend.xyaxis")
            }
            
            if metric.type == .numeric || metric.type == .duration {
                statCard("Total", value: "--", icon: "sum")
                statCard("Best Day", value: "--", icon: "star")
            }
        }
    }
    
    private func statCard(_ title: String, value: String, icon: String) -> some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: icon)
                .foregroundColor(Colors.primary)
                .font(.title3)
            
            Text(value)
                .font(Typography.title3(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Text(title)
                .font(Typography.caption2(.medium))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.md)
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
    }
    
    // MARK: - Configuration Section
    
    private var configurationSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "Configuration",
                    icon: metric.type.iconName
                )
                
                configurationDetails
            }
            .padding(Spacing.md)
        }
    }
    
    @ViewBuilder
    private var configurationDetails: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            configRow("Type", value: metric.type.displayName)
            configRow("Created", value: metric.createdAt.formatted(.dateTime.day().month().year()))
            configRow("Last Updated", value: metric.updatedAt.formatted(.dateTime.day().month().year()))
            
            switch metric.type {
            case .numeric:
                if let config = metric.configuration as? NumericConfiguration {
                    if !config.unit.isEmpty {
                        configRow("Unit", value: config.unit)
                    }
                    
                    if config.minimumValue != nil || config.maximumValue != nil {
                        configRow("Range", value: rangeString(min: config.minimumValue, max: config.maximumValue))
                    }
                    
                    configRow("Decimals", value: config.allowsDecimals ? "Allowed (\(config.decimalPlaces) places)" : "Not allowed")
                }
                
            case .scale:
                if let config = metric.configuration as? ScaleConfiguration {
                    configRow("Scale Range", value: "\(config.minimumValue) - \(config.maximumValue)")
                    configRow("Custom Labels", value: config.labels != nil ? "Yes" : "No")
                    configRow("Show Numbers", value: config.showNumericValues ? "Yes" : "No")
                }
                
            case .boolean:
                if let config = metric.configuration as? BooleanConfiguration {
                    configRow("True Label", value: config.trueLabel)
                    configRow("False Label", value: config.falseLabel)
                }
                
            case .text:
                if let config = metric.configuration as? TextConfiguration {
                    configRow("Max Length", value: config.maxLength == 0 ? "Unlimited" : "\(config.maxLength) characters")
                    configRow("Multiline", value: config.allowsMultiline ? "Allowed" : "Single line")
                }
                
            case .duration:
                if let config = metric.configuration as? DurationConfiguration {
                    configRow("Unit", value: config.unit.displayName)
                    
                    if config.minimumDuration != nil || config.maximumDuration != nil {
                        configRow("Range", value: durationRangeString(config))
                    }
                }
                
            case .photo:
                if let config = metric.configuration as? PhotoConfiguration {
                    configRow("Max Photos", value: "\(config.maxPhotos)")
                    configRow("Annotations", value: config.allowsAnnotations ? "Allowed" : "Not allowed")
                }
            }
        }
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.md)
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
    }
    
    private func configRow(_ label: String, value: String) -> some View {
        HStack {
            Text("\(label):")
                .font(Typography.body(.medium))
                .foregroundColor(Colors.textSecondary)
            
            Spacer()
            
            Text(value)
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
    
    // MARK: - Analytics Section
    
    @ViewBuilder
    private var analyticsSection: some View {
        if metric.supportsAnalysis {
            MLCard {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    SectionHeader(
                        title: "Analytics",
                        icon: "chart.line.uptrend.xyaxis"
                    )
                    
                    // Placeholder for chart
                    VStack(spacing: Spacing.md) {
                        Rectangle()
                            .fill(Colors.surfaceSecondary)
                            .frame(height: 200)
                            .cornerRadius(Spacing.radiusMD)
                            .overlay(
                                VStack(spacing: Spacing.sm) {
                                    Image(systemName: "chart.line.uptrend.xyaxis")
                                        .font(.largeTitle)
                                        .foregroundColor(Colors.textTertiary)
                                    
                                    Text("Chart visualization would appear here")
                                        .font(Typography.body(.regular))
                                        .foregroundColor(Colors.textTertiary)
                                        .multilineTextAlignment(.center)
                                    
                                    Text("Start logging entries to see trends and patterns")
                                        .font(Typography.caption2(.regular))
                                        .foregroundColor(Colors.textTertiary)
                                        .multilineTextAlignment(.center)
                                }
                                .padding(.horizontal, Spacing.xl)
                            )
                    }
                }
                .padding(Spacing.md)
            }
        }
    }
    
    // MARK: - Recent Entries Section
    
    private var recentEntriesSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    SectionHeader(
                        title: "Recent Entries",
                        icon: "clock.arrow.circlepath"
                    )
                    
                    Spacer()
                    
                    Button("View All") {
                        // Navigate to entries list
                    }
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.primary)
                }
                
                // Recent entries list (placeholder)
                VStack(spacing: Spacing.xs) {
                    ForEach(0..<3, id: \.self) { _ in
                        recentEntryRow
                    }
                }
                .padding(.vertical, Spacing.sm)
                .padding(.horizontal, Spacing.md)
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
            }
            .padding(Spacing.md)
        }
    }
    
    private var recentEntryRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("No entries yet")
                    .font(Typography.body(.medium))
                    .foregroundColor(Colors.textTertiary)
                
                Text("Start logging to see recent entries here")
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.textTertiary)
            }
            
            Spacer()
        }
        .padding(.vertical, Spacing.xs)
    }
    
    // MARK: - Actions Section
    
    private var actionsSection: some View {
        VStack(spacing: Spacing.sm) {
            MLButton.primary("Log New Entry", icon: "plus") {
                // Navigate to logging interface
            }
            
            HStack(spacing: Spacing.sm) {
                MLButton.secondary("Edit Metric", icon: "pencil") {
                    showingEditSheet = true
                }
                
                MLButton.ghost("Export Data", icon: "square.and.arrow.up") {
                    // Handle data export
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func rangeString(min: Double?, max: Double?) -> String {
        switch (min, max) {
        case let (min?, max?):
            return "\(min.formatted()) - \(max.formatted())"
        case let (min?, nil):
            return "≥ \(min.formatted())"
        case let (nil, max?):
            return "≤ \(max.formatted())"
        case (nil, nil):
            return "No limits"
        }
    }
    
    private func durationRangeString(_ config: DurationConfiguration) -> String {
        let unit = config.unit.displayName
        
        switch (config.minimumDuration, config.maximumDuration) {
        case let (min?, max?):
            let minValue = min / config.unit.secondsMultiplier
            let maxValue = max / config.unit.secondsMultiplier
            return "\(minValue.formatted()) - \(maxValue.formatted()) \(unit)"
        case let (min?, nil):
            let minValue = min / config.unit.secondsMultiplier
            return "≥ \(minValue.formatted()) \(unit)"
        case let (nil, max?):
            let maxValue = max / config.unit.secondsMultiplier
            return "≤ \(maxValue.formatted()) \(unit)"
        case (nil, nil):
            return "No limits"
        }
    }
}

// MARK: - Section Header

private struct SectionHeader: View {
    let title: String
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(Colors.primary)
            
            Text(title)
                .font(Typography.headline(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Spacer()
        }
    }
}

// MARK: - Preview

#if DEBUG
struct MetricDetailView_Previews: PreviewProvider {
    static var previews: some View {
        let sampleMetric = GuestMetric(
            name: "Daily Mood",
            description: "Track your daily mood on a scale from 1 to 10",
            type: .scale,
            configuration: ScaleConfiguration(
                minimumValue: 1,
                maximumValue: 10,
                labels: ["Terrible", "Very Bad", "Bad", "Poor", "OK", "Good", "Pretty Good", "Great", "Excellent", "Perfect"]
            ),
            colorHex: "#FF6B6B",
            iconName: "face.smiling"
        )
        
        let mockRepository = MockGuestRepository()
        let viewModel = MetricsViewModel(guestRepository: mockRepository)
        
        NavigationView {
            MetricDetailView(metric: sampleMetric, viewModel: viewModel)
        }
        .previewDisplayName("Metric Detail")
    }
}

// Mock repository for previews
private class MockGuestRepository: GuestRepositoryProtocol {
    @Published private var _metrics: [GuestMetric] = []
    
    var currentSession: AnyPublisher<GuestSession?, Never> {
        Just(nil).eraseToAnyPublisher()
    }
    
    var metrics: AnyPublisher<[GuestMetric], Never> {
        $_metrics.eraseToAnyPublisher()
    }
    
    var entries: AnyPublisher<[GuestEntry], Never> {
        Just([]).eraseToAnyPublisher()
    }
    
    var sessionStatus: AnyPublisher<SessionStatus, Never> {
        Just(.none).eraseToAnyPublisher()
    }
    
    // Implement required methods with mock data
    func initializeSession() async throws -> GuestSession { GuestSession() }
    func getCurrentSession() async throws -> GuestSession? { nil }
    func extendSession(_ session: GuestSession) async throws -> GuestSession { session }
    func endCurrentSession() async throws {}
    func createMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func deleteMetric(_ metricId: String) async throws {}
    func getMetric(id: String) async throws -> GuestMetric? { nil }
    func getMetrics(includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] { metrics }
    func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry { entry }
    func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry { entry }
    func deleteEntry(_ entryId: String) async throws {}
    func getEntry(id: String) async throws -> GuestEntry? { nil }
    func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry] { [] }
    func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry] { entries }
    func deleteEntries(_ entryIds: [String]) async throws {}
    func exportGuestData() async throws -> GuestDataExport { GuestDataExport(session: GuestSession(), metrics: [], entries: []) }
    func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws {}
    func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int { 0 }
    func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? { nil }
    func getLatestEntries() async throws -> [String: GuestEntry] { [:] }
    func cleanupExpiredData() async throws -> Int { 0 }
    func getStorageUsage() async throws -> StorageUsage { StorageUsage(totalSize: 0, sessionSize: 0, metricsSize: 0, entriesSize: 0, sessionCount: 0, metricsCount: 0, entriesCount: 0, databaseFileSize: 0) }
    func optimizeStorage() async throws {}
}

#endif