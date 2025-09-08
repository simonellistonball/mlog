//
//  ViewModelFactory.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Factory for creating ViewModels with proper dependency injection
@MainActor
public final class ViewModelFactory {
    
    // MARK: - Singleton
    
    public static let shared = ViewModelFactory()
    
    // MARK: - Private Properties
    
    private let container = DIContainer.shared
    
    private init() {}
    
    // MARK: - Factory Methods
    
    /// Create Guest Onboarding ViewModel
    public func makeGuestOnboardingViewModel() -> GuestOnboardingViewModel {
        let repository = container.forceResolve(GuestRepositoryProtocol.self)
        return GuestOnboardingViewModel(guestRepository: repository)
    }
    
    /// Create Quick Log ViewModel
    public func makeQuickLogViewModel() -> QuickLogViewModel {
        let repository = container.forceResolve(GuestRepositoryProtocol.self)
        return QuickLogViewModel(guestRepository: repository)
    }
    
    /// Create Analytics ViewModel
    public func makeAnalyticsViewModel() -> AnalyticsViewModel {
        let repository = container.forceResolve(GuestRepositoryProtocol.self)
        return AnalyticsViewModel(guestRepository: repository)
    }
    
    /// Create Metrics Management ViewModel
    public func makeMetricsViewModel() -> MetricsViewModel {
        let repository = container.forceResolve(GuestRepositoryProtocol.self)
        return MetricsViewModel(guestRepository: repository)
    }
    
    /// Create Settings ViewModel
    public func makeSettingsViewModel() -> SettingsViewModel {
        let appState = container.forceResolve(AppState.self)
        return SettingsViewModel(appState: appState)
    }
}

// MARK: - Property Wrapper for ViewModel Injection

/// Property wrapper for automatic ViewModel injection in Views
@propertyWrapper
public struct ViewModelInjected<T: BaseViewModel> {
    private let factory: () -> T
    
    public init(_ factory: @escaping () -> T) {
        self.factory = factory
    }
    
    public var wrappedValue: T {
        return factory()
    }
}

// MARK: - View Extensions

import SwiftUI

public extension View {
    
    /// Inject Guest Onboarding ViewModel
    func withGuestOnboardingViewModel() -> some View {
        self.environmentObject(ViewModelFactory.shared.makeGuestOnboardingViewModel())
    }
    
    /// Inject Quick Log ViewModel
    func withQuickLogViewModel() -> some View {
        self.environmentObject(ViewModelFactory.shared.makeQuickLogViewModel())
    }
    
    /// Inject Analytics ViewModel
    func withAnalyticsViewModel() -> some View {
        self.environmentObject(ViewModelFactory.shared.makeAnalyticsViewModel())
    }
    
    /// Inject Metrics ViewModel
    func withMetricsViewModel() -> some View {
        self.environmentObject(ViewModelFactory.shared.makeMetricsViewModel())
    }
    
    /// Inject Settings ViewModel
    func withSettingsViewModel() -> some View {
        self.environmentObject(ViewModelFactory.shared.makeSettingsViewModel())
    }
}

// MARK: - ViewModels Protocols (to be implemented in their respective tasks)

/// Protocol for Guest Onboarding ViewModel (will be implemented in ios-009)
public protocol GuestOnboardingViewModelProtocol: BaseViewModel {
    // Protocol methods will be defined when implementing the actual ViewModel
}

/// Placeholder implementation - will be replaced in actual task
public final class GuestOnboardingViewModel: BaseViewModel, GuestOnboardingViewModelProtocol {
    private let guestRepository: GuestRepositoryProtocol
    
    public init(guestRepository: GuestRepositoryProtocol) {
        self.guestRepository = guestRepository
        super.init()
    }
}

/// Protocol for Quick Log ViewModel (will be implemented in ios-011)
public protocol QuickLogViewModelProtocol: BaseViewModel {
    // Protocol methods will be defined when implementing the actual ViewModel
}

/// Placeholder implementation - will be replaced in actual task
public final class QuickLogViewModel: BaseViewModel, QuickLogViewModelProtocol {
    private let guestRepository: GuestRepositoryProtocol
    
    public init(guestRepository: GuestRepositoryProtocol) {
        self.guestRepository = guestRepository
        super.init()
    }
}

// AnalyticsViewModel moved to Features/Analytics/ViewModels/

// MetricsViewModel moved to Features/Metrics/ViewModels/

/// Protocol for Settings ViewModel 
public protocol SettingsViewModelProtocol: BaseViewModel {
    var appTheme: AppTheme { get }
    func setTheme(_ theme: AppTheme)
    func exportData()
    func clearData()
}

/// Settings ViewModel implementation
public final class SettingsViewModel: BaseViewModel, SettingsViewModelProtocol {
    
    @Published public var appTheme: AppTheme = .system
    
    private let appState: AppState
    
    public init(appState: AppState) {
        self.appState = appState
        super.init()
        
        self.appTheme = appState.appTheme
        
        // Bind to app state changes
        appState.$appTheme
            .assign(to: &$appTheme)
    }
    
    public func setTheme(_ theme: AppTheme) {
        appState.setTheme(theme)
    }
    
    public func exportData() {
        // Export functionality will be implemented when needed
        Logger.shared.info("Export data requested")
    }
    
    public func clearData() {
        // Clear data functionality will be implemented when needed
        Logger.shared.info("Clear data requested")
    }
}

// GuestRepositoryProtocol moved to Features/Guest/Repository/