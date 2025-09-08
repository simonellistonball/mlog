//
//  AppTabView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Main tab view for the mLog application
/// Provides the primary navigation structure with 4 main tabs
public struct AppTabView: View {
    
    // MARK: - Properties
    
    @StateObject private var navigationCoordinator = NavigationCoordinator()
    @StateObject private var appState = AppState.shared
    
    @State private var previousTab: AppTab = .log
    
    // MARK: - Environment
    
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    // MARK: - Body
    
    public var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                // iPad: Use sidebar navigation
                iPadNavigationView
            } else {
                // iPhone: Use tab view
                iPhoneTabView
            }
        }
        .environmentObject(navigationCoordinator)
        .onAppear {
            navigationCoordinator.handleAppLaunch()
        }
        .onOpenURL { url in
            navigationCoordinator.handleDeepLink(url)
        }
        // Handle widget actions
        .onContinueUserActivity("com.mlog.quicklog") { activity in
            if let metricId = activity.userInfo?["metricId"] as? String {
                navigationCoordinator.handleWidgetAction(.quickLog(metricId: metricId))
            }
        }
        .onContinueUserActivity("com.mlog.insights") { _ in
            navigationCoordinator.handleWidgetAction(.viewInsights)
        }
        .fullScreenCover(
            item: Binding<NavigationDestination?>(
                get: { navigationCoordinator.navigationState.presentedFullScreen },
                set: { _ in navigationCoordinator.navigationState.dismissFullScreen() }
            ),
            content: { destination in
                NavigationDestinationView(destination: destination)
            }
        )
        .sheet(
            item: Binding<NavigationDestination?>(
                get: { navigationCoordinator.navigationState.presentedSheet },
                set: { _ in navigationCoordinator.navigationState.dismissSheet() }
            ),
            content: { destination in
                NavigationDestinationView(destination: destination)
            }
        )
    }
    
    // MARK: - iPhone Tab View
    
    @ViewBuilder
    private var iPhoneTabView: some View {
        TabView(selection: Binding(
            get: { navigationCoordinator.navigationState.currentTab },
            set: { newTab in
                withAnimation(.easeInOut(duration: 0.2)) {
                    handleTabChange(from: navigationCoordinator.navigationState.currentTab, to: newTab)
                }
            }
        )) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                NavigationTabContainer(tab: tab)
                    .tabItem {
                        TabItemView(
                            tab: tab,
                            isSelected: navigationCoordinator.navigationState.currentTab == tab
                        )
                    }
                    .tag(tab)
            }
        }
        .accentColor(Colors.primary)
        .preferredColorScheme(colorSchemePreference)
        .animation(.easeInOut(duration: 0.3), value: navigationCoordinator.navigationState.currentTab)
    }
    
    // MARK: - iPad Navigation View
    
    @ViewBuilder
    private var iPadNavigationView: some View {
        NavigationSplitView(
            sidebar: {
                iPadSidebarView
            },
            detail: {
                NavigationTabContainer(tab: navigationCoordinator.navigationState.currentTab)
            }
        )
        .navigationSplitViewStyle(.balanced)
        .preferredColorScheme(colorSchemePreference)
    }
    
    @ViewBuilder
    private var iPadSidebarView: some View {
        List(selection: Binding(
            get: { navigationCoordinator.navigationState.currentTab },
            set: { newTab in
                if let newTab = newTab {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        handleTabChange(from: navigationCoordinator.navigationState.currentTab, to: newTab)
                    }
                }
            }
        )) {
            Section("Navigation") {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    NavigationLink(value: tab) {
                        HStack(spacing: Spacing.md) {
                            MLIcon(
                                tab.icon,
                                size: .medium,
                                color: navigationCoordinator.navigationState.currentTab == tab 
                                    ? Colors.primary 
                                    : Colors.textSecondary
                            )
                            
                            Text(tab.title)
                                .font(Typography.bodyMedium.font)
                                .foregroundColor(
                                    navigationCoordinator.navigationState.currentTab == tab
                                        ? Colors.textPrimary
                                        : Colors.textSecondary
                                )
                            
                            Spacer()
                        }
                        .padding(.vertical, Spacing.xs)
                    }
                    .listRowBackground(
                        navigationCoordinator.navigationState.currentTab == tab
                            ? Colors.primary.opacity(0.1)
                            : Color.clear
                    )
                }
            }
            
            Section("Settings") {
                NavigationLink {
                    EmptyView() // Settings will be implemented later
                } label: {
                    HStack(spacing: Spacing.md) {
                        MLIcon.settings(color: Colors.textSecondary)
                        Text("Settings")
                            .font(Typography.bodyMedium.font)
                            .foregroundColor(Colors.textSecondary)
                        Spacer()
                    }
                    .padding(.vertical, Spacing.xs)
                }
            }
        }
        .listStyle(SidebarListStyle())
        .navigationTitle("mLog")
        .navigationBarTitleDisplayMode(.large)
    }
    
    // MARK: - Helper Methods
    
    private func handleTabChange(from oldTab: AppTab, to newTab: AppTab) {
        // Log tab change for analytics
        Logger.shared.info("Tab changed from \(oldTab.rawValue) to \(newTab.rawValue)")
        
        // Handle tab-specific logic
        switch newTab {
        case .log:
            // Prepare logging view
            break
        case .insights:
            // Refresh insights data if needed
            break
        case .metrics:
            // Load metrics if needed
            break
        case .settings:
            // Prepare settings view
            break
        }
        
        previousTab = oldTab
        navigationCoordinator.navigationState.switchTab(to: newTab)
        
        // Haptic feedback for tab changes
        let impact = UIImpactFeedbackGenerator(style: .light)
        impact.impactOccurred()
    }
    
    private var colorSchemePreference: ColorScheme? {
        switch appState.appTheme {
        case .light:
            return .light
        case .dark:
            return .dark
        case .system:
            return nil
        }
    }
}

// MARK: - Tab Item View

private struct TabItemView: View {
    let tab: AppTab
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: Spacing.xs) {
            MLIcon(
                tab.icon,
                size: .medium,
                color: isSelected ? Colors.primary : Colors.textTertiary
            )
            
            Text(tab.title)
                .font(Typography.captionMedium.font)
                .foregroundColor(isSelected ? Colors.primary : Colors.textTertiary)
        }
        .scaleEffect(isSelected ? 1.05 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}

// MARK: - Navigation Tab Container

private struct NavigationTabContainer: View {
    let tab: AppTab
    
    @EnvironmentObject private var navigationCoordinator: NavigationCoordinator
    
    var body: some View {
        NavigationStackView(tab: tab) {
            switch tab {
            case .log:
                LogTabView()
            case .insights:
                InsightsTabView()
            case .metrics:
                MetricsTabView()
            case .settings:
                SettingsTabView()
            }
        }
    }
}

// MARK: - Tab Content Views (Placeholders)

private struct LogTabView: View {
    var body: some View {
        VStack(spacing: Spacing.xl) {
            MLIcon.add(size: .xxlarge)
            
            Text("Quick Log")
                .font(Typography.headlineLarge.font)
                .foregroundColor(Colors.textPrimary)
            
            Text("Tap to start logging your metrics")
                .font(Typography.bodyMedium.font)
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .navigationTitle("Log")
        .navigationBarTitleDisplayMode(.large)
    }
}

private struct InsightsTabView: View {
    var body: some View {
        VStack(spacing: Spacing.xl) {
            MLIcon("chart.line.uptrend.xyaxis", size: .xxlarge, color: Colors.primary)
            
            Text("Insights")
                .font(Typography.headlineLarge.font)
                .foregroundColor(Colors.textPrimary)
            
            Text("View your progress and trends")
                .font(Typography.bodyMedium.font)
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .navigationTitle("Insights")
        .navigationBarTitleDisplayMode(.large)
    }
}

private struct MetricsTabView: View {
    var body: some View {
        VStack(spacing: Spacing.xl) {
            MLIcon("list.bullet.clipboard", size: .xxlarge, color: Colors.primary)
            
            Text("Metrics")
                .font(Typography.headlineLarge.font)
                .foregroundColor(Colors.textPrimary)
            
            Text("Manage your tracking metrics")
                .font(Typography.bodyMedium.font)
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .navigationTitle("Metrics")
        .navigationBarTitleDisplayMode(.large)
    }
}

private struct SettingsTabView: View {
    var body: some View {
        VStack(spacing: Spacing.xl) {
            MLIcon.settings(size: .xxlarge)
            
            Text("Settings")
                .font(Typography.headlineLarge.font)
                .foregroundColor(Colors.textPrimary)
            
            Text("Customize your mLog experience")
                .font(Typography.bodyMedium.font)
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
    }
}

// MARK: - Navigation Destination Conformance

extension NavigationDestination: Identifiable {
    public var id: String {
        switch self {
        case .onboarding:
            return "onboarding"
        case .guestDashboard:
            return "guest_dashboard"
        case .logging:
            return "logging"
        case .analytics:
            return "analytics"
        case .settings:
            return "settings"
        case .metricDetail(let id):
            return "metric_\(id)"
        case .entryDetail(let id):
            return "entry_\(id)"
        }
    }
}

// MARK: - Preview

#if DEBUG
struct AppTabView_Previews: PreviewProvider {
    static var previews: some View {
        AppTabView()
            .previewDisplayName("iPhone")
            .previewDevice("iPhone 15 Pro")
        
        AppTabView()
            .previewDisplayName("iPad")
            .previewDevice("iPad Pro (12.9-inch) (6th generation)")
            .previewInterfaceOrientation(.landscapeLeft)
    }
}
#endif