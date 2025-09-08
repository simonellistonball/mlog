//
//  OnboardingContainerView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Main container for the onboarding flow
public struct OnboardingContainerView: View {
    
    @StateObject private var coordinator: OnboardingCoordinator
    @State private var showingSkipAlert = false
    
    public init(
        guestRepository: GuestRepositoryProtocol,
        navigationCoordinator: NavigationCoordinator
    ) {
        self._coordinator = StateObject(wrappedValue: OnboardingCoordinator(
            guestRepository: guestRepository,
            navigationCoordinator: navigationCoordinator
        ))
    }
    
    public var body: some View {
        ZStack {
            // Background
            Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Progress indicator
                progressBar
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.sm)
                
                // Content
                contentView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                // Navigation buttons
                navigationButtons
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.lg)
            }
        }
        .navigationBarHidden(true)
        .alert("Skip Onboarding", isPresented: $showingSkipAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Skip", role: .destructive) {
                coordinator.skipOnboarding()
            }
        } message: {
            Text("Are you sure you want to skip the setup? You can always add metrics later in Settings.")
        }
        .onAppear {
            coordinator.trackStepViewed(coordinator.currentStep)
        }
        .onChange(of: coordinator.currentStep) { step in
            coordinator.trackStepViewed(step)
        }
    }
    
    // MARK: - Progress Bar
    
    private var progressBar: some View {
        VStack(spacing: Spacing.sm) {
            HStack {
                Text("Step \(coordinator.currentStep.rawValue + 1) of \(OnboardingCoordinator.Step.allCases.count)")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textSecondary)
                
                Spacer()
                
                Button("Skip") {
                    showingSkipAlert = true
                }
                .font(Typography.callout(.medium))
                .foregroundColor(Colors.primary)
            }
            
            ProgressView(value: coordinator.progress)
                .progressViewStyle(LinearProgressViewStyle(tint: Colors.primary))
                .scaleEffect(y: 2.0, anchor: .center)
                .animation(.easeInOut(duration: 0.3), value: coordinator.progress)
        }
    }
    
    // MARK: - Content View
    
    @ViewBuilder
    private var contentView: some View {
        switch coordinator.currentStep {
        case .welcome:
            WelcomeView()
        case .metricSelection:
            MetricSelectionView(coordinator: coordinator)
        case .firstLog:
            FirstLogView(coordinator: coordinator)
        case .completion:
            CompletionView()
        }
    }
    
    // MARK: - Navigation Buttons
    
    private var navigationButtons: some View {
        HStack(spacing: Spacing.md) {
            // Back button
            if coordinator.canGoPrevious {
                MLButton.tertiary("Back", icon: "chevron.left") {
                    coordinator.goToPrevious()
                }
                .frame(width: 100)
            } else {
                Spacer()
                    .frame(width: 100)
            }
            
            Spacer()
            
            // Next button
            MLButton.primary(
                coordinator.currentStep == .completion ? "Get Started" : "Next",
                isDisabled: !coordinator.canGoNext
            ) {
                coordinator.goToNext()
            }
            .frame(width: 140)
        }
    }
}

// MARK: - Welcome View

private struct WelcomeView: View {
    
    @State private var animateTitle = false
    @State private var animateSubtitle = false
    @State private var animateFeatures = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                Spacer()
                    .frame(height: Spacing.xxl)
                
                // App icon and title
                VStack(spacing: Spacing.lg) {
                    // App icon with animation
                    RoundedRectangle(cornerRadius: Spacing.radiusXL)
                        .fill(
                            LinearGradient(
                                colors: [Colors.primary, Colors.secondary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 120, height: 120)
                        .overlay(
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 60, weight: .medium))
                                .foregroundColor(Colors.onPrimary)
                        )
                        .scaleEffect(animateTitle ? 1.0 : 0.8)
                        .animation(.spring(response: 0.8, dampingFraction: 0.6), value: animateTitle)
                    
                    // Title
                    Text("Welcome to mLog")
                        .font(Typography.largeTitle(.bold))
                        .foregroundColor(Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .opacity(animateTitle ? 1.0 : 0.0)
                        .offset(y: animateTitle ? 0 : 20)
                        .animation(.easeOut(duration: 0.6).delay(0.2), value: animateTitle)
                    
                    // Subtitle
                    Text("Track what matters to you with beautiful, simple logging")
                        .font(Typography.title3(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Spacing.lg)
                        .opacity(animateSubtitle ? 1.0 : 0.0)
                        .offset(y: animateSubtitle ? 0 : 20)
                        .animation(.easeOut(duration: 0.6).delay(0.4), value: animateSubtitle)
                }
                
                // Feature highlights
                VStack(spacing: Spacing.lg) {
                    FeatureRow(
                        icon: "chart.bar.fill",
                        title: "Beautiful Insights",
                        description: "Visualize your patterns with elegant charts"
                    )
                    
                    FeatureRow(
                        icon: "lock.fill",
                        title: "Private & Secure",
                        description: "Your data stays on your device"
                    )
                    
                    FeatureRow(
                        icon: "timer",
                        title: "Quick & Easy",
                        description: "Log entries in seconds with smart shortcuts"
                    )
                }
                .opacity(animateFeatures ? 1.0 : 0.0)
                .offset(y: animateFeatures ? 0 : 30)
                .animation(.easeOut(duration: 0.8).delay(0.6), value: animateFeatures)
                
                Spacer()
            }
        }
        .onAppear {
            animateTitle = true
            animateSubtitle = true
            animateFeatures = true
        }
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: Spacing.lg) {
            // Icon
            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                .fill(Colors.primary.opacity(0.1))
                .frame(width: 50, height: 50)
                .overlay(
                    Image(systemName: icon)
                        .font(Typography.title3(.semibold))
                        .foregroundColor(Colors.primary)
                )
            
            // Content
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Text(description)
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.textSecondary)
            }
            
            Spacer()
        }
        .padding(.horizontal, Spacing.lg)
    }
}

// MARK: - Completion View

private struct CompletionView: View {
    
    @State private var animateSuccess = false
    @State private var animateContent = false
    
    var body: some View {
        VStack(spacing: Spacing.xl) {
            Spacer()
            
            // Success animation
            VStack(spacing: Spacing.lg) {
                // Animated checkmark
                ZStack {
                    Circle()
                        .fill(Colors.success)
                        .frame(width: 120, height: 120)
                        .scaleEffect(animateSuccess ? 1.0 : 0.8)
                        .animation(.spring(response: 0.6, dampingFraction: 0.6), value: animateSuccess)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 60, weight: .bold))
                        .foregroundColor(Colors.onSuccess)
                        .scaleEffect(animateSuccess ? 1.0 : 0.0)
                        .animation(.spring(response: 0.8, dampingFraction: 0.5).delay(0.2), value: animateSuccess)
                }
                
                // Content
                VStack(spacing: Spacing.md) {
                    Text("You're All Set!")
                        .font(Typography.largeTitle(.bold))
                        .foregroundColor(Colors.textPrimary)
                        .multilineTextAlignment(.center)
                    
                    Text("Welcome to your personal tracking journey. Start logging your metrics and discover insights about yourself.")
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Spacing.lg)
                }
                .opacity(animateContent ? 1.0 : 0.0)
                .offset(y: animateContent ? 0 : 20)
                .animation(.easeOut(duration: 0.6).delay(0.4), value: animateContent)
            }
            
            Spacer()
        }
        .onAppear {
            animateSuccess = true
            animateContent = true
        }
    }
}

// MARK: - Preview Support

#if DEBUG
struct OnboardingContainerView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingContainerView(
            guestRepository: MockGuestRepository(),
            navigationCoordinator: NavigationCoordinator()
        )
        .previewDisplayName("Onboarding Flow")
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