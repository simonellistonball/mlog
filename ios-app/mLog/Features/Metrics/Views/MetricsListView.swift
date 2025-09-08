//
//  MetricsListView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Main view for displaying and managing guest metrics
public struct MetricsListView: View {
    
    // MARK: - Properties
    
    @StateObject private var viewModel: MetricsViewModel
    @State private var showingDeleteAlert = false
    @State private var metricToDelete: GuestMetric?
    @State private var showingSortOptions = false
    
    // MARK: - Initialization
    
    public init(viewModel: MetricsViewModel) {
        self._viewModel = StateObject(wrappedValue: viewModel)
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Search and Filter Bar
                    searchAndFilterSection
                    
                    // Content
                    if viewModel.isLoading && viewModel.metrics.isEmpty {
                        loadingView
                    } else if viewModel.filteredMetrics.isEmpty {
                        emptyStateView
                    } else {
                        metricsContentView
                    }
                }
            }
            .navigationTitle("My Metrics")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    sortButton
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    addButton
                }
            }
            .refreshable {
                await viewModel.refreshMetrics()
            }
            .alert("Delete Metric", isPresented: $showingDeleteAlert) {
                deleteAlertContent
            }
            .sheet(isPresented: $viewModel.isShowingTemplates) {
                templateSelectionSheet
            }
            .sheet(isPresented: $viewModel.isCreatingMetric) {
                metricCreationSheet
            }
            .sheet(isPresented: $viewModel.isEditingMetric) {
                metricEditSheet
            }
            .overlay {
                if viewModel.isLoading && !viewModel.metrics.isEmpty {
                    loadingOverlay
                }
            }
            .alert("Error", isPresented: .constant(false)) {
                Button("OK") { }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .overlay(alignment: .bottom) {
            if let message = viewModel.successMessage {
                successBanner(message)
            }
        }
    }
    
    // MARK: - Search and Filter Section
    
    @ViewBuilder
    private var searchAndFilterSection: some View {
        VStack(spacing: Spacing.sm) {
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Colors.textSecondary)
                
                TextField("Search metrics...", text: $viewModel.searchText)
                    .textFieldStyle(PlainTextFieldStyle())
                
                if !viewModel.searchText.isEmpty {
                    Button("Clear") {
                        viewModel.clearSearch()
                    }
                    .font(Typography.caption2(.medium))
                    .foregroundColor(Colors.primary)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(Colors.surfaceSecondary)
            .cornerRadius(Spacing.radiusMD)
            
            // Filter Pills
            if !viewModel.metrics.isEmpty {
                filterPills
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(Colors.surface)
    }
    
    @ViewBuilder
    private var filterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                // Type Filter
                Menu {
                    Button("All Types") {
                        viewModel.selectedMetricType = nil
                    }
                    
                    Divider()
                    
                    ForEach(MetricType.allCases, id: \.self) { type in
                        Button(type.displayName) {
                            viewModel.selectedMetricType = type
                        }
                    }
                } label: {
                    filterPill(
                        title: viewModel.selectedMetricType?.displayName ?? "All Types",
                        icon: "tag",
                        isSelected: viewModel.selectedMetricType != nil
                    )
                }
                
                // Active Filter
                Button {
                    viewModel.showInactiveMetrics.toggle()
                } label: {
                    filterPill(
                        title: viewModel.showInactiveMetrics ? "All" : "Active",
                        icon: viewModel.showInactiveMetrics ? "eye" : "eye.slash",
                        isSelected: viewModel.showInactiveMetrics
                    )
                }
                
                // Clear All Filters
                if viewModel.selectedMetricType != nil || viewModel.showInactiveMetrics || !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.clearAllFilters()
                    } label: {
                        filterPill(
                            title: "Clear",
                            icon: "xmark.circle",
                            isSelected: false
                        )
                        .foregroundColor(Colors.error)
                    }
                }
            }
            .padding(.horizontal, Spacing.sm)
        }
    }
    
    private func filterPill(title: String, icon: String, isSelected: Bool) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .font(.caption)
            
            Text(title)
                .font(Typography.caption2(.medium))
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(isSelected ? Colors.primary : Colors.surfaceSecondary)
        .foregroundColor(isSelected ? Colors.onPrimary : Colors.textPrimary)
        .cornerRadius(Spacing.radiusSM)
    }
    
    // MARK: - Content Views
    
    @ViewBuilder
    private var metricsContentView: some View {
        List {
            ForEach(viewModel.filteredMetrics, id: \.id) { metric in
                MetricRowView(
                    metric: metric,
                    onTap: {
                        // Navigate to metric detail
                    },
                    onEdit: {
                        viewModel.startEditingMetric(metric)
                    },
                    onToggleActive: {
                        Task {
                            await viewModel.toggleMetricActive(metric.id)
                        }
                    },
                    onDelete: {
                        metricToDelete = metric
                        showingDeleteAlert = true
                    }
                )
                .listRowBackground(Colors.surface)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(
                    top: Spacing.xs,
                    leading: Spacing.md,
                    bottom: Spacing.xs,
                    trailing: Spacing.md
                ))
            }
            .onMove { source, destination in
                moveMetrics(from: source, to: destination)
            }
            
            // Usage info section
            usageInfoSection
                .listRowBackground(Colors.background)
                .listRowSeparator(.hidden)
        }
        .listStyle(PlainListStyle())
        .background(Colors.background)
    }
    
    @ViewBuilder
    private var usageInfoSection: some View {
        VStack(spacing: Spacing.sm) {
            HStack {
                Image(systemName: "info.circle")
                    .foregroundColor(Colors.primary)
                
                Text("Metrics Usage")
                    .font(Typography.subheadline(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Spacer()
                
                Text("\(viewModel.metrics.count)/\(MetricValidator.maxGuestMetrics)")
                    .font(Typography.subheadline(.medium))
                    .foregroundColor(Colors.textSecondary)
            }
            
            ProgressView(value: Double(viewModel.metrics.count), total: Double(MetricValidator.maxGuestMetrics))
                .tint(Colors.primary)
                .background(Colors.surfaceSecondary)
            
            if viewModel.remainingMetricSlots > 0 {
                Text("You can add \(viewModel.remainingMetricSlots) more metric\(viewModel.remainingMetricSlots == 1 ? "" : "s") in guest mode.")
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("You've reached the maximum number of metrics for guest mode. Delete unused metrics to add new ones.")
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.warning)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.lg)
    }
    
    @ViewBuilder
    private var loadingView: some View {
        VStack(spacing: Spacing.lg) {
            ProgressView()
                .scaleEffect(1.2)
                .tint(Colors.primary)
            
            Text("Loading your metrics...")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Colors.background)
    }
    
    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 64))
                .foregroundColor(Colors.primary.opacity(0.6))
            
            VStack(spacing: Spacing.sm) {
                Text("No Metrics Yet")
                    .font(Typography.title2(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Text(emptyStateMessage)
                    .font(Typography.body(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            VStack(spacing: Spacing.sm) {
                MLButton.primary("Add from Templates", icon: "plus.circle") {
                    viewModel.showTemplateSelection()
                }
                
                MLButton.secondary("Create Custom Metric") {
                    viewModel.startCreatingMetric()
                }
            }
            .padding(.horizontal, Spacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Colors.background)
    }
    
    private var emptyStateMessage: String {
        if !viewModel.searchText.isEmpty || viewModel.selectedMetricType != nil {
            return "No metrics match your current filters. Try adjusting your search or filters."
        } else {
            return "Start tracking by adding metrics from our templates or create your own custom metrics."
        }
    }
    
    // MARK: - Toolbar Buttons
    
    private var addButton: some View {
        Menu {
            Button("From Templates", systemImage: "doc.text") {
                viewModel.showTemplateSelection()
            }
            .disabled(!viewModel.canCreateNewMetric)
            
            Button("Create Custom", systemImage: "plus.circle") {
                viewModel.startCreatingMetric()
            }
            .disabled(!viewModel.canCreateNewMetric)
        } label: {
            Image(systemName: "plus")
                .foregroundColor(viewModel.canCreateNewMetric ? Colors.primary : Colors.textDisabled)
        }
        .disabled(!viewModel.canCreateNewMetric)
    }
    
    private var sortButton: some View {
        Button {
            showingSortOptions = true
        } label: {
            Image(systemName: viewModel.sortOption.iconName)
                .foregroundColor(Colors.primary)
        }
        .confirmationDialog("Sort Metrics", isPresented: $showingSortOptions) {
            ForEach(MetricsViewModel.SortOption.allCases, id: \.self) { option in
                Button(option.displayName) {
                    viewModel.sortOption = option
                }
            }
        }
    }
    
    // MARK: - Overlays
    
    private var loadingOverlay: some View {
        ZStack {
            Colors.background.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: Spacing.md) {
                ProgressView()
                    .scaleEffect(1.2)
                    .tint(Colors.primary)
                
                Text("Updating metrics...")
                    .font(Typography.body(.medium))
                    .foregroundColor(Colors.textPrimary)
            }
            .padding(Spacing.xl)
            .background(Colors.surface)
            .cornerRadius(Spacing.radiusLG)
            .shadow(radius: 10)
        }
    }
    
    private func successBanner(_ message: String) -> some View {
        Text(message)
            .font(Typography.callout(.medium))
            .foregroundColor(Colors.onSuccess)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(Colors.success)
            .cornerRadius(Spacing.radiusMD)
            .padding(.horizontal, Spacing.md)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    // MARK: - Sheets and Alerts
    
    @ViewBuilder
    private var deleteAlertContent: some View {
        Button("Cancel", role: .cancel) {
            metricToDelete = nil
        }
        
        Button("Delete", role: .destructive) {
            if let metric = metricToDelete {
                Task {
                    await viewModel.deleteMetric(metric.id)
                }
            }
            metricToDelete = nil
        }
    }
    
    @ViewBuilder
    private var templateSelectionSheet: some View {
        NavigationView {
            TemplateSelectionView(viewModel: viewModel)
        }
    }
    
    @ViewBuilder
    private var metricCreationSheet: some View {
        NavigationView {
            MetricCreationView(
                viewModel: viewModel,
                onCancel: {
                    viewModel.cancelCreatingMetric()
                },
                onSave: { metric in
                    Task {
                        await viewModel.createMetric(metric)
                        viewModel.cancelCreatingMetric()
                    }
                }
            )
        }
    }
    
    @ViewBuilder
    private var metricEditSheet: some View {
        if let editingMetric = viewModel.editingMetric {
            NavigationView {
                MetricEditView(
                    metric: editingMetric,
                    onCancel: {
                        viewModel.cancelEditingMetric()
                    },
                    onSave: { updatedMetric in
                        Task {
                            await viewModel.updateMetric(updatedMetric)
                        }
                    }
                )
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func moveMetrics(from source: IndexSet, to destination: Int) {
        var metricsArray = viewModel.filteredMetrics
        metricsArray.move(fromOffsets: source, toOffset: destination)
        
        Task {
            await viewModel.reorderMetrics(metricsArray)
        }
    }
}

// MARK: - Metric Row View

private struct MetricRowView: View {
    let metric: GuestMetric
    let onTap: () -> Void
    let onEdit: () -> Void
    let onToggleActive: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                // Header
                HStack(alignment: .top) {
                    // Icon and Title
                    HStack(spacing: Spacing.sm) {
                        Image(systemName: metric.displayIcon)
                            .font(.title2)
                            .foregroundColor(metric.colorHex != nil ? Color(hex: metric.colorHex!) : Colors.primary)
                            .frame(width: 32, height: 32)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(metric.name)
                                .font(Typography.headline(.semibold))
                                .foregroundColor(Colors.textPrimary)
                                .lineLimit(1)
                            
                            Text(metric.type.displayName)
                                .font(Typography.caption2(.medium))
                                .foregroundColor(Colors.textSecondary)
                        }
                    }
                    
                    Spacer()
                    
                    // Status and Menu
                    HStack(spacing: Spacing.xs) {
                        // Active Status
                        if !metric.isActive {
                            Image(systemName: "pause.circle.fill")
                                .foregroundColor(Colors.warning)
                                .font(.caption)
                        }
                        
                        // More Menu
                        Menu {
                            Button("Edit", systemImage: "pencil") {
                                onEdit()
                            }
                            
                            Button(metric.isActive ? "Deactivate" : "Activate", 
                                   systemImage: metric.isActive ? "pause" : "play") {
                                onToggleActive()
                            }
                            
                            Divider()
                            
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                onDelete()
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .foregroundColor(Colors.textSecondary)
                                .padding(Spacing.xs)
                        }
                    }
                }
                
                // Description
                if let description = metric.description, !description.isEmpty {
                    Text(description)
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .lineLimit(2)
                }
                
                // Footer Info
                HStack {
                    Text("Created \(metric.createdAt.formatted(.relative(presentation: .named)))")
                        .font(Typography.caption2(.regular))
                        .foregroundColor(Colors.textTertiary)
                    
                    Spacer()
                    
                    if metric.updatedAt > metric.createdAt {
                        Text("Updated \(metric.updatedAt.formatted(.relative(presentation: .named)))")
                            .font(Typography.caption2(.regular))
                            .foregroundColor(Colors.textTertiary)
                    }
                }
            }
            .padding(Spacing.md)
        }
        .opacity(metric.isActive ? 1.0 : 0.7)
        .onTapGesture {
            onTap()
        }
    }
}

// MARK: - Template Selection View Placeholder

private struct TemplateSelectionView: View {
    @ObservedObject var viewModel: MetricsViewModel
    
    var body: some View {
        Text("Template Selection View")
            .navigationTitle("Add from Templates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        viewModel.hideTemplateSelection()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add Selected") {
                        Task {
                            await viewModel.createMetricsFromTemplates()
                        }
                    }
                    .disabled(viewModel.selectedTemplates.isEmpty)
                }
            }
    }
}

// MARK: - Error Wrapper

private struct ErrorWrapper: Identifiable {
    let id = UUID()
    let error: Error
}

// MARK: - Preview

#if DEBUG
struct MetricsListView_Previews: PreviewProvider {
    static var previews: some View {
        // Create mock view model for preview
        let mockRepository = MockGuestRepository()
        let viewModel = MetricsViewModel(guestRepository: mockRepository)
        
        MetricsListView(viewModel: viewModel)
            .previewDisplayName("Metrics List")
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