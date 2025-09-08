//
//  mLogApp.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

@main
struct mLogApp: App {
    
    // MARK: - Properties
    
    @StateObject private var appState = AppState.shared
    @StateObject private var navigationCoordinator = NavigationCoordinator()
    
    // MARK: - Scene
    
    var body: some Scene {
        WindowGroup {
            AppTabView()
                .environmentObject(appState)
                .environmentObject(navigationCoordinator)
                .onAppear {
                    setupAppearance()
                    handleAppLaunch()
                }
                .onOpenURL { url in
                    navigationCoordinator.handleDeepLink(url)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                    handleAppWillEnterForeground()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                    handleAppDidEnterBackground()
                }
        }
    }
    
    // MARK: - App Lifecycle
    
    private func setupAppearance() {
        // Configure global navigation bar appearance
        setupNavigationBarAppearance()
        
        // Configure tab bar appearance
        setupTabBarAppearance()
        
        Logger.shared.info("App appearance configured")
    }
    
    private func handleAppLaunch() {
        Logger.shared.info("mLog app launched - Version: \(appState.appVersion)")
        
        // Handle app update if needed
        if appState.wasAppUpdated {
            Logger.shared.info("App was updated from previous version")
            appState.markAppUpdateHandled()
        }
        
        // Initialize navigation
        navigationCoordinator.handleAppLaunch()
        
        // Track app launch for analytics (when implemented)
        // AnalyticsService.track("app_launch", parameters: [
        //     "version": appState.appVersion,
        //     "build": appState.buildNumber,
        //     "is_first_launch": appState.isFirstLaunch
        // ])
    }
    
    private func handleAppWillEnterForeground() {
        Logger.shared.info("App will enter foreground")
        
        // Restore navigation state if needed
        navigationCoordinator.restoreNavigationState()
        
        // Update app state
        appState.setLowPowerMode(ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
    
    private func handleAppDidEnterBackground() {
        Logger.shared.info("App did enter background")
        
        // Save navigation state
        navigationCoordinator.saveNavigationState()
    }
    
    // MARK: - Appearance Configuration
    
    private func setupNavigationBarAppearance() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Colors.surface)
        appearance.shadowColor = UIColor(Colors.border.opacity(0.3))
        
        appearance.titleTextAttributes = [
            .foregroundColor: UIColor(Colors.textPrimary),
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        
        appearance.largeTitleTextAttributes = [
            .foregroundColor: UIColor(Colors.textPrimary),
            .font: UIFont.systemFont(ofSize: 34, weight: .bold)
        ]
        
        // Set button appearance
        appearance.buttonAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor(Colors.primary)
        ]
        
        appearance.doneButtonAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor(Colors.primary),
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
        
        // Set tint color for navigation items
        UINavigationBar.appearance().tintColor = UIColor(Colors.primary)
    }
    
    private func setupTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Colors.surface)
        appearance.shadowColor = UIColor(Colors.border.opacity(0.3))
        
        // Normal state
        appearance.stackedLayoutAppearance.normal.iconColor = UIColor(Colors.textTertiary)
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor(Colors.textTertiary),
            .font: UIFont.systemFont(ofSize: 10, weight: .medium)
        ]
        
        // Selected state
        appearance.stackedLayoutAppearance.selected.iconColor = UIColor(Colors.primary)
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: UIColor(Colors.primary),
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold)
        ]
        
        // Compact layout (for smaller devices)
        appearance.compactInlineLayoutAppearance.normal.iconColor = UIColor(Colors.textTertiary)
        appearance.compactInlineLayoutAppearance.selected.iconColor = UIColor(Colors.primary)
        
        UITabBar.appearance().standardAppearance = appearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
}