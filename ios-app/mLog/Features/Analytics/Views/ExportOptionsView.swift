//
//  ExportOptionsView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// View for presenting data export options to the user
public struct ExportOptionsView: View {
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: AnalyticsViewModel
    
    // MARK: - State
    
    @State private var selectedFormat: DataExporter.ExportFormat = .csv
    @State private var selectedScope: DataExporter.ExportScope = .allData
    @State private var customDateRange = DateInterval(start: Date(), end: Date())
    @State private var selectedMetrics: Set<String> = []
    @State private var recentEntryCount: Int = 100
    @State private var showingShareSheet = false
    
    // MARK: - Environment
    
    @Environment(\.presentationMode) var presentationMode
    
    // MARK: - Body
    
    public var body: some View {
        VStack(spacing: 0) {
            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Format Selection
                    formatSection
                    
                    // Scope Selection
                    scopeSection
                    
                    // Export Actions
                    exportActionsSection
                }
                .padding()
            }
            
            // Bottom Actions
            bottomActionsView
        }
        .onAppear {
            // Initialize custom date range
            if let analytics = viewModel.analytics {
                customDateRange = analytics.dateRange
            }
            
            // Initialize selected metrics
            selectedMetrics = Set(viewModel.metrics.map { $0.id })
        }
        .sheet(isPresented: $showingShareSheet) {
            if let exportResult = viewModel.exportResult, exportResult.success, let fileURL = exportResult.fileURL {
                ActivityView(activityItems: [fileURL])
            }
        }
        .alert("Export Complete", isPresented: .constant(viewModel.exportResult?.success == true)) {
            Button("Share") {
                showingShareSheet = true
            }
            Button("Done") {
                viewModel.exportResult = nil
            }
        } message: {
            if let result = viewModel.exportResult {
                Text("Exported \(result.recordCount) entries (\(DataExporter.formatFileSize(result.fileSize)))")
            }
        }
    }
    
    // MARK: - Format Section
    
    @ViewBuilder
    private var formatSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Format")
                .font(.headline)
                .foregroundColor(.primary)
            
            VStack(spacing: 8) {
                formatOption(.csv, title: "CSV", description: "Comma-separated values, compatible with Excel and Google Sheets")
                formatOption(.json, title: "JSON", description: "Structured data format with metadata, ideal for developers")
            }
        }
    }
    
    @ViewBuilder
    private func formatOption(_ format: DataExporter.ExportFormat, title: String, description: String) -> some View {
        Button(action: {
            selectedFormat = format
        }) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selectedFormat == format ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(selectedFormat == format ? .blue : .secondary)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                
                Spacer()
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selectedFormat == format ? Color.blue.opacity(0.1) : Color.secondary.opacity(0.05))
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Scope Section
    
    @ViewBuilder
    private var scopeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Data Scope")
                .font(.headline)
                .foregroundColor(.primary)
            
            VStack(spacing: 8) {
                scopeOption(.allData, title: "All Data", description: "Export all available entries and metrics")
                
                scopeOption(.dateRange(customDateRange), title: "Date Range", description: "Export data from a specific time period") {
                    if case .dateRange = selectedScope {
                        dateRangeSelector
                    }
                }
                
                scopeOption(.specificMetrics(Array(selectedMetrics)), title: "Selected Metrics", description: "Export only chosen metrics") {
                    if case .specificMetrics = selectedScope {
                        metricSelector
                    }
                }
                
                scopeOption(.recentEntries(recentEntryCount), title: "Recent Entries", description: "Export the most recent entries") {
                    if case .recentEntries = selectedScope {
                        recentEntriesSelector
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func scopeOption<Content: View>(
        _ scope: DataExporter.ExportScope,
        title: String,
        description: String,
        @ViewBuilder additionalContent: () -> Content = { EmptyView() }
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: {
                selectedScope = scope
            }) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: isScopeSelected(scope) ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundColor(isScopeSelected(scope) ? .blue : .secondary)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Text(description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                    
                    Spacer()
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isScopeSelected(scope) ? Color.blue.opacity(0.1) : Color.secondary.opacity(0.05))
                )
            }
            .buttonStyle(PlainButtonStyle())
            
            additionalContent()
        }
    }
    
    // MARK: - Additional Selectors
    
    @ViewBuilder
    private var dateRangeSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("From:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                DatePicker("Start Date", selection: Binding(
                    get: { customDateRange.start },
                    set: { newStart in
                        customDateRange = DateInterval(start: newStart, end: max(newStart, customDateRange.end))
                        selectedScope = .dateRange(customDateRange)
                    }
                ), displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
            }
            
            HStack {
                Text("To:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                DatePicker("End Date", selection: Binding(
                    get: { customDateRange.end },
                    set: { newEnd in
                        customDateRange = DateInterval(start: min(customDateRange.start, newEnd), end: newEnd)
                        selectedScope = .dateRange(customDateRange)
                    }
                ), displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
            }
        }
        .padding(.horizontal)
    }
    
    @ViewBuilder
    private var metricSelector: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 8) {
            ForEach(viewModel.metrics, id: \.id) { metric in
                Button(action: {
                    if selectedMetrics.contains(metric.id) {
                        selectedMetrics.remove(metric.id)
                    } else {
                        selectedMetrics.insert(metric.id)
                    }
                    selectedScope = .specificMetrics(Array(selectedMetrics))
                }) {
                    HStack {
                        Image(systemName: selectedMetrics.contains(metric.id) ? "checkmark.square.fill" : "square")
                            .font(.caption)
                            .foregroundColor(selectedMetrics.contains(metric.id) ? .blue : .secondary)
                        
                        Text(metric.name)
                            .font(.caption)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(selectedMetrics.contains(metric.id) ? Color.blue.opacity(0.1) : Color.clear)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal)
    }
    
    @ViewBuilder
    private var recentEntriesSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Number of entries:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("\(recentEntryCount)")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
            }
            
            Slider(
                value: Binding(
                    get: { Double(recentEntryCount) },
                    set: { newValue in
                        recentEntryCount = Int(newValue)
                        selectedScope = .recentEntries(recentEntryCount)
                    }
                ),
                in: 10...1000,
                step: 10
            )
            .accentColor(.blue)
        }
        .padding(.horizontal)
    }
    
    // MARK: - Export Actions Section
    
    @ViewBuilder
    private var exportActionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Export")
                .font(.headline)
                .foregroundColor(.primary)
            
            VStack(spacing: 8) {
                quickExportButton(
                    title: "Export Analytics Summary",
                    description: "Statistical overview and key metrics",
                    icon: "chart.bar.doc.horizontal",
                    action: {
                        Task {
                            await viewModel.exportAnalyticsSummary(format: selectedFormat)
                        }
                    }
                )
                
                if let analytics = viewModel.analytics {
                    quickExportButton(
                        title: "Export Current Period",
                        description: "Data from \(analytics.periodSummary.lowercased())",
                        icon: "calendar.badge.clock",
                        action: {
                            let currentRange = DateInterval(start: analytics.dateRange.start, end: analytics.dateRange.end)
                            Task {
                                switch selectedFormat {
                                case .csv:
                                    await viewModel.exportToCSV(scope: .dateRange(currentRange))
                                case .json:
                                    await viewModel.exportToJSON(scope: .dateRange(currentRange))
                                }
                            }
                        }
                    )
                }
            }
        }
    }
    
    @ViewBuilder
    private func quickExportButton(title: String, description: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(.blue)
                    .frame(width: 24)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if viewModel.isExporting {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.blue.opacity(0.05))
            )
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(viewModel.isExporting)
    }
    
    // MARK: - Bottom Actions
    
    @ViewBuilder
    private var bottomActionsView: some View {
        VStack(spacing: 12) {
            Divider()
            
            HStack(spacing: 12) {
                Button("Cancel") {
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Export Data") {
                    performCustomExport()
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isExporting || !isExportValid)
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background(Color.secondary.opacity(0.05))
    }
    
    // MARK: - Helper Methods
    
    private func isScopeSelected(_ scope: DataExporter.ExportScope) -> Bool {
        switch (selectedScope, scope) {
        case (.allData, .allData):
            return true
        case (.dateRange, .dateRange):
            return true
        case (.specificMetrics, .specificMetrics):
            return true
        case (.recentEntries, .recentEntries):
            return true
        default:
            return false
        }
    }
    
    private var isExportValid: Bool {
        switch selectedScope {
        case .specificMetrics:
            return !selectedMetrics.isEmpty
        case .recentEntries:
            return recentEntryCount > 0
        default:
            return true
        }
    }
    
    private func performCustomExport() {
        Task {
            switch selectedFormat {
            case .csv:
                await viewModel.exportToCSV(scope: selectedScope)
            case .json:
                await viewModel.exportToJSON(scope: selectedScope)
            }
        }
    }
}

// MARK: - Activity View

/// UIViewControllerRepresentable for presenting UIActivityViewController
private struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Preview

#Preview {
    NavigationView {
        ExportOptionsView(viewModel: AnalyticsViewModel(
            guestRepository: MockGuestRepository()
        ))
        .navigationTitle("Export Options")
        .navigationBarTitleDisplayMode(.inline)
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