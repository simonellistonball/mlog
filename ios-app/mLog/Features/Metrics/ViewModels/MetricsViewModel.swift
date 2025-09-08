//
//  MetricsViewModel.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import SwiftUI

/// ViewModel for managing metrics in the application
@MainActor
public final class MetricsViewModel: BaseViewModel {
    
    // MARK: - Dependencies
    
    private let guestRepository: GuestRepositoryProtocol
    private let logger: Logger
    
    // MARK: - Published Properties
    
    @Published public private(set) var metrics: [GuestMetric] = []
    @Published public private(set) var metricsError: Error?
    @Published public private(set) var successMessage: String?
    
    // Metric Creation State
    @Published public var isCreatingMetric = false
    @Published public var creationError: String?
    
    // Metric Editing State
    @Published public var editingMetric: GuestMetric?
    @Published public var isEditingMetric = false
    
    // Template Selection State
    @Published public var availableTemplates: [DefaultMetric] = []
    @Published public var selectedTemplates: Set<String> = []
    @Published public var isShowingTemplates = false
    
    // UI State
    @Published public var searchText = ""
    @Published public var selectedMetricType: MetricType?
    @Published public var sortOption: SortOption = .displayOrder
    @Published public var showInactiveMetrics = false
    
    // MARK: - Computed Properties
    
    public var filteredMetrics: [GuestMetric] {
        var filtered = metrics
        
        // Apply search filter
        if !searchText.isEmpty {
            filtered = filtered.filter { metric in
                metric.name.localizedCaseInsensitiveContains(searchText) ||
                metric.description?.localizedCaseInsensitiveContains(searchText) == true
            }
        }
        
        // Apply type filter
        if let selectedType = selectedMetricType {
            filtered = filtered.filter { $0.type == selectedType }
        }
        
        // Apply active filter
        if !showInactiveMetrics {
            filtered = filtered.filter { $0.isActive }
        }
        
        // Apply sorting
        return sortedMetrics(filtered, by: sortOption)
    }
    
    public var canCreateNewMetric: Bool {
        return metrics.count < MetricValidator.maxGuestMetrics && !super.isLoading
    }
    
    public var remainingMetricSlots: Int {
        return max(0, MetricValidator.maxGuestMetrics - metrics.count)
    }
    
    public var metricsGroupedByType: [MetricType: [GuestMetric]] {
        return Dictionary(grouping: filteredMetrics, by: { $0.type })
    }
    
    // MARK: - Initialization
    
    public init(
        guestRepository: GuestRepositoryProtocol,
        logger: Logger = Logger.shared
    ) {
        self.guestRepository = guestRepository
        self.logger = logger
        super.init()
        
        setupBindings()
        loadAvailableTemplates()
    }
    
    // MARK: - Setup
    
    private func setupBindings() {
        // Subscribe to repository metrics updates
        guestRepository.metrics
            .receive(on: DispatchQueue.main)
            .sink { [weak self] metrics in
                self?.metrics = metrics
            }
            .store(in: &cancellables)
        
        // Clear success message after delay
        $successMessage
            .compactMap { $0 }
            .delay(for: .seconds(3), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.successMessage = nil
            }
            .store(in: &cancellables)
    }
    
    private func loadAvailableTemplates() {
        availableTemplates = DefaultMetric.allTemplates
    }
    
    // MARK: - Metric Management Actions
    
    public func refreshMetrics() async {
        await withLoading {
            do {
                // Metrics are automatically updated via repository publisher
                logger.info("Metrics refreshed successfully")
            } catch {
                await handleError(error, message: "Failed to refresh metrics")
            }
        }
    }
    
    public func createMetric(_ metric: GuestMetric) async {
        await withLoading {
            do {
                // Validate metric creation
                try MetricValidator.validateMetricCreation(metric, existingMetrics: metrics)
                
                // Create metric in repository
                let createdMetric = try await guestRepository.createMetric(metric)
                
                logger.info("Created metric: \(createdMetric.name)")
                successMessage = "Metric '\(createdMetric.name)' created successfully"
                
            } catch {
                await handleError(error, message: "Failed to create metric")
            }
        }
    }
    
    public func updateMetric(_ metric: GuestMetric) async {
        await withLoading {
            do {
                // Validate metric update
                try MetricValidator.validateMetricUpdate(metric, existingMetrics: metrics)
                
                // Update metric in repository
                let updatedMetric = try await guestRepository.updateMetric(metric)
                
                logger.info("Updated metric: \(updatedMetric.name)")
                successMessage = "Metric '\(updatedMetric.name)' updated successfully"
                
                // Clear editing state
                editingMetric = nil
                isEditingMetric = false
                
            } catch {
                await handleError(error, message: "Failed to update metric")
            }
        }
    }
    
    public func deleteMetric(_ metricId: String) async {
        await withLoading {
            do {
                // Get metric details for validation
                guard let metric = metrics.first(where: { $0.id == metricId }) else {
                    throw MetricValidator.ValidationError.metricNotFound
                }
                
                // For now, assume no entries check - in real implementation, check via repository
                let hasEntries = false // This should be checked via repository
                
                // Validate deletion
                try MetricValidator.validateMetricDeletion(
                    metricId: metricId,
                    existingMetrics: metrics,
                    hasEntries: hasEntries
                )
                
                // Delete metric from repository
                try await guestRepository.deleteMetric(metricId)
                
                logger.info("Deleted metric: \(metric.name)")
                successMessage = "Metric '\(metric.name)' deleted successfully"
                
            } catch {
                await handleError(error, message: "Failed to delete metric")
            }
        }
    }
    
    public func toggleMetricActive(_ metricId: String) async {
        await withLoading {
            do {
                guard let metric = metrics.first(where: { $0.id == metricId }) else {
                    throw MetricValidator.ValidationError.metricNotFound
                }
                
                let updatedMetric = metric.updating(isActive: !metric.isActive)
                try await guestRepository.updateMetric(updatedMetric)
                
                let status = updatedMetric.isActive ? "activated" : "deactivated"
                logger.info("Metric \(status): \(updatedMetric.name)")
                successMessage = "Metric '\(updatedMetric.name)' \(status)"
                
            } catch {
                await handleError(error, message: "Failed to update metric status")
            }
        }
    }
    
    public func reorderMetrics(_ metrics: [GuestMetric]) async {
        await withLoading {
            do {
                // Update display order
                var updatedMetrics: [GuestMetric] = []
                for (index, metric) in metrics.enumerated() {
                    let updatedMetric = metric.updating(displayOrder: index)
                    updatedMetrics.append(updatedMetric)
                }
                
                // Update all metrics in repository
                for metric in updatedMetrics {
                    _ = try await guestRepository.updateMetric(metric)
                }
                
                logger.info("Reordered \(updatedMetrics.count) metrics")
                successMessage = "Metrics reordered successfully"
                
            } catch {
                await handleError(error, message: "Failed to reorder metrics")
            }
        }
    }
    
    // MARK: - Template Actions
    
    public func showTemplateSelection() {
        selectedTemplates.removeAll()
        isShowingTemplates = true
    }
    
    public func hideTemplateSelection() {
        isShowingTemplates = false
        selectedTemplates.removeAll()
    }
    
    public func toggleTemplateSelection(_ templateId: String) {
        if selectedTemplates.contains(templateId) {
            selectedTemplates.remove(templateId)
        } else {
            selectedTemplates.insert(templateId)
        }
    }
    
    public func createMetricsFromTemplates() async {
        await withLoading {
            do {
                let selectedTemplateObjects = availableTemplates.filter { template in
                    selectedTemplates.contains(template.name) // Using name as ID for simplicity
                }
                
                // Validate template selection
                try MetricValidator.validateTemplateSelection(selectedTemplateObjects, existingMetrics: metrics)
                
                // Convert templates to metrics
                let metricsToCreate = selectedTemplateObjects.map { $0.toGuestMetric() }
                
                // Create metrics in batch
                let createdMetrics = try await guestRepository.createMetrics(metricsToCreate)
                
                logger.info("Created \(createdMetrics.count) metrics from templates")
                successMessage = "Created \(createdMetrics.count) metrics from templates"
                
                // Hide template selection
                hideTemplateSelection()
                
            } catch {
                await handleError(error, message: "Failed to create metrics from templates")
            }
        }
    }
    
    // MARK: - Navigation Actions
    
    public func startCreatingMetric() {
        isCreatingMetric = true
        creationError = nil
    }
    
    public func cancelCreatingMetric() {
        isCreatingMetric = false
        creationError = nil
    }
    
    public func startEditingMetric(_ metric: GuestMetric) {
        editingMetric = metric
        isEditingMetric = true
    }
    
    public func cancelEditingMetric() {
        editingMetric = nil
        isEditingMetric = false
    }
    
    // MARK: - Search and Filter Actions
    
    public func clearSearch() {
        searchText = ""
    }
    
    public func clearTypeFilter() {
        selectedMetricType = nil
    }
    
    public func clearAllFilters() {
        searchText = ""
        selectedMetricType = nil
        showInactiveMetrics = false
    }
    
    // MARK: - Helper Methods
    
    private func sortedMetrics(_ metrics: [GuestMetric], by sortOption: SortOption) -> [GuestMetric] {
        switch sortOption {
        case .displayOrder:
            return metrics.sorted { $0.displayOrder < $1.displayOrder }
        case .name:
            return metrics.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .type:
            return metrics.sorted { $0.type.displayName.localizedCompare($1.type.displayName) == .orderedAscending }
        case .dateCreated:
            return metrics.sorted { $0.createdAt > $1.createdAt }
        case .dateUpdated:
            return metrics.sorted { $0.updatedAt > $1.updatedAt }
        }
    }
    
    private func withLoading<T>(_ action: () async throws -> T) async rethrows -> T {
        setLoading(true)
        defer { setLoading(false) }
        return try await action()
    }
    
    private func handleError(_ error: Error, message: String) async {
        self.metricsError = error
        logger.error("\(message): \(error.localizedDescription)")
        
        // Set specific error messages for UI
        if let validationError = error as? MetricValidator.ValidationError {
            creationError = validationError.localizedDescription
        }
    }
    
    // MARK: - Cleanup
    
    public override func clearError() {
        metricsError = nil
        creationError = nil
    }
    
    public func clearSuccessMessage() {
        successMessage = nil
    }
}

// MARK: - Sort Options

public extension MetricsViewModel {
    enum SortOption: String, CaseIterable {
        case displayOrder = "display_order"
        case name = "name"
        case type = "type"
        case dateCreated = "date_created"
        case dateUpdated = "date_updated"
        
        public var displayName: String {
            switch self {
            case .displayOrder:
                return "Display Order"
            case .name:
                return "Name"
            case .type:
                return "Type"
            case .dateCreated:
                return "Date Created"
            case .dateUpdated:
                return "Date Updated"
            }
        }
        
        public var iconName: String {
            switch self {
            case .displayOrder:
                return "list.number"
            case .name:
                return "textformat.abc"
            case .type:
                return "tag"
            case .dateCreated:
                return "calendar.badge.plus"
            case .dateUpdated:
                return "calendar.badge.clock"
            }
        }
    }
}

// MARK: - Template Categories Helper

public extension MetricsViewModel {
    
    /// Get available templates grouped by category
    var templateCategories: [DefaultMetric.TemplateCategory: [DefaultMetric]] {
        var categories: [DefaultMetric.TemplateCategory: [DefaultMetric]] = [:]
        
        for category in DefaultMetric.TemplateCategory.allCases where category != .custom {
            categories[category] = category.templates
        }
        
        return categories
    }
    
    /// Get templates that are not already created as metrics
    var availableNewTemplates: [DefaultMetric] {
        let existingNames = Set(metrics.map { $0.name.lowercased() })
        return availableTemplates.filter { !existingNames.contains($0.name.lowercased()) }
    }
    
    /// Check if template is already used
    func isTemplateUsed(_ template: DefaultMetric) -> Bool {
        return metrics.contains { $0.name.lowercased() == template.name.lowercased() }
    }
    
    /// Get suggested templates based on existing metrics
    func getSuggestedTemplates() -> [DefaultMetric] {
        let existingTypes = Set(metrics.map { $0.type })
        
        // Suggest templates of types not yet used
        return availableNewTemplates.filter { template in
            !existingTypes.contains(template.type) ||
            DefaultMetric.TemplateCategory.essential.templates.contains { $0.name == template.name }
        }
    }
}