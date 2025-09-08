//
//  FirstLogView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// First log tutorial view for onboarding
public struct FirstLogView: View {
    
    @ObservedObject var coordinator: OnboardingCoordinator
    @State private var selectedMetricType: MetricType?
    @State private var currentValue: String = ""
    @State private var currentBoolValue: Bool = false
    @State private var currentScaleValue: Int = 5
    @State private var showingValueInput = false
    @State private var animateInstructions = false
    @State private var animateCards = false
    
    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                // Header
                headerSection
                
                // Instructions
                instructionsSection
                
                // Metric selection for first log
                if !showingValueInput {
                    metricSelectionSection
                } else {
                    valueInputSection
                }
                
                Spacer(minLength: Spacing.xxl)
            }
            .padding(.horizontal, Spacing.lg)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6)) {
                animateInstructions = true
            }
            withAnimation(.easeInOut(duration: 0.8).delay(0.2)) {
                animateCards = true
            }
            
            // Setup guest session when view appears
            Task {
                await coordinator.setupGuestSession()
            }
        }
        .loadingOverlay(
            isVisible: coordinator.isLoading,
            message: showingValueInput ? "Logging your first entry..." : "Setting up your metrics..."
        )
        .alert("Error", isPresented: .constant(coordinator.error != nil)) {
            Button("OK") {
                coordinator.error = nil
            }
        } message: {
            if let error = coordinator.error {
                Text(error.localizedDescription)
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: Spacing.md) {
            Text("Log Your First Entry")
                .font(Typography.largeTitle(.bold))
                .foregroundColor(Colors.textPrimary)
                .multilineTextAlignment(.center)
            
            Text("Let's add your first entry to get started. This will show you how easy it is to track your metrics.")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.md)
        }
        .padding(.top, Spacing.xl)
    }
    
    // MARK: - Instructions Section
    
    private var instructionsSection: some View {
        MLCard(style: .filled, size: .small) {
            HStack(spacing: Spacing.md) {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(Colors.warning)
                    .font(Typography.title3(.medium))
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Quick Tip")
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    Text(showingValueInput ? 
                         "Enter a value that represents your current state or measurement" :
                         "Choose any metric you selected earlier to log your first entry"
                    )
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                }
                
                Spacer()
            }
        }
        .opacity(animateInstructions ? 1.0 : 0.0)
        .offset(y: animateInstructions ? 0 : 20)
        .animation(.easeOut(duration: 0.6), value: animateInstructions)
    }
    
    // MARK: - Metric Selection Section
    
    private var metricSelectionSection: some View {
        VStack(spacing: Spacing.lg) {
            Text("Choose a metric to log")
                .font(Typography.headline(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: Spacing.md),
                GridItem(.flexible(), spacing: Spacing.md)
            ], spacing: Spacing.md) {
                ForEach(Array(selectedMetricTypes.enumerated()), id: \.element) { index, metricType in
                    FirstLogMetricCard(
                        metricType: metricType,
                        onTap: {
                            selectedMetricType = metricType
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                                showingValueInput = true
                            }
                            resetValueForType(metricType)
                        }
                    )
                    .opacity(animateCards ? 1.0 : 0.0)
                    .scaleEffect(animateCards ? 1.0 : 0.8)
                    .animation(
                        .spring(response: 0.6, dampingFraction: 0.7)
                        .delay(Double(index) * 0.1),
                        value: animateCards
                    )
                }
            }
        }
    }
    
    // MARK: - Value Input Section
    
    private var valueInputSection: some View {
        VStack(spacing: Spacing.xl) {
            // Selected metric display
            if let metricType = selectedMetricType {
                MLCard(style: .outlined) {
                    HStack(spacing: Spacing.md) {
                        MLIcon.metricIcon(for: metricType, size: .large)
                        
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(metricDisplayName(for: metricType))
                                .font(Typography.headline(.semibold))
                                .foregroundColor(Colors.textPrimary)
                            
                            Text("Enter your \(metricType.displayName.lowercased())")
                                .font(Typography.callout(.regular))
                                .foregroundColor(Colors.textSecondary)
                        }
                        
                        Spacer()
                        
                        Button("Change") {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                                showingValueInput = false
                                selectedMetricType = nil
                            }
                        }
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.primary)
                    }
                }
            }
            
            // Value input based on metric type
            if let metricType = selectedMetricType {
                valueInputView(for: metricType)
            }
            
            // Log button
            MLButton.primary(
                "Log Entry",
                icon: "plus.circle.fill",
                isLoading: coordinator.isLoading,
                isDisabled: !canLogEntry
            ) {
                Task {
                    await logFirstEntry()
                }
            }
        }
    }
    
    // MARK: - Value Input Views
    
    @ViewBuilder
    private func valueInputView(for metricType: MetricType) -> some View {
        switch metricType {
        case .numeric:
            MLTextField.number(
                "Value",
                text: $currentValue,
                placeholder: "Enter a number",
                validator: { value in
                    guard !value.isEmpty else { return "Value is required" }
                    guard Double(value) != nil else { return "Please enter a valid number" }
                    return nil
                }
            )
            
        case .scale:
            VStack(spacing: Spacing.lg) {
                Text("Rate from 1 to 10")
                    .font(Typography.callout(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                // Scale picker
                VStack(spacing: Spacing.md) {
                    HStack {
                        ForEach(1...10, id: \.self) { value in
                            Button(action: {
                                currentScaleValue = value
                            }) {
                                Text("\(value)")
                                    .font(Typography.callout(.semibold))
                                    .foregroundColor(currentScaleValue == value ? Colors.onPrimary : Colors.textPrimary)
                                    .frame(width: 32, height: 32)
                                    .background(
                                        Circle()
                                            .fill(currentScaleValue == value ? Colors.primary : Colors.surfaceSecondary)
                                    )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    
                    // Scale labels
                    HStack {
                        Text("😞")
                            .font(Typography.title2())
                        Spacer()
                        Text("😐")
                            .font(Typography.title2())
                        Spacer()
                        Text("😊")
                            .font(Typography.title2())
                    }
                    .padding(.horizontal, Spacing.sm)
                }
            }
            
        case .boolean:
            VStack(spacing: Spacing.lg) {
                Text("Select your answer")
                    .font(Typography.callout(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                HStack(spacing: Spacing.lg) {
                    // Yes button
                    Button(action: { currentBoolValue = true }) {
                        VStack(spacing: Spacing.sm) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 32))
                                .foregroundColor(currentBoolValue ? Colors.success : Colors.textTertiary)
                            
                            Text("Yes")
                                .font(Typography.callout(.medium))
                                .foregroundColor(currentBoolValue ? Colors.success : Colors.textSecondary)
                        }
                        .padding(Spacing.lg)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                                .fill(currentBoolValue ? Colors.success.opacity(0.1) : Colors.surfaceSecondary)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Spacing.radiusMD)
                                        .strokeBorder(currentBoolValue ? Colors.success : Colors.border, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    // No button
                    Button(action: { currentBoolValue = false }) {
                        VStack(spacing: Spacing.sm) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 32))
                                .foregroundColor(!currentBoolValue ? Colors.error : Colors.textTertiary)
                            
                            Text("No")
                                .font(Typography.callout(.medium))
                                .foregroundColor(!currentBoolValue ? Colors.error : Colors.textSecondary)
                        }
                        .padding(Spacing.lg)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                                .fill(!currentBoolValue ? Colors.error.opacity(0.1) : Colors.surfaceSecondary)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Spacing.radiusMD)
                                        .strokeBorder(!currentBoolValue ? Colors.error : Colors.border, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
        case .text:
            MLTextField(
                "Notes",
                text: $currentValue,
                placeholder: "Enter your thoughts...",
                style: .outlined,
                validator: { value in
                    guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        return "Please enter some text"
                    }
                    return nil
                }
            )
            
        case .duration:
            MLTextField.number(
                "Hours",
                text: $currentValue,
                placeholder: "Enter hours (e.g., 8.5)",
                validator: { value in
                    guard !value.isEmpty else { return "Duration is required" }
                    guard let duration = Double(value), duration >= 0 else {
                        return "Please enter a valid duration"
                    }
                    return nil
                }
            )
            
        case .photo:
            VStack(spacing: Spacing.lg) {
                Text("Photo logging is not available in the tutorial")
                    .font(Typography.callout(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
                
                Text("You can add photos to your entries once you're in the main app")
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .onAppear {
                // Auto-proceed for photo type
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    coordinator.goToNext()
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private var selectedMetricTypes: [MetricType] {
        return coordinator.selectedMetrics.compactMap { MetricType(rawValue: $0) }
    }
    
    private func metricDisplayName(for type: MetricType) -> String {
        switch type {
        case .numeric:
            return "Daily Steps"
        case .scale:
            return "Mood Rating"
        case .boolean:
            return "Exercise Today"
        case .text:
            return "Daily Notes"
        case .duration:
            return "Sleep Duration"
        case .photo:
            return "Progress Photos"
        }
    }
    
    private func resetValueForType(_ type: MetricType) {
        switch type {
        case .numeric, .text, .duration:
            currentValue = ""
        case .scale:
            currentScaleValue = 5
        case .boolean:
            currentBoolValue = false
        case .photo:
            break
        }
    }
    
    private var canLogEntry: Bool {
        guard let metricType = selectedMetricType else { return false }
        
        switch metricType {
        case .numeric, .duration:
            return !currentValue.isEmpty && Double(currentValue) != nil
        case .text:
            return !currentValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .scale, .boolean, .photo:
            return true
        }
    }
    
    private func logFirstEntry() async {
        guard let metricType = selectedMetricType else { return }
        
        let value: Any
        switch metricType {
        case .numeric:
            value = Double(currentValue) ?? 0
        case .scale:
            value = currentScaleValue
        case .boolean:
            value = currentBoolValue
        case .text:
            value = currentValue
        case .duration:
            let hours = Double(currentValue) ?? 0
            value = hours * 3600 // Convert to seconds
        case .photo:
            value = ""
        }
        
        await coordinator.createFirstLogEntry(for: metricType, value: value)
        
        if coordinator.error == nil {
            // Success, move to next step
            coordinator.goToNext()
        }
    }
}

// MARK: - First Log Metric Card

private struct FirstLogMetricCard: View {
    
    let metricType: MetricType
    let onTap: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.md) {
                // Icon
                MLIcon.metricIcon(for: metricType, size: .large)
                
                // Content
                VStack(spacing: Spacing.xs) {
                    Text(displayName)
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    
                    Text(metricType.displayName)
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity)
            .frame(height: 120)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusLG)
                    .fill(Colors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusLG)
                            .strokeBorder(Colors.border, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .animation(.easeInOut(duration: 0.1), value: isPressed)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            isPressed = pressing
        }, perform: {})
    }
    
    private var displayName: String {
        switch metricType {
        case .numeric:
            return "Daily Steps"
        case .scale:
            return "Mood"
        case .boolean:
            return "Exercise"
        case .text:
            return "Notes"
        case .duration:
            return "Sleep"
        case .photo:
            return "Photos"
        }
    }
}

// MARK: - Preview Support

#if DEBUG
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

struct FirstLogView_Previews: PreviewProvider {
    static var previews: some View {
        FirstLogView(
            coordinator: {
                let coordinator = OnboardingCoordinator(
                    guestRepository: MockGuestRepository(),
                    navigationCoordinator: NavigationCoordinator()
                )
                coordinator.selectedMetrics = Set(["NUMERIC", "SCALE", "BOOLEAN"])
                return coordinator
            }()
        )
        .previewDisplayName("First Log Tutorial")
    }
}
#endif