//
//  AppState.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine

// MARK: - App State

/// Global application state manager
@MainActor
public final class AppState: ObservableObject {
    
    // MARK: - Singleton
    
    public static let shared = AppState()
    
    // MARK: - Published Properties
    
    /// Whether the app is currently in guest mode
    @Published public var isGuestMode = true
    
    /// Whether guest onboarding has been completed
    @Published public var hasCompletedGuestOnboarding = false
    
    /// Whether user is authenticated with account
    @Published public var isAuthenticated = false
    
    /// Current user ID (nil for guest mode)
    @Published public var currentUserId: String?
    
    /// App theme preference
    @Published public var appTheme: AppTheme = .system
    
    /// Whether app is in low power mode
    @Published public var isLowPowerMode = false
    
    /// Current app version
    @Published public var appVersion: String
    
    /// Build number
    @Published public var buildNumber: String
    
    // MARK: - Private Properties
    
    private let userDefaults = UserDefaults.standard
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - UserDefaults Keys
    
    private enum Keys {
        static let hasCompletedGuestOnboarding = "hasCompletedGuestOnboarding"
        static let appTheme = "appTheme"
        static let isLowPowerMode = "isLowPowerMode"
        static let lastAppVersion = "lastAppVersion"
        static let currentUserId = "currentUserId"
        static let isAuthenticated = "isAuthenticated"
    }
    
    // MARK: - Initialization
    
    private init() {
        // Get app version info
        let bundle = Bundle.main
        appVersion = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        buildNumber = bundle.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        
        loadPersistedState()
        setupBindings()
        
        Logger.shared.info("AppState initialized - Version: \(appVersion) (\(buildNumber))")
    }
    
    // MARK: - Public Methods
    
    /// Mark guest onboarding as completed
    public func completeGuestOnboarding() {
        hasCompletedGuestOnboarding = true
        Logger.shared.info("Guest onboarding completed")
    }
    
    /// Authenticate user with account
    public func authenticateUser(userId: String) {
        currentUserId = userId
        isAuthenticated = true
        isGuestMode = false
        Logger.shared.info("User authenticated: \(userId)")
    }
    
    /// Logout user and return to guest mode
    public func logout() {
        currentUserId = nil
        isAuthenticated = false
        isGuestMode = true
        Logger.shared.info("User logged out, returning to guest mode")
    }
    
    /// Set app theme
    public func setTheme(_ theme: AppTheme) {
        appTheme = theme
        Logger.shared.info("App theme changed to: \(theme.rawValue)")
    }
    
    /// Enable/disable low power mode
    public func setLowPowerMode(_ enabled: Bool) {
        isLowPowerMode = enabled
        Logger.shared.info("Low power mode \(enabled ? "enabled" : "disabled")")
    }
    
    /// Check if this is a first launch
    public var isFirstLaunch: Bool {
        return !hasCompletedGuestOnboarding && !isAuthenticated
    }
    
    /// Check if user has any existing data (session, metrics, or entries)
    public func hasExistingData() async -> Bool {
        do {
            // Get the database manager from DI container
            guard let databaseManager = DIContainer.shared.resolve(SQLiteManager.self) else {
                Logger.shared.error("SQLiteManager not registered in DIContainer")
                return false
            }
            
            return try await databaseManager.execute { db in
                // Check if there are any active sessions
                let sessionCount = try db.scalar("SELECT COUNT(*) FROM guest_sessions") as! Int
                if sessionCount > 0 {
                    return true
                }
                
                // Check if there are any metrics
                let metricCount = try db.scalar("SELECT COUNT(*) FROM guest_metrics") as! Int
                if metricCount > 0 {
                    return true
                }
                
                // Check if there are any entries
                let entryCount = try db.scalar("SELECT COUNT(*) FROM guest_entries") as! Int
                return entryCount > 0
            }
        } catch {
            Logger.shared.error("Failed to check for existing data: \(error)")
            // If we can't check, assume there's no data to be safe
            return false
        }
    }
    
    /// Check if app was updated since last launch
    public var wasAppUpdated: Bool {
        let lastVersion = userDefaults.string(forKey: Keys.lastAppVersion)
        return lastVersion != appVersion
    }
    
    /// Mark app update as handled
    public func markAppUpdateHandled() {
        userDefaults.set(appVersion, forKey: Keys.lastAppVersion)
    }
    
    // MARK: - Private Methods
    
    private func loadPersistedState() {
        hasCompletedGuestOnboarding = userDefaults.bool(forKey: Keys.hasCompletedGuestOnboarding)
        isAuthenticated = userDefaults.bool(forKey: Keys.isAuthenticated)
        currentUserId = userDefaults.string(forKey: Keys.currentUserId)
        isLowPowerMode = userDefaults.bool(forKey: Keys.isLowPowerMode)
        
        if let themeRawValue = userDefaults.string(forKey: Keys.appTheme),
           let theme = AppTheme(rawValue: themeRawValue) {
            appTheme = theme
        }
        
        // Update guest mode based on authentication status
        isGuestMode = !isAuthenticated
        
        Logger.shared.debug("Loaded persisted app state")
    }
    
    private func setupBindings() {
        // Persist state changes
        $hasCompletedGuestOnboarding
            .sink { [weak self] value in
                self?.userDefaults.set(value, forKey: Keys.hasCompletedGuestOnboarding)
            }
            .store(in: &cancellables)
        
        $isAuthenticated
            .sink { [weak self] value in
                self?.userDefaults.set(value, forKey: Keys.isAuthenticated)
            }
            .store(in: &cancellables)
        
        $currentUserId
            .sink { [weak self] value in
                if let value = value {
                    self?.userDefaults.set(value, forKey: Keys.currentUserId)
                } else {
                    self?.userDefaults.removeObject(forKey: Keys.currentUserId)
                }
            }
            .store(in: &cancellables)
        
        $appTheme
            .sink { [weak self] value in
                self?.userDefaults.set(value.rawValue, forKey: Keys.appTheme)
            }
            .store(in: &cancellables)
        
        $isLowPowerMode
            .sink { [weak self] value in
                self?.userDefaults.set(value, forKey: Keys.isLowPowerMode)
            }
            .store(in: &cancellables)
        
        // Monitor battery state for low power mode
        setupBatteryMonitoring()
    }
    
    private func setupBatteryMonitoring() {
        // Monitor device battery state and enable low power mode if needed
        let batteryLevel = ProcessInfo.processInfo.isLowPowerModeEnabled
        if batteryLevel && !isLowPowerMode {
            setLowPowerMode(true)
        }
    }
}

// MARK: - App Theme

/// App theme options
public enum AppTheme: String, CaseIterable {
    case light = "light"
    case dark = "dark"
    case system = "system"
    
    public var displayName: String {
        switch self {
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        case .system:
            return "System"
        }
    }
}

// MARK: - App Environment

/// App environment information
public extension AppState {
    
    var isDebugBuild: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
    
    var isTestBuild: Bool {
        return Bundle.main.infoDictionary?["CFBundleIdentifier"] as? String == "com.mlog.ios.test"
    }
    
    var isProductionBuild: Bool {
        return !isDebugBuild && !isTestBuild
    }
    
    var environmentName: String {
        if isDebugBuild {
            return "Debug"
        } else if isTestBuild {
            return "Test"
        } else {
            return "Production"
        }
    }
}