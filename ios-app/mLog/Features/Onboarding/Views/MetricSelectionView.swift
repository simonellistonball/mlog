//
//  MetricSelectionView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Metric selection interface for onboarding
public struct MetricSelectionView: View {
    
    @ObservedObject var coordinator: OnboardingCoordinator
    @State private var animateCards = false
    
    // Available metric types for selection
    private let availableMetrics: [MetricType] = [
        .numeric, .scale, .boolean, .text, .duration, .photo
    ]
    
    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                // Header
                headerSection
                
                // Metric selection grid
                metricGrid
                
                // Selection summary
                selectionSummary
                
                Spacer(minLength: Spacing.xxl)
            }
            .padding(.horizontal, Spacing.lg)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8)) {
                animateCards = true
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: Spacing.md) {
            Text("Choose Your Metrics")
                .font(Typography.largeTitle(.bold))
                .foregroundColor(Colors.textPrimary)
                .multilineTextAlignment(.center)
            
            Text("Select 3-5 metrics to start tracking your daily patterns. You can always add more later.")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.md)
        }
        .padding(.top, Spacing.xl)
    }
    
    // MARK: - Metric Grid
    
    private var metricGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: Spacing.md),
            GridItem(.flexible(), spacing: Spacing.md)
        ], spacing: Spacing.md) {
            ForEach(Array(availableMetrics.enumerated()), id: \.element) { index, metricType in
                OnboardingMetricCard(
                    metricType: metricType,
                    isSelected: coordinator.isMetricSelected(metricType),
                    onTap: {
                        coordinator.toggleMetric(metricType)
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
    
    // MARK: - Selection Summary
    
    private var selectionSummary: some View {
        MLCard(style: .filled, size: .small) {
            VStack(spacing: Spacing.sm) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(coordinator.canProceedFromMetricSelection() ? Colors.success : Colors.textTertiary)
                        .font(Typography.callout(.medium))
                    
                    Text("\(coordinator.selectedMetrics.count) of 3-5 metrics selected")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    Spacer()
                }
                
                if coordinator.selectedMetrics.count < 3 {
                    Text("Select at least \(3 - coordinator.selectedMetrics.count) more metrics to continue")
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                } else if coordinator.selectedMetrics.count >= 5 {
                    Text("You've selected the maximum number of metrics")
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                }
            }
        }
    }
}

// MARK: - Metric Selection Card

private struct OnboardingMetricCard: View {
    
    let metricType: MetricType
    let isSelected: Bool
    let onTap: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.md) {
                // Icon
                ZStack {
                    Circle()
                        .fill(isSelected ? Colors.color(for: metricType) : Colors.surfaceSecondary)
                        .frame(width: 60, height: 60)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isSelected ? Colors.color(for: metricType) : Colors.border,
                                    lineWidth: isSelected ? 3 : 1
                                )
                        )
                    
                    Image(systemName: metricType.iconName)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(isSelected ? Colors.onPrimary : Colors.textSecondary)
                }
                
                // Content
                VStack(spacing: Spacing.xs) {
                    Text(metricType.displayName)
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    
                    Text(shortDescription(for: metricType))
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                
                // Selection indicator
                if isSelected {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(Colors.success)
                            .font(Typography.caption1(.medium))
                        
                        Text("Selected")
                            .font(Typography.caption2(.medium))
                            .foregroundColor(Colors.success)
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity)
            .frame(height: 160)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusLG)
                    .fill(isSelected ? Colors.color(for: metricType).opacity(0.05) : Colors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusLG)
                            .strokeBorder(
                                isSelected ? Colors.color(for: metricType) : Colors.border,
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .animation(.easeInOut(duration: 0.1), value: isPressed)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            isPressed = pressing
        }, perform: {})
        .accessibilityLabel("\(metricType.displayName) metric")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityHint("Double tap to \(isSelected ? "deselect" : "select") this metric")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
    
    private func shortDescription(for type: MetricType) -> String {
        switch type {
        case .numeric:
            return "Track quantities like steps, water glasses"
        case .scale:
            return "Rate things on a scale like mood or energy"
        case .boolean:
            return "Simple yes/no tracking like exercise"
        case .text:
            return "Free-form notes and observations"
        case .duration:
            return "Track time spent on activities"
        case .photo:
            return "Visual tracking with photos"
        }
    }
}

// MARK: - Preview Support

#if DEBUG
struct MetricSelectionView_Previews: PreviewProvider {
    static var previews: some View {
        MetricSelectionView(
            coordinator: OnboardingCoordinator(
                guestRepository: MockGuestRepository(),
                navigationCoordinator: NavigationCoordinator()
            )
        )
        .previewDisplayName("Metric Selection")
        
        MetricSelectionView(
            coordinator: {
                let coordinator = OnboardingCoordinator(
                    guestRepository: MockGuestRepository(),
                    navigationCoordinator: NavigationCoordinator()
                )
                coordinator.selectedMetrics = Set(["NUMERIC", "SCALE", "BOOLEAN"])
                return coordinator
            }()
        )
        .previewDisplayName("With Selections")
    }
}

private class MockGuestRepository: GuestRepositoryProtocol {
    var currentSession: AnyPublisher<GuestSession?, Never> { Just(nil).eraseToAnyPublisher() }
    var metrics: AnyPublisher<[GuestMetric], Never> { Just([]).eraseToAnyPublisher() }
    var entries: AnyPublisher<[GuestEntry], Never> { Just([]).eraseToAnyPublisher() }
    var sessionStatus: AnyPublisher<SessionStatus, Never> { Just(.none).eraseToAnyPublisher() }
    
    func initializeSession() async throws -> GuestSession { GuestSession() }
    func getCurrentSession() async throws -> GuestSession? { nil }
    func extendSession(_ session: GuestSession) async throws -> GuestSession { session }
    func endCurrentSession() async throws { }
    func createMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func deleteMetric(_ metricId: String) async throws { }
    func getMetric(id: String) async throws -> GuestMetric? { nil }
    func getMetrics(includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry { entry }
    func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry { entry }
    func deleteEntry(_ entryId: String) async throws { }
    func getEntry(id: String) async throws -> GuestEntry? { nil }
    func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry] { [] }
    func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] { metrics }
    func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry] { entries }
    func deleteEntries(_ entryIds: [String]) async throws { }
    func exportGuestData() async throws -> GuestDataExport { GuestDataExport(session: GuestSession(), metrics: [], entries: []) }
    func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws { }
    func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int { 0 }
    func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? { nil }
    func getLatestEntries() async throws -> [String : GuestEntry] { [:] }
    func cleanupExpiredData() async throws -> Int { 0 }
    func getStorageUsage() async throws -> StorageUsage { StorageUsage(totalSize: 0, sessionSize: 0, metricsSize: 0, entriesSize: 0, sessionCount: 0, metricsCount: 0, entriesCount: 0, databaseFileSize: 0) }
    func optimizeStorage() async throws { }
}
#endif