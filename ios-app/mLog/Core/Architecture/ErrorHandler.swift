//
//  ErrorHandler.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

// MARK: - App Error Types

/// Custom error types for the mLog application
public enum MLogError: LocalizedError {
    
    // MARK: - Database Errors
    case databaseConnectionFailed
    case databaseQueryFailed(String)
    case databaseEncryptionFailed
    case dataCorruption
    
    // MARK: - Validation Errors
    case invalidInput(String)
    case missingRequiredField(String)
    case valueOutOfRange(String)
    
    // MARK: - Storage Errors
    case keychainAccessFailed
    case fileSystemError(String)
    case insufficientStorage
    
    // MARK: - Network Errors (for future user sync)
    case networkUnavailable
    case serverError(Int)
    case authenticationFailed
    
    // MARK: - Guest Mode Errors
    case guestSessionExpired
    case guestDataLimitReached
    case migrationFailed(String)
    
    // MARK: - UI Errors
    case viewLoadingFailed
    case resourceNotFound(String)
    
    // MARK: - LocalizedError Implementation
    
    public var errorDescription: String? {
        switch self {
        // Database Errors
        case .databaseConnectionFailed:
            return "Unable to connect to database"
        case .databaseQueryFailed(let query):
            return "Database query failed: \(query)"
        case .databaseEncryptionFailed:
            return "Failed to encrypt database"
        case .dataCorruption:
            return "Data corruption detected"
            
        // Validation Errors
        case .invalidInput(let field):
            return "Invalid input for \(field)"
        case .missingRequiredField(let field):
            return "\(field) is required"
        case .valueOutOfRange(let field):
            return "\(field) value is out of range"
            
        // Storage Errors
        case .keychainAccessFailed:
            return "Unable to access secure storage"
        case .fileSystemError(let error):
            return "File system error: \(error)"
        case .insufficientStorage:
            return "Insufficient storage space"
            
        // Network Errors
        case .networkUnavailable:
            return "Network connection unavailable"
        case .serverError(let code):
            return "Server error (code: \(code))"
        case .authenticationFailed:
            return "Authentication failed"
            
        // Guest Mode Errors
        case .guestSessionExpired:
            return "Guest session has expired"
        case .guestDataLimitReached:
            return "Guest mode data limit reached"
        case .migrationFailed(let reason):
            return "Data migration failed: \(reason)"
            
        // UI Errors
        case .viewLoadingFailed:
            return "Unable to load view"
        case .resourceNotFound(let resource):
            return "Resource not found: \(resource)"
        }
    }
    
    public var failureReason: String? {
        switch self {
        case .databaseConnectionFailed:
            return "The app's local database could not be accessed."
        case .guestSessionExpired:
            return "Your guest session has reached the 30-day limit."
        case .networkUnavailable:
            return "Please check your internet connection."
        default:
            return errorDescription
        }
    }
    
    public var recoverySuggestion: String? {
        switch self {
        case .databaseConnectionFailed, .dataCorruption:
            return "Try restarting the app. If the problem persists, contact support."
        case .guestSessionExpired:
            return "Create an account to continue using mLog with unlimited data storage."
        case .insufficientStorage:
            return "Free up some storage space on your device and try again."
        case .networkUnavailable:
            return "Check your internet connection and try again."
        case .keychainAccessFailed:
            return "Check your device's security settings and try again."
        default:
            return "Please try again. If the problem persists, contact support."
        }
    }
}

// MARK: - Error Handler

/// Centralized error handling system
@MainActor
public final class ErrorHandler: ObservableObject {
    
    // MARK: - Singleton
    
    public static let shared = ErrorHandler()
    
    // MARK: - Published Properties
    
    @Published public var currentError: MLogError?
    @Published public var isShowingError = false
    
    // MARK: - Private Properties
    
    private var errorQueue: [MLogError] = []
    private let logger = Logger.shared
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// Handle an error with appropriate logging and user notification
    public func handle(_ error: Error, context: String = "") {
        let mlogError: MLogError
        
        if let customError = error as? MLogError {
            mlogError = customError
        } else {
            // Convert system errors to MLogError
            mlogError = convertSystemError(error)
        }
        
        // Log the error
        logger.error("Error in \(context): \(mlogError.localizedDescription)")
        
        // Show to user if appropriate
        if shouldShowToUser(mlogError) {
            showError(mlogError)
        }
        
        // Additional error handling (crash reporting, analytics, etc.)
        reportError(mlogError, context: context)
    }
    
    /// Handle multiple errors
    public func handleErrors(_ errors: [Error], context: String = "") {
        for error in errors {
            handle(error, context: context)
        }
    }
    
    /// Show error to user
    public func showError(_ error: MLogError) {
        currentError = error
        isShowingError = true
    }
    
    /// Dismiss current error
    public func dismissError() {
        currentError = nil
        isShowingError = false
        
        // Show next error in queue if any
        if !errorQueue.isEmpty {
            let nextError = errorQueue.removeFirst()
            showError(nextError)
        }
    }
    
    /// Clear all errors
    public func clearErrors() {
        currentError = nil
        isShowingError = false
        errorQueue.removeAll()
    }
    
    // MARK: - Private Methods
    
    private func convertSystemError(_ error: Error) -> MLogError {
        // Convert common system errors to MLogError
        if error is DecodingError {
            return .dataCorruption
        } else if error is EncodingError {
            return .dataCorruption
        } else {
            return .viewLoadingFailed
        }
    }
    
    private func shouldShowToUser(_ error: MLogError) -> Bool {
        // Don't show technical errors that users can't act on
        switch error {
        case .databaseQueryFailed, .dataCorruption:
            return false
        default:
            return true
        }
    }
    
    private func reportError(_ error: MLogError, context: String) {
        // In a real app, this would report to crash reporting service
        logger.error("Error reported - Type: \(error), Context: \(context)")
        
        #if DEBUG
        print("🚨 MLog Error: \(error.localizedDescription)")
        if !context.isEmpty {
            print("📍 Context: \(context)")
        }
        #endif
    }
}

// MARK: - Result Extensions

public extension Result {
    
    /// Handle result with automatic error handling
    func handleError(context: String = "") {
        if case .failure(let error) = self {
            Task { @MainActor in
                ErrorHandler.shared.handle(error, context: context)
            }
        }
    }
    
    /// Get success value or handle error
    func valueOrHandleError(context: String = "") -> Success? {
        switch self {
        case .success(let value):
            return value
        case .failure(let error):
            Task { @MainActor in
                ErrorHandler.shared.handle(error, context: context)
            }
            return nil
        }
    }
}