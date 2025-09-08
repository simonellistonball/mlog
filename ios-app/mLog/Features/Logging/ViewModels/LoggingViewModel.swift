//
//  LoggingViewModel.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import SwiftUI

/// ViewModel managing all logging operations and UI state
@MainActor
public final class LoggingViewModel: BaseViewModel {
    
    // MARK: - Dependencies
    
    private let guestRepository: GuestRepositoryProtocol
    private let hapticManager: HapticFeedbackManager
    private let logger: Logger
    
    // MARK: - Published Properties
    
    /// Available metrics for logging
    @Published public private(set) var metrics: [GuestMetric] = []
    
    /// Recent entries for display and undo functionality
    @Published public private(set) var recentEntries: [GuestEntry] = []
    
    /// Quick actions for each metric
    @Published public private(set) var quickActions: [String: [LoggingAction]] = [:]
    
    /// Currently selected metric for manual entry
    @Published public var selectedMetric: GuestMetric?
    
    /// Current manual entry form state
    @Published public var manualEntryFormState = ManualEntryFormState()
    
    /// Undo manager for recent entries
    @Published public private(set) var undoManager = UndoManager()
    
    /// Success state for showing confirmation UI
    @Published public var successState: SuccessState?
    
    /// Current input validation errors
    @Published public var validationErrors: [String: String] = [:]
    
    /// Whether quick actions are currently loading
    @Published public private(set) var isLoadingQuickActions = false
    
    /// Performance metrics for optimization
    @Published public private(set) var performanceMetrics = PerformanceMetrics()
    
    // MARK: - Private Properties
    
    private var metricsLoadTask: Task<Void, Never>?
    private var logEntryTasks: [String: Task<Void, Never>] = [:]
    
    // MARK: - Initialization
    
    public init(
        guestRepository: GuestRepositoryProtocol,
        hapticManager: HapticFeedbackManager = .shared,
        logger: Logger = .shared
    ) {
        self.guestRepository = guestRepository
        self.hapticManager = hapticManager
        self.logger = logger
        
        super.init()
        
        setupSubscriptions()
        loadInitialData()
    }
    
    deinit {
        metricsLoadTask?.cancel()
        logEntryTasks.values.forEach { $0.cancel() }
    }
    
    // MARK: - Setup
    
    private func setupSubscriptions() {
        // Subscribe to repository changes
        guestRepository.metrics
            .receive(on: DispatchQueue.main)
            .sink { [weak self] metrics in
                self?.handleMetricsUpdate(metrics)
            }
            .store(in: &cancellables)
        
        guestRepository.entries
            .receive(on: DispatchQueue.main)
            .sink { [weak self] entries in
                self?.handleEntriesUpdate(entries)
            }
            .store(in: &cancellables)
        
        // Clear validation errors when metric selection changes
        $selectedMetric
            .sink { [weak self] _ in
                self?.clearValidationErrors()
            }
            .store(in: &cancellables)
        
        // Auto-dismiss success state after delay
        $successState
            .compactMap { $0 }
            .debounce(for: .seconds(3), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.clearSuccessState()
            }
            .store(in: &cancellables)
    }
    
    private func loadInitialData() {
        metricsLoadTask = Task {
            await refreshData()
        }
    }
    
    // MARK: - Public Interface
    
    /// Refresh all logging data
    public func refreshData() async {
        await executeAsync {
            // Load fresh metrics and recent entries
            let metrics = try await self.guestRepository.getMetrics(includeInactive: false)
            let entries = try await self.guestRepository.getEntries(limit: 50, offset: 0)
            
            await MainActor.run {
                self.handleMetricsUpdate(metrics)
                self.handleEntriesUpdate(entries)
                self.generateQuickActions()
            }
        }
    }
    
    /// Log a quick action entry
    public func logQuickAction(_ action: LoggingAction, customValue: Any? = nil) async {
        let taskId = UUID().uuidString
        
        logEntryTasks[taskId] = Task {
            let startTime = CACurrentMediaTime()
            
            // Trigger immediate haptic feedback
            await hapticManager.triggerQuickActionFeedback()
            
            await executeAsync {
                guard let session = try await self.guestRepository.getCurrentSession() else {
                    throw LoggingError.noActiveSession
                }
                
                // Determine the value to log
                let valueToLog = customValue ?? action.defaultValue.rawValue
                
                // Validate the value
                guard let metric = self.metrics.first(where: { $0.id == action.metricId }) else {
                    throw LoggingError.metricNotFound(action.metricId)
                }
                
                let validatedValue = try EntryInputValidator.validate(
                    value: valueToLog,
                    for: metric
                )
                
                // Create and log the entry
                let entry = GuestEntry(
                    metricId: action.metricId,
                    value: validatedValue,
                    sessionId: session.id
                )
                
                let loggedEntry = try await self.guestRepository.logEntry(entry, validateValue: true)
                
                await MainActor.run {
                    // Track performance
                    let duration = CACurrentMediaTime() - startTime
                    self.performanceMetrics.recordLogTime(duration)
                    
                    // Add to undo manager
                    self.undoManager.addAction(
                        UndoAction(
                            id: UUID().uuidString,
                            type: .entryLogged(loggedEntry),
                            timestamp: Date(),
                            description: "Logged \(action.title)"
                        )
                    )
                    
                    // Show success state
                    self.showSuccessState(for: loggedEntry, metric: metric, action: action)
                    
                    // Trigger success haptic feedback
                    Task {
                        await self.hapticManager.triggerEntryLoggedFeedback()
                    }
                    
                    self.logger.info("Quick action logged: \(action.title) for metric: \(metric.name)")
                }
            }
            
            logEntryTasks.removeValue(forKey: taskId)
        }
    }
    
    /// Log a manual entry
    public func logManualEntry() async {
        guard let metric = selectedMetric else {
            setError("No metric selected for manual entry")
            return
        }
        
        await executeAsync {
            guard let session = try await self.guestRepository.getCurrentSession() else {
                throw LoggingError.noActiveSession
            }
            
            // Validate all form inputs
            try self.validateManualEntryForm()
            
            // Create the entry value based on metric type
            let entryValue = try self.createEntryValueFromForm(for: metric)
            
            // Validate timestamp
            try EntryInputValidator.validateTimestamp(self.manualEntryFormState.timestamp)
            
            // Validate notes
            let validatedNotes = try EntryInputValidator.validateNotes(self.manualEntryFormState.notes)
            
            // Create and log the entry
            let entry = GuestEntry(
                metricId: metric.id,
                value: entryValue,
                recordedAt: self.manualEntryFormState.timestamp,
                notes: validatedNotes,
                sessionId: session.id
            )
            
            let loggedEntry = try await self.guestRepository.logEntry(entry, validateValue: true)
            
            await MainActor.run {
                // Add to undo manager
                self.undoManager.addAction(
                    UndoAction(
                        id: UUID().uuidString,
                        type: .entryLogged(loggedEntry),
                        timestamp: Date(),
                        description: "Logged manual entry for \(metric.name)"
                    )
                )
                
                // Show success state
                self.showSuccessState(for: loggedEntry, metric: metric)
                
                // Reset form
                self.resetManualEntryForm()
                
                // Trigger success haptic feedback
                Task {
                    await self.hapticManager.triggerEntryLoggedFeedback()
                }
                
                self.logger.info("Manual entry logged for metric: \(metric.name)")
            }
        }
    }
    
    /// Update an existing entry
    public func updateEntry(_ entry: GuestEntry, newValue: EntryValue, newTimestamp: Date, newNotes: String?) async {
        await executeAsync {
            // Validate new values
            guard let metric = self.metrics.first(where: { $0.id == entry.metricId }) else {
                throw LoggingError.metricNotFound(entry.metricId)
            }
            
            try EntryInputValidator.validateTimestamp(newTimestamp)
            let validatedNotes = try EntryInputValidator.validateNotes(newNotes)
            
            // Create updated entry
            let updatedEntry = GuestEntry(
                id: entry.id,
                metricId: entry.metricId,
                value: newValue,
                recordedAt: newTimestamp,
                createdAt: entry.createdAt,
                notes: validatedNotes,
                location: entry.location,
                sessionId: entry.sessionId
            )
            
            let savedEntry = try await self.guestRepository.updateEntry(updatedEntry)
            
            await MainActor.run {
                // Add to undo manager
                self.undoManager.addAction(
                    UndoAction(
                        id: UUID().uuidString,
                        type: .entryUpdated(originalEntry: entry, updatedEntry: savedEntry),
                        timestamp: Date(),
                        description: "Updated entry for \(metric.name)"
                    )
                )
                
                self.logger.info("Entry updated: \(entry.id)")
            }
        }
    }
    
    /// Delete an entry
    public func deleteEntry(_ entry: GuestEntry) async {
        await executeAsync {
            try await self.guestRepository.deleteEntry(entry.id)
            
            await MainActor.run {
                // Add to undo manager
                self.undoManager.addAction(
                    UndoAction(
                        id: UUID().uuidString,
                        type: .entryDeleted(entry),
                        timestamp: Date(),
                        description: "Deleted entry"
                    )
                )
                
                self.logger.info("Entry deleted: \(entry.id)")
            }
        }
    }
    
    /// Undo the last action
    public func undoLastAction() async {
        guard let action = undoManager.undoLastAction() else {
            setError("No action to undo")
            return
        }
        
        await hapticManager.triggerUndoFeedback()
        
        await executeAsync {
            try await self.executeUndoAction(action)
            
            await MainActor.run {
                self.logger.info("Undid action: \(action.description)")
            }
        }
    }
    
    /// Set selected metric for manual entry
    public func setSelectedMetric(_ metric: GuestMetric?) {
        selectedMetric = metric
        resetManualEntryForm()
    }
    
    /// Reset manual entry form to default state
    public func resetManualEntryForm() {
        manualEntryFormState = ManualEntryFormState()
        clearValidationErrors()
        
        // Set default values based on selected metric
        if let metric = selectedMetric {
            manualEntryFormState.timestamp = Date()
            setDefaultFormValues(for: metric)
        }
    }
    
    /// Clear current success state
    public func clearSuccessState() {
        successState = nil
    }
    
    /// Clear all validation errors
    public func clearValidationErrors() {
        validationErrors.removeAll()
    }
    
    /// Validate a specific form field
    public func validateFormField(_ fieldName: String, value: Any) {
        guard let metric = selectedMetric else { return }
        
        do {
            switch fieldName {
            case "timestamp":
                if let date = value as? Date {
                    try EntryInputValidator.validateTimestamp(date)
                }
            case "notes":
                if let notes = value as? String {
                    _ = try EntryInputValidator.validateNotes(notes)
                }
            case "value":
                _ = try EntryInputValidator.validate(value: value, for: metric)
            default:
                break
            }
            
            // Clear error if validation passes
            validationErrors.removeValue(forKey: fieldName)
            
        } catch let validationError as EntryInputValidator.ValidationError {
            validationErrors[fieldName] = validationError.userFriendlyDescription
            hapticManager.triggerValidationErrorFeedback()
        } catch {
            validationErrors[fieldName] = error.localizedDescription
            hapticManager.triggerValidationErrorFeedback()
        }
    }
    
    // MARK: - Private Implementation
    
    private func handleMetricsUpdate(_ newMetrics: [GuestMetric]) {
        metrics = newMetrics.filter { $0.isActive }.sortedByDisplayOrder
        generateQuickActions()
    }
    
    private func handleEntriesUpdate(_ newEntries: [GuestEntry]) {
        recentEntries = Array(newEntries.sortedByDate.prefix(50))
    }
    
    private func generateQuickActions() {
        isLoadingQuickActions = true
        
        Task {
            var actions: [String: [LoggingAction]] = [:]
            
            for metric in metrics {
                actions[metric.id] = LoggingAction.defaultActions(for: metric)
            }
            
            await MainActor.run {
                self.quickActions = actions
                self.isLoadingQuickActions = false
            }
        }
    }
    
    private func validateManualEntryForm() throws {
        guard let metric = selectedMetric else {
            throw LoggingError.noMetricSelected
        }
        
        // Validate the primary value
        let formValue = getFormValueForMetric(metric)
        _ = try EntryInputValidator.validate(value: formValue, for: metric)
        
        // Validate timestamp
        try EntryInputValidator.validateTimestamp(manualEntryFormState.timestamp)
        
        // Validate notes
        _ = try EntryInputValidator.validateNotes(manualEntryFormState.notes)
        
        // If we get here, all validation passed
        clearValidationErrors()
    }
    
    private func createEntryValueFromForm(for metric: GuestMetric) throws -> EntryValue {
        let formValue = getFormValueForMetric(metric)
        return try EntryInputValidator.validate(value: formValue, for: metric)
    }
    
    private func getFormValueForMetric(_ metric: GuestMetric) -> Any {
        switch metric.type {
        case .numeric:
            return manualEntryFormState.numericValue
        case .scale:
            return manualEntryFormState.scaleValue
        case .boolean:
            return manualEntryFormState.booleanValue
        case .text:
            return manualEntryFormState.textValue
        case .duration:
            return manualEntryFormState.durationValue
        case .photo:
            return manualEntryFormState.photoPath ?? ""
        }
    }
    
    private func setDefaultFormValues(for metric: GuestMetric) {
        let defaultValue = metric.defaultValue()
        
        switch metric.type {
        case .numeric:
            if let value = defaultValue as? Double {
                manualEntryFormState.numericValue = value
            }
        case .scale:
            if let value = defaultValue as? Int {
                manualEntryFormState.scaleValue = value
            }
        case .boolean:
            if let value = defaultValue as? Bool {
                manualEntryFormState.booleanValue = value
            }
        case .text:
            manualEntryFormState.textValue = ""
        case .duration:
            if let value = defaultValue as? TimeInterval {
                manualEntryFormState.durationValue = value
            }
        case .photo:
            manualEntryFormState.photoPath = nil
        }
    }
    
    private func showSuccessState(for entry: GuestEntry, metric: GuestMetric, action: LoggingAction? = nil) {
        successState = SuccessState(
            entry: entry,
            metric: metric,
            action: action,
            timestamp: Date()
        )
    }
    
    private func executeUndoAction(_ action: UndoAction) async throws {
        switch action.type {
        case .entryLogged(let entry):
            // Undo by deleting the entry
            try await guestRepository.deleteEntry(entry.id)
            
        case .entryDeleted(let entry):
            // Undo by re-creating the entry
            _ = try await guestRepository.logEntry(entry, validateValue: false)
            
        case .entryUpdated(let originalEntry, _):
            // Undo by reverting to original entry
            _ = try await guestRepository.updateEntry(originalEntry)
        }
    }
}

// MARK: - Supporting Types

/// State for manual entry form
public struct ManualEntryFormState {
    public var timestamp = Date()
    public var notes: String = ""
    public var numericValue: Double = 0.0
    public var scaleValue: Int = 1
    public var booleanValue: Bool = false
    public var textValue: String = ""
    public var durationValue: TimeInterval = 0.0
    public var photoPath: String?
    
    public init() {}
}

/// Success state for showing confirmation UI
public struct SuccessState: Identifiable {
    public let id = UUID()
    public let entry: GuestEntry
    public let metric: GuestMetric
    public let action: LoggingAction?
    public let timestamp: Date
    
    public var displayMessage: String {
        if let action = action {
            return "Logged \(action.title)"
        } else {
            return "Logged \(metric.name)"
        }
    }
}

/// Undo manager for logging actions
public class UndoManager: ObservableObject {
    @Published public private(set) var actions: [UndoAction] = []
    
    private let maxActions = 10
    
    public func addAction(_ action: UndoAction) {
        actions.insert(action, at: 0)
        
        // Keep only the most recent actions
        if actions.count > maxActions {
            actions = Array(actions.prefix(maxActions))
        }
    }
    
    public func undoLastAction() -> UndoAction? {
        guard !actions.isEmpty else { return nil }
        return actions.removeFirst()
    }
    
    public func clearActions() {
        actions.removeAll()
    }
    
    public var canUndo: Bool {
        return !actions.isEmpty
    }
    
    public var lastActionDescription: String? {
        return actions.first?.description
    }
}

/// Represents an undoable action
public struct UndoAction: Identifiable {
    public let id: String
    public let type: UndoActionType
    public let timestamp: Date
    public let description: String
}

/// Types of undoable actions
public enum UndoActionType {
    case entryLogged(GuestEntry)
    case entryDeleted(GuestEntry)
    case entryUpdated(originalEntry: GuestEntry, updatedEntry: GuestEntry)
}

/// Performance metrics for logging operations
public struct PerformanceMetrics {
    public private(set) var averageLogTime: TimeInterval = 0.0
    public private(set) var totalLogs: Int = 0
    public private(set) var fastestLogTime: TimeInterval = 0.0
    public private(set) var slowestLogTime: TimeInterval = 0.0
    
    private var logTimes: [TimeInterval] = []
    
    public mutating func recordLogTime(_ time: TimeInterval) {
        logTimes.append(time)
        totalLogs += 1
        
        averageLogTime = logTimes.reduce(0, +) / Double(logTimes.count)
        fastestLogTime = logTimes.min() ?? time
        slowestLogTime = logTimes.max() ?? time
        
        // Keep only recent times for moving average
        if logTimes.count > 100 {
            logTimes = Array(logTimes.suffix(100))
        }
    }
    
    public var isPerformant: Bool {
        return averageLogTime < 0.1 // 100ms threshold
    }
}

// MARK: - Errors

public enum LoggingError: LocalizedError {
    case noActiveSession
    case noMetricSelected
    case metricNotFound(String)
    case validationFailed([String])
    
    public var errorDescription: String? {
        switch self {
        case .noActiveSession:
            return "No active session found"
        case .noMetricSelected:
            return "No metric selected for manual entry"
        case .metricNotFound(let id):
            return "Metric not found: \(id)"
        case .validationFailed(let errors):
            return "Validation failed: \(errors.joined(separator: ", "))"
        }
    }
}