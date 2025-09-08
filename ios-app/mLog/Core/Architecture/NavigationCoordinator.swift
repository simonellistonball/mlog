//
//  NavigationCoordinator.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import SwiftUI
import Combine

// MARK: - Navigation Destination

/// Enum representing all possible navigation destinations in the app
public enum NavigationDestination: Hashable {
    case onboarding
    case guestDashboard
    case logging
    case analytics
    case settings
    case metricDetail(String)
    case entryDetail(String)
    
    public var routeId: String {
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
    
    /// Create NavigationDestination from string ID (for state restoration)
    public static func fromId(_ id: String) -> NavigationDestination? {
        if id.hasPrefix("metric_") {
            let metricId = String(id.dropFirst(7)) // Remove "metric_" prefix
            return .metricDetail(metricId)
        } else if id.hasPrefix("entry_") {
            let entryId = String(id.dropFirst(6)) // Remove "entry_" prefix
            return .entryDetail(entryId)
        } else {
            switch id {
            case "onboarding":
                return .onboarding
            case "guest_dashboard":
                return .guestDashboard
            case "logging":
                return .logging
            case "analytics":
                return .analytics
            case "settings":
                return .settings
            default:
                return nil
            }
        }
    }
}

// MARK: - Navigation State

/// Observable navigation state for the entire app
@MainActor
public final class NavigationState: ObservableObject {
    
    @Published public var currentTab: AppTab = .log
    @Published public var navigationPath: [NavigationDestination] = []
    @Published public var presentedSheet: NavigationDestination?
    @Published public var presentedFullScreen: NavigationDestination?
    
    public func navigate(to destination: NavigationDestination) {
        navigationPath.append(destination)
    }
    
    public func navigateBack() {
        if !navigationPath.isEmpty {
            navigationPath.removeLast()
        }
    }
    
    public func navigateToRoot() {
        navigationPath.removeAll()
    }
    
    public func presentSheet(_ destination: NavigationDestination) {
        presentedSheet = destination
    }
    
    public func presentFullScreen(_ destination: NavigationDestination) {
        presentedFullScreen = destination
    }
    
    public func dismissSheet() {
        presentedSheet = nil
    }
    
    public func dismissFullScreen() {
        presentedFullScreen = nil
    }
    
    public func switchTab(to tab: AppTab) {
        currentTab = tab
        navigationPath.removeAll() // Clear navigation stack when switching tabs
    }
}

// MARK: - App Tab

/// Enum representing the main app tabs
public enum AppTab: String, CaseIterable {
    case log = "log"
    case insights = "insights" 
    case metrics = "metrics"
    case settings = "settings"
    
    public var title: String {
        switch self {
        case .log:
            return "Log"
        case .insights:
            return "Insights"
        case .metrics:
            return "Metrics"
        case .settings:
            return "Settings"
        }
    }
    
    public var icon: String {
        switch self {
        case .log:
            return "plus.circle"
        case .insights:
            return "chart.line.uptrend.xyaxis"
        case .metrics:
            return "list.bullet.clipboard"
        case .settings:
            return "gearshape"
        }
    }
}

// MARK: - Navigation Coordinator

/// Coordinator responsible for all navigation logic in the app
@MainActor
public final class NavigationCoordinator: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published public var navigationState = NavigationState()
    
    // MARK: - Private Properties
    
    private var cancellables = Set<AnyCancellable>()
    private let userDefaults = UserDefaults.standard
    
    // MARK: - UserDefaults Keys
    
    private enum Keys {
        static let navigationState = "navigationState"
        static let currentTab = "currentTab"
        static let navigationPath = "navigationPath"
        static let lastDeepLink = "lastDeepLink"
    }
    
    // MARK: - Initialization
    
    public init() {
        setupDeepLinking()
        setupStateRestoration()
        loadPersistedState()
    }
    
    // MARK: - Navigation Actions
    
    public func handleAppLaunch() {
        Task {
            await handleAppLaunchAsync()
        }
    }
    
    @MainActor
    private func handleAppLaunchAsync() async {
        // Determine initial navigation state based on user status and existing data
        let hasCompletedOnboarding = AppState.shared.hasCompletedGuestOnboarding
        let hasExistingData = await AppState.shared.hasExistingData()
        
        if hasCompletedOnboarding && hasExistingData {
            // User has completed onboarding AND has data - go to main app
            navigationState.switchTab(to: .log)
        } else {
            // Either first time user or no data exists - show onboarding
            navigationState.presentFullScreen(.onboarding)
        }
    }
    
    public func handleDeepLink(_ url: URL) {
        Logger.shared.info("Handling deep link: \(url.absoluteString)")
        
        // Store last deep link for debugging/analytics
        userDefaults.set(url.absoluteString, forKey: Keys.lastDeepLink)
        
        // Parse deep link and navigate accordingly
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            Logger.shared.warning("Invalid deep link format: \(url.absoluteString)")
            return
        }
        
        // Handle different URL schemes
        switch url.scheme {
        case "mlog":
            handleCustomSchemeDeepLink(components)
        case "https", "http":
            handleUniversalLink(components)
        default:
            Logger.shared.warning("Unsupported URL scheme: \(url.scheme ?? "nil")")
        }
    }
    
    private func handleCustomSchemeDeepLink(_ components: URLComponents) {
        guard let host = components.host else {
            Logger.shared.warning("No host in custom scheme deep link")
            return
        }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            switch host {
            case "log":
                navigationState.switchTab(to: .log)
                handleLogDeepLink(components)
                
            case "insights", "analytics":
                navigationState.switchTab(to: .insights)
                handleInsightsDeepLink(components)
                
            case "metrics":
                navigationState.switchTab(to: .metrics)
                handleMetricsDeepLink(components)
                
            case "settings":
                navigationState.switchTab(to: .settings)
                handleSettingsDeepLink(components)
                
            case "metric":
                handleMetricDetailDeepLink(components)
                
            case "entry":
                handleEntryDetailDeepLink(components)
                
            default:
                Logger.shared.warning("Unknown deep link host: \(host)")
                fallbackToDefaultTab()
            }
        }
    }
    
    private func handleUniversalLink(_ components: URLComponents) {
        // Handle universal links (https://mlog.app/...)
        let pathComponents = components.path.components(separatedBy: "/").filter({ !$0.isEmpty })
        guard !pathComponents.isEmpty else {
            fallbackToDefaultTab()
            return
        }
        
        guard let firstPath = pathComponents.first else {
            fallbackToDefaultTab()
            return
        }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            switch firstPath {
            case "log":
                navigationState.switchTab(to: .log)
            case "insights":
                navigationState.switchTab(to: .insights)
            case "metrics":
                navigationState.switchTab(to: .metrics)
            case "settings":
                navigationState.switchTab(to: .settings)
            case "metric":
                if pathComponents.count > 1 {
                    let metricId = pathComponents[1]
                    navigationState.switchTab(to: .metrics)
                    navigationState.navigate(to: .metricDetail(metricId))
                }
            case "entry":
                if pathComponents.count > 1 {
                    let entryId = pathComponents[1]
                    navigationState.switchTab(to: .log)
                    navigationState.navigate(to: .entryDetail(entryId))
                }
            default:
                Logger.shared.warning("Unknown universal link path: \(firstPath)")
                fallbackToDefaultTab()
            }
        }
    }
    
    private func handleLogDeepLink(_ components: URLComponents) {
        if let metricId = components.queryItems?.first(where: { $0.name == "metric" })?.value {
            navigationState.navigate(to: .metricDetail(metricId))
        }
    }
    
    private func handleInsightsDeepLink(_ components: URLComponents) {
        // Handle insights-specific deep linking
        if let _ = components.queryItems?.first(where: { $0.name == "analytics" })?.value {
            navigationState.navigate(to: .analytics)
        }
    }
    
    private func handleMetricsDeepLink(_ components: URLComponents) {
        // Handle metrics-specific deep linking
        if let metricId = components.queryItems?.first(where: { $0.name == "id" })?.value {
            navigationState.navigate(to: .metricDetail(metricId))
        }
    }
    
    private func handleSettingsDeepLink(_ components: URLComponents) {
        // Handle settings-specific deep linking
        // Could navigate to specific settings sections in the future
    }
    
    private func handleMetricDetailDeepLink(_ components: URLComponents) {
        guard let metricId = components.path.components(separatedBy: "/").last,
              !metricId.isEmpty else {
            Logger.shared.warning("No metric ID in metric detail deep link")
            fallbackToDefaultTab()
            return
        }
        
        navigationState.switchTab(to: .metrics)
        navigationState.navigate(to: .metricDetail(metricId))
    }
    
    private func handleEntryDetailDeepLink(_ components: URLComponents) {
        guard let entryId = components.path.components(separatedBy: "/").last,
              !entryId.isEmpty else {
            Logger.shared.warning("No entry ID in entry detail deep link")
            fallbackToDefaultTab()
            return
        }
        
        navigationState.switchTab(to: .log)
        navigationState.navigate(to: .entryDetail(entryId))
    }
    
    private func fallbackToDefaultTab() {
        navigationState.switchTab(to: .log)
    }
    
    public func handleWidgetAction(_ action: WidgetAction) {
        switch action {
        case .quickLog(let metricId):
            navigationState.switchTab(to: .log)
            // Quick log implementation will be added in logging phase
            
        case .viewInsights:
            navigationState.switchTab(to: .insights)
            
        case .openMetric(let metricId):
            navigationState.switchTab(to: .metrics)
            navigationState.navigate(to: .metricDetail(metricId))
        }
    }
    
    // MARK: - State Management
    
    public func saveNavigationState() {
        do {
            // Save current tab
            userDefaults.set(navigationState.currentTab.rawValue, forKey: Keys.currentTab)
            
            // Save navigation path as codable data
            let pathData = try JSONEncoder().encode(navigationState.navigationPath.map { $0.id })
            userDefaults.set(pathData, forKey: Keys.navigationPath)
            
            Logger.shared.debug("Navigation state saved")
        } catch {
            Logger.shared.error("Failed to save navigation state: \(error)")
        }
    }
    
    public func restoreNavigationState() {
        // Restore current tab
        if let tabRawValue = userDefaults.string(forKey: Keys.currentTab),
           let tab = AppTab(rawValue: tabRawValue) {
            navigationState.currentTab = tab
        }
        
        // Restore navigation path
        if let pathData = userDefaults.data(forKey: Keys.navigationPath) {
            do {
                let pathIds = try JSONDecoder().decode([String].self, from: pathData)
                navigationState.navigationPath = pathIds.compactMap { id in
                    NavigationDestination.fromId(id)
                }
                Logger.shared.debug("Navigation state restored with \(pathIds.count) path items")
            } catch {
                Logger.shared.error("Failed to restore navigation path: \(error)")
            }
        }
    }
    
    public func clearNavigationState() {
        userDefaults.removeObject(forKey: Keys.currentTab)
        userDefaults.removeObject(forKey: Keys.navigationPath)
        userDefaults.removeObject(forKey: Keys.lastDeepLink)
        Logger.shared.debug("Navigation state cleared")
    }
    
    // MARK: - Private Methods
    
    private func setupDeepLinking() {
        // Deep linking setup
        Logger.shared.info("Deep linking initialized")
    }
    
    private func setupStateRestoration() {
        // Monitor navigation state changes and auto-save
        navigationState.$currentTab
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.saveNavigationState()
            }
            .store(in: &cancellables)
        
        navigationState.$navigationPath
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.saveNavigationState()
            }
            .store(in: &cancellables)
        
        Logger.shared.info("State restoration monitoring enabled")
    }
    
    private func loadPersistedState() {
        // Only restore state if not first launch and not in debug mode
        guard !AppState.shared.isFirstLaunch else {
            Logger.shared.debug("Skipping state restoration for first launch")
            return
        }
        
        #if DEBUG
        // In debug mode, allow clearing state for testing
        if ProcessInfo.processInfo.arguments.contains("--reset-navigation") {
            clearNavigationState()
            return
        }
        #endif
        
        restoreNavigationState()
    }
    
    // MARK: - Navigation Utilities
    
    /// Generate deep link URL for current navigation state
    public func getCurrentDeepLink() -> URL? {
        var components = URLComponents()
        components.scheme = "mlog"
        components.host = navigationState.currentTab.rawValue
        
        // Add path for navigation stack
        if let lastDestination = navigationState.navigationPath.last {
            switch lastDestination {
            case .metricDetail(let id):
                components.queryItems = [URLQueryItem(name: "metric", value: id)]
            case .entryDetail(let id):
                components.queryItems = [URLQueryItem(name: "entry", value: id)]
            default:
                break
            }
        }
        
        return components.url
    }
    
    /// Generate shareable universal link for current state
    public func getShareableLink() -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "mlog.app"
        
        var pathComponents = [navigationState.currentTab.rawValue]
        
        if let lastDestination = navigationState.navigationPath.last {
            switch lastDestination {
            case .metricDetail(let id):
                pathComponents = ["metric", id]
            case .entryDetail(let id):
                pathComponents = ["entry", id]
            default:
                break
            }
        }
        
        components.path = "/" + pathComponents.joined(separator: "/")
        return components.url
    }
    
    /// Check if app can handle a given URL
    public func canHandle(_ url: URL) -> Bool {
        guard let scheme = url.scheme else { return false }
        
        switch scheme {
        case "mlog":
            return url.host != nil
        case "https", "http":
            return url.host == "mlog.app"
        default:
            return false
        }
    }
    
    /// Navigate to a specific tab and optionally clear its stack
    public func switchToTab(_ tab: AppTab, clearStack: Bool = true) {
        withAnimation(.easeInOut(duration: 0.2)) {
            if clearStack {
                navigationState.switchTab(to: tab)
            } else {
                navigationState.currentTab = tab
            }
        }
    }
    
    /// Pop to root of current tab
    public func popToRoot() {
        withAnimation(.easeInOut(duration: 0.3)) {
            navigationState.navigateToRoot()
        }
    }
    
    /// Navigate with custom transition
    public func navigate(to destination: NavigationDestination, animated: Bool = true) {
        if animated {
            withAnimation(.easeInOut(duration: 0.3)) {
                navigationState.navigate(to: destination)
            }
        } else {
            navigationState.navigate(to: destination)
        }
    }
    
    /// Present modal sheet with destination
    public func presentSheet(_ destination: NavigationDestination, animated: Bool = true) {
        if animated {
            withAnimation(.easeInOut(duration: 0.3)) {
                navigationState.presentSheet(destination)
            }
        } else {
            navigationState.presentSheet(destination)
        }
    }
    
    /// Present full screen modal with destination
    public func presentFullScreen(_ destination: NavigationDestination, animated: Bool = true) {
        if animated {
            withAnimation(.easeInOut(duration: 0.3)) {
                navigationState.presentFullScreen(destination)
            }
        } else {
            navigationState.presentFullScreen(destination)
        }
    }
}

// MARK: - Navigation Analytics

public extension NavigationCoordinator {
    
    /// Track navigation event for analytics
    private func trackNavigation(from: NavigationDestination?, to: NavigationDestination, method: NavigationMethod) {
        Logger.shared.info("Navigation tracked: \(method.rawValue) from \(from?.id ?? "root") to \(to.id)")
        
        // This would integrate with analytics service in the future
        // AnalyticsService.track("navigation", parameters: [
        //     "from": from?.id ?? "root",
        //     "to": to.id,
        //     "method": method.rawValue,
        //     "tab": navigationState.currentTab.rawValue
        // ])
    }
    
    enum NavigationMethod: String {
        case deepLink = "deep_link"
        case widget = "widget"
        case tabSwitch = "tab_switch"
        case programmatic = "programmatic"
        case userInteraction = "user_interaction"
    }
}

// MARK: - Widget Action

/// Actions that can be triggered from widgets
public enum WidgetAction {
    case quickLog(metricId: String)
    case viewInsights
    case openMetric(String)
}