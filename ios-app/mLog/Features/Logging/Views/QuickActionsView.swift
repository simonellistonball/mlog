//
//  QuickActionsView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Main view for quick action logging with metric cards
public struct QuickActionsView: View {
    
    // MARK: - Properties
    
    @ObservedObject private var viewModel: LoggingViewModel
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var hapticManager = HapticFeedbackManager.shared
    
    // MARK: - State
    
    @State private var selectedMetric: GuestMetric?
    @State private var showingManualEntry = false
    @State private var showingCustomValueEntry = false
    @State private var customValueAction: LoggingAction?
    @State private var customValue: String = ""
    @State private var searchText = ""
    @State private var showingMetricFilter = false
    
    // MARK: - Computed Properties
    
    private var filteredMetrics: [GuestMetric] {
        if searchText.isEmpty {
            return viewModel.metrics
        } else {
            return viewModel.metrics.filter { metric in
                metric.name.localizedCaseInsensitiveContains(searchText) ||
                (metric.description?.localizedCaseInsensitiveContains(searchText) == true)
            }
        }
    }
    
    private var hasMetrics: Bool {
        return !viewModel.metrics.isEmpty
    }
    
    // MARK: - Grid Configuration
    
    private let gridColumns = [
        GridItem(.adaptive(minimum: 160, maximum: 200), spacing: Spacing.md)
    ]
    
    // MARK: - Initialization
    
    public init(viewModel: LoggingViewModel) {
        self.viewModel = viewModel
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background
                    .ignoresSafeArea()
                
                if hasMetrics {
                    mainContent
                } else {
                    emptyStateView
                }
            }
            .navigationTitle("Quick Log")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingManualEntry = true }) {
                        Image(systemName: "square.and.pencil")
                            .font(Typography.headline(.medium))
                            .accessibilityLabel("Manual Entry")
                    }
                }
                
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showingMetricFilter.toggle() }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(Typography.headline(.medium))
                            .foregroundColor(searchText.isEmpty ? Colors.textTertiary : Colors.primary)
                            .accessibilityLabel("Filter Metrics")
                    }
                }
            }
            .refreshable {
                await viewModel.refreshData()
            }
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always))
            .sheet(isPresented: $showingManualEntry) {
                ManualEntryView(viewModel: viewModel)
            }
            .sheet(isPresented: $showingCustomValueEntry) {
                if let action = customValueAction {
                    CustomValueEntrySheet(
                        action: action,
                        customValue: $customValue,
                        onSubmit: { value in
                            Task {
                                await viewModel.logQuickAction(action, customValue: value)
                            }
                        }
                    )
                }
            }
            .overlay(alignment: .bottom) {
                if viewModel.undoManager.canUndo {
                    undoButton
                }
            }
            .overlay {
                if let successState = viewModel.successState {
                    EntrySuccessView(successState: successState) {
                        viewModel.clearSuccessState()
                    }
                }
            }
        }
    }
    
    // MARK: - Main Content
    
    @ViewBuilder
    private var mainContent: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, spacing: Spacing.md) {
                ForEach(filteredMetrics) { metric in
                    MetricQuickActionCard(
                        metric: metric,
                        actions: viewModel.quickActions[metric.id] ?? [],
                        onActionTap: { action in
                            handleQuickActionTap(action)
                        },
                        onMetricTap: {
                            selectedMetric = metric
                            showingManualEntry = true
                        }
                    )
                }
            }
            .padding()
            .padding(.bottom, viewModel.undoManager.canUndo ? 80 : 0)
        }
    }
    
    // MARK: - Empty State
    
    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: "chart.bar.doc.horizontal")
                .font(.system(size: 64))
                .foregroundColor(Colors.textTertiary)
            
            Text("No Metrics Available")
                .font(Typography.title2(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Text("Create your first metric to start logging data points quickly and easily.")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            MLButton(
                "Create Metric",
                style: .primary,
                icon: "plus"
            ) {
                // Navigate to metric creation
            }
            .padding(.top, Spacing.md)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Colors.background)
    }
    
    // MARK: - Undo Button
    
    @ViewBuilder
    private var undoButton: some View {
        MLButton(
            "Undo",
            style: .secondary,
            icon: "arrow.uturn.backward"
        ) {
            Task {
                await viewModel.undoLastAction()
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Spacing.radiusMD))
        .padding(.horizontal)
        .transition(.opacity.combined(with: .scale))
        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: viewModel.undoManager.canUndo)
    }
    
    // MARK: - Actions
    
    private func handleQuickActionTap(_ action: LoggingAction) {
        if action.allowsCustomValue {
            customValueAction = action
            customValue = ""
            showingCustomValueEntry = true
        } else {
            Task {
                await viewModel.logQuickAction(action)
            }
        }
    }
}

// MARK: - Metric Quick Action Card

/// Card displaying a metric with its quick actions
struct MetricQuickActionCard: View {
    
    let metric: GuestMetric
    let actions: [LoggingAction]
    let onActionTap: (LoggingAction) -> Void
    let onMetricTap: () -> Void
    
    @State private var isExpanded = false
    
    private var displayedActions: [LoggingAction] {
        let enabledActions = actions.enabled.sortedByDisplayOrder
        return isExpanded ? enabledActions : Array(enabledActions.prefix(3))
    }
    
    private var hasMoreActions: Bool {
        return actions.enabled.count > 3
    }
    
    var body: some View {
        MLCard(style: .elevated,
            size: .custom(padding: EdgeInsets(
                top: Spacing.md,
                leading: Spacing.md,
                bottom: Spacing.md,
                trailing: Spacing.md
            ))
        ) {
            VStack(alignment: .leading, spacing: Spacing.md) {
                // Metric Header
                metricHeader
                
                // Quick Actions
                if !actions.isEmpty {
                    quickActionsSection
                } else {
                    noActionsView
                }
                
                // Expand/Collapse Button
                if hasMoreActions {
                    expandButton
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isExpanded)
    }
    
    @ViewBuilder
    private var metricHeader: some View {
        Button(action: onMetricTap) {
            HStack(spacing: Spacing.sm) {
                // Metric Icon
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Colors.color(for: metric.type).opacity(0.1))
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: metric.displayIcon)
                        .font(Typography.title3(.medium))
                        .foregroundColor(Colors.color(for: metric.type))
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.name)
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.textPrimary)
                        .lineLimit(1)
                    
                    Text(metric.type.displayName)
                        .font(Typography.caption2(.medium))
                        .foregroundColor(Colors.textTertiary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textTertiary)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    @ViewBuilder
    private var quickActionsSection: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(displayedActions) { action in
                QuickActionButton(action: action) {
                    onActionTap(action)
                }
            }
        }
    }
    
    @ViewBuilder
    private var noActionsView: some View {
        Text("Tap header to log manually")
            .font(Typography.caption1(.regular))
            .foregroundColor(Colors.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, Spacing.xs)
    }
    
    @ViewBuilder
    private var expandButton: some View {
        Button(action: { isExpanded.toggle() }) {
            HStack {
                Text(isExpanded ? "Show Less" : "Show More")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.primary)
                
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(Typography.caption2(.medium))
                    .foregroundColor(Colors.primary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, Spacing.xs)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Quick Action Button

/// Button for individual quick actions
struct QuickActionButton: View {
    
    let action: LoggingAction
    let onTap: () -> Void
    
    @State private var isPressed = false
    @StateObject private var hapticManager = HapticFeedbackManager.shared
    
    private var buttonColor: Color {
        if !action.colorHex.isEmpty {
            return Color(hex: action.colorHex)
        }
        return Colors.primary
    }
    
    var body: some View {
        Button(action: handleTap) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: action.iconName)
                    .font(Typography.callout(.medium))
                    .foregroundColor(buttonColor)
                    .frame(width: 20)
                
                VStack(alignment: .leading, spacing: 0) {
                    Text(action.title)
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textPrimary)
                        .lineLimit(1)
                    
                    if let subtitle = action.subtitle {
                        Text(subtitle)
                            .font(Typography.caption2(.regular))
                            .foregroundColor(Colors.textSecondary)
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                Text(action.valueDisplayString)
                    .font(Typography.callout(.semibold))
                    .foregroundColor(buttonColor)
                    .lineLimit(1)
            }
            .padding(.vertical, Spacing.sm)
            .padding(.horizontal, Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusSM)
                    .fill(buttonColor.opacity(isPressed ? 0.15 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Spacing.radiusSM)
                    .strokeBorder(buttonColor.opacity(0.2), lineWidth: 1)
            )
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
        }
        .buttonStyle(PlainButtonStyle())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            isPressed = pressing
        }, perform: {})
        .disabled(!action.isEnabled)
        .opacity(action.isEnabled ? 1.0 : 0.6)
        .accessibilityLabel("\(action.title) - \(action.valueDisplayString)")
        .accessibilityHint("Double tap to log this value")
    }
    
    private func handleTap() {
        Task {
            await hapticManager.triggerFeedback(for: action.hapticFeedbackType)
        }
        onTap()
    }
}

// MARK: - Custom Value Entry Sheet

/// Sheet for entering custom values for actions that support it
struct CustomValueEntrySheet: View {
    
    let action: LoggingAction
    @Binding var customValue: String
    let onSubmit: (Any) -> Void
    
    @Environment(\.presentationMode) private var presentationMode
    @State private var validationError: String?
    @FocusState private var isInputFocused: Bool
    
    var body: some View {
        NavigationView {
            VStack(spacing: Spacing.lg) {
                // Header
                VStack(spacing: Spacing.md) {
                    Image(systemName: action.iconName)
                        .font(.system(size: 48))
                        .foregroundColor(!action.colorHex.isEmpty ? Color(hex: action.colorHex) : Colors.primary)
                    
                    Text(action.title)
                        .font(Typography.title2(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    if let subtitle = action.subtitle {
                        Text(subtitle)
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, Spacing.xl)
                
                Spacer()
                
                // Input Field
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("Value")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    MLTextField(
                        text: $customValue,
                        placeholder: "Enter value...",
                        style: .outlined,
                        keyboardType: getKeyboardType(),
                        onCommit: handleSubmit
                    )
                    .focused($isInputFocused)
                    
                    if let error = validationError {
                        Text(error)
                            .font(Typography.caption1(.medium))
                            .foregroundColor(Colors.error)
                    }
                }
                .padding()
                
                Spacer()
                
                // Actions
                VStack(spacing: Spacing.md) {
                    MLButton(
                        "Log Entry",
                        style: .primary,
                        icon: "checkmark"
                    ) {
                        handleSubmit()
                    }
                    .disabled(customValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    
                    MLButton(
                        "Cancel",
                        style: .secondary
                    ) {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
                .padding()
            }
            .navigationTitle("Custom Value")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarHidden(true)
        }
        .onAppear {
            isInputFocused = true
        }
    }
    
    private func getKeyboardType() -> UIKeyboardType {
        switch action.defaultValue {
        case .numeric, .duration:
            return .decimalPad
        case .scale:
            return .numberPad
        default:
            return .default
        }
    }
    
    private func handleSubmit() {
        validationError = nil
        
        let value = parseInputValue()
        
        // Basic validation could be added here
        if let value = value {
            onSubmit(value)
            presentationMode.wrappedValue.dismiss()
        } else {
            validationError = "Invalid value format"
        }
    }
    
    private func parseInputValue() -> Any? {
        let trimmed = customValue.trimmingCharacters(in: .whitespacesAndNewlines)
        
        switch action.defaultValue {
        case .numeric:
            return Double(trimmed)
        case .scale:
            return Int(trimmed)
        case .boolean:
            let lowercased = trimmed.lowercased()
            if ["true", "yes", "1", "y"].contains(lowercased) {
                return true
            } else if ["false", "no", "0", "n"].contains(lowercased) {
                return false
            }
            return nil
        case .text:
            return trimmed
        case .duration:
            return Double(trimmed)
        case .photo:
            return trimmed
        case .null:
            return trimmed
        }
    }
}

// MARK: - Color Extension


// MARK: - Preview

#if DEBUG
struct QuickActionsView_Previews: PreviewProvider {
    static var previews: some View {
        let mockRepository = MockGuestRepository()
        let viewModel = LoggingViewModel(guestRepository: mockRepository)
        
        QuickActionsView(viewModel: viewModel)
            .previewDisplayName("Quick Actions View")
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