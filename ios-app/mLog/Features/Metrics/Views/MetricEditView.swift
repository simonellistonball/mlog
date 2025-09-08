//
//  MetricEditView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for editing existing metrics
public struct MetricEditView: View {
    
    // MARK: - Properties
    
    private let originalMetric: GuestMetric
    public let onCancel: () -> Void
    public let onSave: (GuestMetric) -> Void
    
    // MARK: - Form State
    
    @State private var name: String
    @State private var description: String
    @State private var selectedIcon: String?
    @State private var selectedColor: String?
    @State private var isActive: Bool
    
    // UI State
    @State private var validationErrors: [String] = []
    @State private var showingValidationAlert = false
    @State private var showingDiscardAlert = false
    
    // MARK: - Computed Properties
    
    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var hasChanges: Bool {
        name != originalMetric.name ||
        description != (originalMetric.description ?? "") ||
        selectedIcon != originalMetric.iconName ||
        selectedColor != originalMetric.colorHex ||
        isActive != originalMetric.isActive
    }
    
    // MARK: - Initialization
    
    public init(
        metric: GuestMetric,
        onCancel: @escaping () -> Void,
        onSave: @escaping (GuestMetric) -> Void
    ) {
        self.originalMetric = metric
        self.onCancel = onCancel
        self.onSave = onSave
        
        // Initialize state with current metric values
        self._name = State(initialValue: metric.name)
        self._description = State(initialValue: metric.description ?? "")
        self._selectedIcon = State(initialValue: metric.iconName)
        self._selectedColor = State(initialValue: metric.colorHex)
        self._isActive = State(initialValue: metric.isActive)
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: Spacing.lg) {
                        // Metric Overview
                        metricOverviewSection
                        
                        // Basic Information Section
                        basicInformationSection
                        
                        // Appearance Section
                        appearanceSection
                        
                        // Status Section
                        statusSection
                        
                        // Type Configuration Info
                        typeConfigurationInfoSection
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.lg)
                }
            }
            .navigationTitle("Edit Metric")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        if hasChanges {
                            showingDiscardAlert = true
                        } else {
                            onCancel()
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveMetric()
                    }
                    .disabled(!isValid || !hasChanges)
                }
            }
            .alert("Discard Changes?", isPresented: $showingDiscardAlert) {
                Button("Discard", role: .destructive) {
                    onCancel()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You have unsaved changes. Are you sure you want to discard them?")
            }
            .alert("Validation Errors", isPresented: $showingValidationAlert) {
                Button("OK") {
                    validationErrors.removeAll()
                }
            } message: {
                Text(validationErrors.joined(separator: "\n"))
            }
        }
    }
    
    // MARK: - Metric Overview Section
    
    private var metricOverviewSection: some View {
        MLCard {
            VStack(spacing: Spacing.md) {
                // Current Metric Preview
                HStack(spacing: Spacing.md) {
                    // Icon
                    Image(systemName: selectedIcon ?? originalMetric.displayIcon)
                        .font(.title)
                        .foregroundColor(selectedColor != nil ? Color(hex: selectedColor!) : Colors.primary)
                        .frame(width: 48, height: 48)
                        .background(Colors.surfaceSecondary)
                        .cornerRadius(Spacing.radiusMD)
                    
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(name.isEmpty ? "Metric Name" : name)
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                            .lineLimit(1)
                        
                        Text(originalMetric.type.displayName)
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                        
                        if !isActive {
                            Text("Inactive")
                                .font(Typography.caption2(.medium))
                                .foregroundColor(Colors.warning)
                                .padding(.horizontal, Spacing.xs)
                                .padding(.vertical, 2)
                                .background(Colors.warning.opacity(0.1))
                                .cornerRadius(Spacing.radiusXS)
                        }
                    }
                    
                    Spacer()
                }
                
                // Metric Stats
                metricStatsView
            }
            .padding(Spacing.md)
        }
    }
    
    private var metricStatsView: some View {
        HStack(spacing: Spacing.lg) {
            statItem("Created", value: originalMetric.createdAt.formatted(.dateTime.day().month().year()))
            
            Divider()
                .frame(height: 20)
            
            statItem("Entries", value: "0") // This would be populated from actual data
            
            Divider()
                .frame(height: 20)
            
            statItem("Last Entry", value: "Never") // This would be populated from actual data
        }
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.md)
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
    }
    
    private func statItem(_ title: String, value: String) -> some View {
        VStack(spacing: Spacing.xs) {
            Text(title)
                .font(Typography.caption2(.medium))
                .foregroundColor(Colors.textSecondary)
            
            Text(value)
                .font(Typography.footnote(.semibold))
                .foregroundColor(Colors.textPrimary)
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Basic Information Section
    
    private var basicInformationSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "Basic Information",
                    icon: "info.circle"
                )
                
                // Name Field
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Name *")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    MLTextField(
                        text: $name,
                        placeholder: "Metric name"
                    )
                }
                
                // Description Field
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Description")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    MLTextField(
                        text: $description,
                        placeholder: "What does this metric track?"
                    )
                }
                
                // Type Info (Read-only)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Type")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    HStack {
                        Image(systemName: originalMetric.type.iconName)
                            .foregroundColor(Colors.primary)
                            .frame(width: 24, height: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(originalMetric.type.displayName)
                                .font(Typography.body(.medium))
                                .foregroundColor(Colors.textPrimary)
                            
                            Text("Type cannot be changed after creation")
                                .font(Typography.caption2(.regular))
                                .foregroundColor(Colors.textTertiary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "lock")
                            .foregroundColor(Colors.textTertiary)
                            .font(.caption)
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.sm)
                    .background(Colors.surfaceTertiary)
                    .cornerRadius(Spacing.radiusMD)
                }
            }
            .padding(Spacing.md)
        }
    }
    
    // MARK: - Appearance Section
    
    private var appearanceSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "Appearance",
                    icon: "paintbrush"
                )
                
                HStack(spacing: Spacing.md) {
                    // Icon Selection
                    IconSelectionButton(
                        selectedIcon: $selectedIcon,
                        title: "Icon",
                        placeholder: "Choose an icon"
                    )
                    
                    // Color Selection
                    ColorSelectionButton(
                        selectedColor: $selectedColor,
                        title: "Color",
                        placeholder: "Choose a color"
                    )
                }
                
                // Reset to Default Button
                if selectedIcon != nil || selectedColor != nil {
                    Button {
                        selectedIcon = nil
                        selectedColor = nil
                    } label: {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                                .foregroundColor(Colors.textSecondary)
                            
                            Text("Reset to Default")
                                .font(Typography.body(.medium))
                                .foregroundColor(Colors.textSecondary)
                        }
                        .padding(.vertical, Spacing.xs)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(Spacing.md)
        }
    }
    
    // MARK: - Status Section
    
    private var statusSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "Status",
                    icon: isActive ? "play.circle" : "pause.circle"
                )
                
                Toggle(isOn: $isActive) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Active Metric")
                            .font(Typography.body(.medium))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text(isActive ? "This metric is active and can receive new entries" : "This metric is inactive and hidden from logging")
                            .font(Typography.caption2(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                .toggleStyle(SwitchToggleStyle(tint: Colors.primary))
                
                if !isActive {
                    HStack {
                        Image(systemName: "info.circle")
                            .foregroundColor(Colors.warning)
                        
                        Text("Inactive metrics are hidden from the logging interface but existing entries are preserved.")
                            .font(Typography.caption2(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                    .padding(.top, Spacing.xs)
                }
            }
            .padding(Spacing.md)
        }
    }
    
    // MARK: - Type Configuration Info Section
    
    private var typeConfigurationInfoSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "Configuration",
                    icon: originalMetric.type.iconName
                )
                
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("Configuration settings cannot be changed after metric creation to preserve data integrity.")
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textSecondary)
                    
                    // Show current configuration
                    configurationSummary
                }
            }
            .padding(Spacing.md)
        }
    }
    
    @ViewBuilder
    private var configurationSummary: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            switch originalMetric.type {
            case .numeric:
                if let numericConfig = originalMetric.configuration as? NumericConfiguration {
                    configItem("Unit", value: numericConfig.unit.isEmpty ? "None" : numericConfig.unit)
                    configItem("Range", value: rangeString(min: numericConfig.minimumValue, max: numericConfig.maximumValue))
                    configItem("Decimals", value: numericConfig.allowsDecimals ? "Allowed (\(numericConfig.decimalPlaces) places)" : "Not allowed")
                }
                
            case .scale:
                if let scaleConfig = originalMetric.configuration as? ScaleConfiguration {
                    configItem("Range", value: "\(scaleConfig.minimumValue) - \(scaleConfig.maximumValue)")
                    configItem("Labels", value: scaleConfig.labels?.isEmpty == false ? "Custom labels" : "No labels")
                    configItem("Show Numbers", value: scaleConfig.showNumericValues ? "Yes" : "No")
                }
                
            case .boolean:
                if let booleanConfig = originalMetric.configuration as? BooleanConfiguration {
                    configItem("True Label", value: booleanConfig.trueLabel)
                    configItem("False Label", value: booleanConfig.falseLabel)
                }
                
            case .text:
                if let textConfig = originalMetric.configuration as? TextConfiguration {
                    configItem("Max Length", value: textConfig.maxLength == 0 ? "Unlimited" : "\(textConfig.maxLength) characters")
                    configItem("Multiline", value: textConfig.allowsMultiline ? "Allowed" : "Single line only")
                    configItem("Placeholder", value: textConfig.placeholder)
                }
                
            case .duration:
                if let durationConfig = originalMetric.configuration as? DurationConfiguration {
                    configItem("Unit", value: durationConfig.unit.displayName)
                    configItem("Range", value: durationRangeString(durationConfig))
                }
                
            case .photo:
                if let photoConfig = originalMetric.configuration as? PhotoConfiguration {
                    configItem("Max Photos", value: "\(photoConfig.maxPhotos)")
                    configItem("Annotations", value: photoConfig.allowsAnnotations ? "Allowed" : "Not allowed")
                }
            }
        }
        .padding(.vertical, Spacing.sm)
        .padding(.horizontal, Spacing.md)
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
    }
    
    private func configItem(_ label: String, value: String) -> some View {
        HStack {
            Text("\(label):")
                .font(Typography.caption2(.medium))
                .foregroundColor(Colors.textSecondary)
            
            Spacer()
            
            Text(value)
                .font(Typography.caption2(.regular))
                .foregroundColor(Colors.textPrimary)
        }
    }
    
    // MARK: - Validation
    
    private var nameValidationError: String? {
        if name.isEmpty {
            return nil
        }
        
        if name.count > 100 {
            return "Name cannot exceed 100 characters"
        }
        
        // Check for duplicates excluding current metric
        if name.lowercased() != originalMetric.name.lowercased() {
            // In a real implementation, this would check against existing metrics
            // For now, just basic validation
        }
        
        return nil
    }
    
    // MARK: - Helper Methods
    
    private func rangeString(min: Double?, max: Double?) -> String {
        switch (min, max) {
        case let (min?, max?):
            return "\(min.formatted()) - \(max.formatted())"
        case let (min?, nil):
            return "≥ \(min.formatted())"
        case let (nil, max?):
            return "≤ \(max.formatted())"
        case (nil, nil):
            return "No limits"
        }
    }
    
    private func durationRangeString(_ config: DurationConfiguration) -> String {
        let unit = config.unit.displayName
        
        switch (config.minimumDuration, config.maximumDuration) {
        case let (min?, max?):
            let minValue = min / config.unit.secondsMultiplier
            let maxValue = max / config.unit.secondsMultiplier
            return "\(minValue.formatted()) - \(maxValue.formatted()) \(unit)"
        case let (min?, nil):
            let minValue = min / config.unit.secondsMultiplier
            return "≥ \(minValue.formatted()) \(unit)"
        case let (nil, max?):
            let maxValue = max / config.unit.secondsMultiplier
            return "≤ \(maxValue.formatted()) \(unit)"
        case (nil, nil):
            return "No limits"
        }
    }
    
    // MARK: - Actions
    
    private func saveMetric() {
        do {
            let updatedMetric = try buildUpdatedMetric()
            onSave(updatedMetric)
        } catch {
            validationErrors = [error.localizedDescription]
            showingValidationAlert = true
        }
    }
    
    private func buildUpdatedMetric() throws -> GuestMetric {
        let updatedMetric = originalMetric.updating(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : description.trimmingCharacters(in: .whitespacesAndNewlines),
            isActive: isActive,
            colorHex: selectedColor,
            iconName: selectedIcon
        )
        
        // Validate the updated metric
        // In a real implementation, we'd get existing metrics from the view model
        try MetricValidator.validateMetricUpdate(updatedMetric, existingMetrics: [])
        
        return updatedMetric
    }
}

// MARK: - Section Header

private struct SectionHeader: View {
    let title: String
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(Colors.primary)
            
            Text(title)
                .font(Typography.headline(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Spacer()
        }
    }
}

// MARK: - Preview

#if DEBUG
struct MetricEditView_Previews: PreviewProvider {
    static var previews: some View {
        let sampleMetric = GuestMetric(
            name: "Daily Steps",
            description: "Number of steps taken each day",
            type: .numeric,
            configuration: NumericConfiguration(
                unit: "steps",
                minimumValue: 0,
                maximumValue: 50000,
                allowsDecimals: false
            ),
            colorHex: "#FF6B6B",
            iconName: "figure.walk"
        )
        
        MetricEditView(
            metric: sampleMetric,
            onCancel: {},
            onSave: { _ in }
        )
        .previewDisplayName("Edit Metric")
    }
}
#endif