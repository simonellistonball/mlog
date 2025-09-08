//
//  BaseViewModel.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine

/// Base class for all ViewModels in the application
/// Provides common functionality like loading states, error handling, and Combine support
@MainActor
open class BaseViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Indicates if the ViewModel is currently performing an operation
    @Published public var isLoading = false
    
    /// Current error state, if any
    @Published public var errorMessage: String?
    
    /// Indicates if an error is currently being displayed
    @Published public var hasError = false
    
    // MARK: - Private Properties
    
    /// Set to store Combine cancellables
    public var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    public init() {
        setupBindings()
    }
    
    // MARK: - Public Methods
    
    /// Set loading state
    public func setLoading(_ loading: Bool) {
        isLoading = loading
    }
    
    /// Set error state with message
    public func setError(_ message: String) {
        errorMessage = message
        hasError = true
        isLoading = false
        Logger.shared.error("ViewModel Error: \(message)")
    }
    
    /// Clear current error state
    public func clearError() {
        errorMessage = nil
        hasError = false
    }
    
    /// Execute an async operation with automatic loading state management
    public func executeAsync<T>(_ operation: @escaping () async throws -> T) async -> T? {
        setLoading(true)
        clearError()
        
        do {
            let result = try await operation()
            setLoading(false)
            return result
        } catch {
            setError(error.localizedDescription)
            return nil
        }
    }
    
    /// Execute a Combine publisher with automatic loading state management
    public func executePublisher<T, E: Error>(_ publisher: AnyPublisher<T, E>) {
        setLoading(true)
        clearError()
        
        publisher
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    guard let self = self else { return }
                    self.setLoading(false)
                    
                    if case .failure(let error) = completion {
                        self.setError(error.localizedDescription)
                    }
                },
                receiveValue: { _ in
                    // Subclasses should handle success in their own sink
                }
            )
            .store(in: &cancellables)
    }
    
    // MARK: - Private Methods
    
    private func setupBindings() {
        // Setup any common bindings here
        // For example, clearing error after a delay
        $errorMessage
            .compactMap { $0 }
            .debounce(for: .seconds(5), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.clearError()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Lifecycle
    
    deinit {
        cancellables.removeAll()
    }
}

// MARK: - ViewModelState

/// Common states that ViewModels can be in
public enum ViewModelState {
    case idle
    case loading
    case loaded
    case error(String)
    
    public var isLoading: Bool {
        if case .loading = self {
            return true
        }
        return false
    }
    
    public var errorMessage: String? {
        if case .error(let message) = self {
            return message
        }
        return nil
    }
}