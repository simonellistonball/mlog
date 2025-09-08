//
//  NavigationDestinationView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Central view router for all navigation destinations
/// Maps NavigationDestination cases to their corresponding views
public struct NavigationDestinationView: View {
    
    // MARK: - Properties
    
    private let destination: NavigationDestination
    
    @EnvironmentObject private var navigationCoordinator: NavigationCoordinator
    @StateObject private var appState = AppState.shared
    
    // MARK: - State
    
    @State private var isLoading = false
    @State private var hasAppeared = false
    
    // MARK: - Initialization
    
    public init(destination: NavigationDestination) {
        self.destination = destination
    }
    
    // MARK: - Body
    
    public var body: some View {
        ZStack {
            if isLoading {
                loadingView
            } else {
                destinationContent
            }
        }
        .navigationBarTitleDisplayMode(navigationBarStyle)
        .navigationBarBackButtonHidden(false)
        .toolbar {
            navigationToolbar
        }
        .onAppear {
            handleViewAppearance()
        }
        .onDisappear {
            handleViewDisappearance()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
    }
    
    // MARK: - Destination Content
    
    @ViewBuilder
    private var destinationContent: some View {
        switch destination {
        case .onboarding:
            OnboardingView()
            
        case .guestDashboard:
            GuestDashboardView()
            
        case .logging:
            LoggingView()
            
        case .analytics:
            AnalyticsView()
            
        case .settings:
            SettingsView()
            
        case .metricDetail(let metricId):
            PlaceholderMetricDetailView(metricId: metricId)
            
        case .entryDetail(let entryId):
            PlaceholderEntryDetailView(entryId: entryId)
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        MLLoadingView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Colors.background)
    }
    
    // MARK: - Navigation Bar Configuration
    
    private var navigationBarStyle: NavigationBarItem.TitleDisplayMode {
        switch destination {
        case .onboarding:
            return .inline
        case .guestDashboard, .analytics:
            return .large
        case .logging, .settings:
            return .large
        case .metricDetail(_), .entryDetail(_):
            return .inline
        }
    }
    
    @ToolbarContentBuilder  
    private var navigationToolbar: some ToolbarContent {
        // Simplified toolbar to avoid type-checking timeout
        ToolbarItem(placement: .navigationBarTrailing) {
            Button("") {
                // Empty button
            }
            .opacity(0)
        }
    }
    
    private var dashboardToolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            MLIconButton(icon: .settings()) {
                navigationCoordinator.navigationState.navigate(to: .settings)
            }
        }
    }
    
    private var settingsToolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            MLIconButton(icon: .close()) {
                navigationCoordinator.navigationState.navigateBack()
            }
        }
    }
    
    private func metricDetailToolbar(_ metricId: String) -> some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            MLIconButton(icon: .edit()) {
                // Edit metric action
                handleMetricEdit(metricId: metricId)
            }
            
            MLIconButton(icon: .share()) {
                // Share metric action  
                handleMetricShare(metricId: metricId)
            }
        }
    }
    
    private func entryDetailToolbar(_ entryId: String) -> some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            MLIconButton(icon: .edit()) {
                // Edit entry action
                handleEntryEdit(entryId: entryId)
            }
            
            MLIconButton(icon: .share()) {
                // Share entry action
                handleEntryShare(entryId: entryId)
            }
        }
    }
    
    // MARK: - Accessibility
    
    private var accessibilityLabel: String {
        switch destination {
        case .onboarding:
            return "Onboarding screen"
        case .guestDashboard:
            return "Guest dashboard"
        case .logging:
            return "Logging screen"
        case .analytics:
            return "Analytics screen"
        case .settings:
            return "Settings screen"
        case .metricDetail(_):
            return "Metric details"
        case .entryDetail(_):
            return "Entry details"
        }
    }
    
    // MARK: - View Lifecycle
    
    private func handleViewAppearance() {
        guard !hasAppeared else { return }
        hasAppeared = true
        
        // Log navigation event
        Logger.shared.info("Navigated to: \(destination.id)")
        
        // Handle destination-specific appearance logic
        switch destination {
        case .onboarding:
            // Track onboarding step
            break
            
        case .guestDashboard:
            // Load dashboard data
            loadDashboardData()
            
        case .logging:
            // Prepare logging interface
            break
            
        case .analytics:
            // Load analytics data
            loadAnalyticsData()
            
        case .settings:
            // Load settings data
            break
            
        case .metricDetail(let metricId):
            // Load metric details
            loadMetricDetails(metricId: metricId)
            
        case .entryDetail(let entryId):
            // Load entry details
            loadEntryDetails(entryId: entryId)
        }
    }
    
    private func handleViewDisappearance() {
        // Handle cleanup or state saving if needed
        Logger.shared.debug("Left destination: \(destination.id)")
    }
    
    // MARK: - Data Loading
    
    private func loadDashboardData() {
        isLoading = true
        
        // Simulate loading dashboard data
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isLoading = false
        }
    }
    
    private func loadAnalyticsData() {
        isLoading = true
        
        // Load analytics data
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isLoading = false
        }
    }
    
    private func loadMetricDetails(metricId: String) {
        isLoading = true
        
        // Load specific metric data
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isLoading = false
        }
    }
    
    private func loadEntryDetails(entryId: String) {
        isLoading = true
        
        // Load specific entry data
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isLoading = false
        }
    }
    
    // MARK: - Action Handlers
    
    private func handleMetricEdit(metricId: String) {
        // Handle metric editing
        Logger.shared.info("Edit metric: \(metricId)")
        // Implementation will be added with metric editing features
    }
    
    private func handleMetricShare(metricId: String) {
        // Handle metric sharing
        Logger.shared.info("Share metric: \(metricId)")
        // Implementation will be added with sharing features
    }
    
    private func handleEntryEdit(entryId: String) {
        // Handle entry editing
        Logger.shared.info("Edit entry: \(entryId)")
        // Implementation will be added with entry editing features
    }
    
    private func handleEntryShare(entryId: String) {
        // Handle entry sharing
        Logger.shared.info("Share entry: \(entryId)")
        // Implementation will be added with sharing features
    }
}

// MARK: - Placeholder Views

// These are placeholder views that will be replaced with actual implementations

private struct OnboardingView: View {
    var body: some View {
        VStack(spacing: Spacing.xl) {
            MLIcon("hand.wave.fill", size: .xxlarge, color: Colors.primary)
            
            Text("Welcome to mLog!")
                .font(Typography.largeTitle(.bold))
                .foregroundColor(Colors.textPrimary)
            
            Text("Let's get you started with tracking your life metrics")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.xl)
        }
        .padding()
        .navigationTitle("Welcome")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct GuestDashboardView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                MLCard {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Quick Start")
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text("Create your first metric to start tracking")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                .padding(.horizontal)
                
                Spacer()
            }
        }
        .navigationTitle("Dashboard")
    }
}

private struct LoggingView: View {
    var body: some View {
        VStack(spacing: Spacing.xl) {
            MLIcon.add(size: .xxlarge)
            
            Text("Quick Log")
                .font(Typography.largeTitle(.bold))
                .foregroundColor(Colors.textPrimary)
            
            Text("Select a metric to log an entry")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .navigationTitle("Log Entry")
    }
}

private struct AnalyticsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                MLCard {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Analytics Overview")
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text("View your progress and insights here")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                .padding(.horizontal)
                
                Spacer()
            }
        }
        .navigationTitle("Analytics")
    }
}

private struct SettingsView: View {
    @StateObject private var appState = AppState.shared
    
    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $appState.appTheme) {
                    ForEach(AppTheme.allCases, id: \.self) { theme in
                        Text(theme.displayName).tag(theme)
                    }
                }
            }
            
            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text(appState.appVersion)
                        .foregroundColor(Colors.textSecondary)
                }
            }
        }
        .navigationTitle("Settings")
    }
}

private struct PlaceholderMetricDetailView: View {
    let metricId: String
    
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                MLCard {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Metric Details")
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text("Metric ID: \(metricId)")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                .padding(.horizontal)
                
                Spacer()
            }
        }
        .navigationTitle("Metric")
    }
}

private struct PlaceholderEntryDetailView: View {
    let entryId: String
    
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                MLCard {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Entry Details")
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text("Entry ID: \(entryId)")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                .padding(.horizontal)
                
                Spacer()
            }
        }
        .navigationTitle("Entry")
    }
}

// MARK: - Preview Support

#if DEBUG
struct NavigationDestinationView_Previews: PreviewProvider {
    
    @StateObject static var coordinator = NavigationCoordinator()
    
    static var previews: some View {
        Group {
            NavigationView {
                NavigationDestinationView(destination: .guestDashboard)
            }
            .environmentObject(coordinator)
            .previewDisplayName("Guest Dashboard")
            
            NavigationView {
                NavigationDestinationView(destination: .metricDetail("sample-metric"))
            }
            .environmentObject(coordinator)
            .previewDisplayName("Metric Detail")
            
            NavigationView {
                NavigationDestinationView(destination: .settings)
            }
            .environmentObject(coordinator)
            .previewDisplayName("Settings")
        }
    }
}
#endif