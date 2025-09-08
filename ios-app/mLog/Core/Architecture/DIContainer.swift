//
//  DIContainer.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Protocol-based dependency injection container
/// Provides simple service registration and resolution
public final class DIContainer {
    
    // MARK: - Singleton
    
    public static let shared = DIContainer()
    
    // MARK: - Private Properties
    
    private var services: [String: Any] = [:]
    private var factories: [String: () -> Any] = [:]
    private let queue = DispatchQueue(label: "com.mlog.di.queue", attributes: .concurrent)
    
    private init() {}
    
    // MARK: - Registration
    
    /// Register a singleton instance
    public func register<T>(_ service: T, for type: T.Type) {
        let key = String(describing: type)
        queue.async(flags: .barrier) {
            self.services[key] = service
        }
    }
    
    /// Register a factory closure for creating instances
    public func register<T>(_ factory: @escaping () -> T, for type: T.Type) {
        let key = String(describing: type)
        queue.async(flags: .barrier) {
            self.factories[key] = factory
        }
    }
    
    // Removed duplicate register method - using the one above for both types and protocols
    
    // MARK: - Resolution
    
    /// Resolve a registered service
    public func resolve<T>(_ type: T.Type) -> T? {
        let key = String(describing: type)
        
        return queue.sync {
            // Try to get existing singleton first
            if let service = services[key] as? T {
                return service
            }
            
            // Try to create from factory
            if let factory = factories[key] {
                let instance = factory() as? T
                // Store as singleton if created from factory
                services[key] = instance
                return instance
            }
            
            return nil
        }
    }
    
    /// Force resolve - crashes if service not found (use for required dependencies)
    public func forceResolve<T>(_ type: T.Type) -> T {
        guard let service = resolve(type) else {
            fatalError("Service of type \(type) not registered in DIContainer")
        }
        return service
    }
    
    // MARK: - Utilities
    
    /// Clear all registered services (useful for testing)
    public func reset() {
        queue.async(flags: .barrier) {
            self.services.removeAll()
            self.factories.removeAll()
        }
    }
    
    /// Check if a service is registered
    public func isRegistered<T>(_ type: T.Type) -> Bool {
        let key = String(describing: type)
        return queue.sync {
            return services[key] != nil || factories[key] != nil
        }
    }
}

// MARK: - Property Wrapper for Injection

/// Property wrapper for automatic dependency injection
@propertyWrapper
public struct Injected<T> {
    private let type: T.Type
    
    public init(_ type: T.Type) {
        self.type = type
    }
    
    public var wrappedValue: T {
        return DIContainer.shared.forceResolve(type)
    }
}

/// Property wrapper for optional dependency injection
@propertyWrapper
public struct OptionalInjected<T> {
    private let type: T.Type
    
    public init(_ type: T.Type) {
        self.type = type
    }
    
    public var wrappedValue: T? {
        return DIContainer.shared.resolve(type)
    }
}

// MARK: - Service Registration Helper

/// Helper class for registering all application services
public final class ServiceRegistry {
    
    @MainActor
    public static func registerServices() {
        let container = DIContainer.shared
        
        // Register core services
        container.register(Logger.shared, for: Logger.self)
        container.register(AppState.shared, for: AppState.self)
        
        // Register NLP services
        registerNLPServices(container: container)
        
        Logger.shared.info("All services registered in DI container")
    }
    
    @MainActor
    private static func registerNLPServices(container: DIContainer) {
        // Create NLP service configuration
        let nlpConfig = NLPProcessor.Configuration.default
        
        // Register NLP service as singleton
        let nlpService = NLPService(configuration: nlpConfig, logger: Logger.shared)
        container.register(nlpService, for: NLPServiceProtocol.self)
        container.register(nlpService, for: NLPService.self)
        
        Logger.shared.info("NLP services registered in DI container")
    }
}