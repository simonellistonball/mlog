//
//  MetricCreationView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// View for creating new metrics
public struct MetricCreationView: View {
    
    // MARK: - Properties
    
    @ObservedObject private var viewModel: MetricsViewModel
    public let onCancel: () -> Void
    public let onSave: (GuestMetric) -> Void
    
    // MARK: - Form State
    
    @State private var name = ""
    @State private var description = ""
    @State private var selectedType: MetricType = .numeric
    @State private var selectedIcon: String? = nil
    @State private var selectedColor: String? = nil
    
    // Numeric configuration
    @State private var numericUnit = ""
    @State private var numericMinValue = ""
    @State private var numericMaxValue = ""
    @State private var allowsDecimals = false
    @State private var decimalPlaces = 1
    
    // Scale configuration
    @State private var scaleMinValue = 1
    @State private var scaleMaxValue = 10
    @State private var scaleLabels: [String] = []
    @State private var showNumericValues = true
    
    // Boolean configuration
    @State private var trueLabel = "Yes"
    @State private var falseLabel = "No"
    
    // Text configuration
    @State private var textMaxLength = 0
    @State private var allowsMultiline = true
    @State private var textPlaceholder = "Enter text..."
    
    // Duration configuration
    @State private var durationUnit: DurationConfiguration.DurationUnit = .minutes
    @State private var durationMinValue = ""
    @State private var durationMaxValue = ""
    
    // Photo configuration
    @State private var maxPhotos = 1
    @State private var allowsAnnotations = false
    
    // UI State
    @State private var validationErrors: [String] = []
    @State private var showingValidationAlert = false
    @State private var showingTypeInfo = false
    
    // MARK: - Computed Properties
    
    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var hasChanges: Bool {
        !name.isEmpty || !description.isEmpty || selectedIcon != nil || selectedColor != nil
    }
    
    // MARK: - Initialization
    
    public init(
        viewModel: MetricsViewModel,
        onCancel: @escaping () -> Void,
        onSave: @escaping (GuestMetric) -> Void
    ) {
        self.viewModel = viewModel
        self.onCancel = onCancel
        self.onSave = onSave
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: Spacing.lg) {
                        // Basic Information Section
                        basicInformationSection
                        
                        // Appearance Section
                        appearanceSection
                        
                        // Type Configuration Section
                        typeConfigurationSection
                        
                        // Validation Info
                        validationInfoSection
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.lg)
                }
            }
            .navigationTitle("Create Metric")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        if hasChanges {
                            showCancelConfirmation()
                        } else {
                            onCancel()
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveMetric()
                    }
                    .disabled(!isValid)
                }
            }
            .alert("Validation Errors", isPresented: $showingValidationAlert) {
                Button("OK") {
                    validationErrors.removeAll()
                }
            } message: {
                Text(validationErrors.joined(separator: "\n"))
            }
            .alert(item: Binding<ErrorWrapper?>(
                get: { viewModel.creationError.map { ErrorWrapper(message: $0) } },
                set: { _ in viewModel.clearError() }
            )) { errorWrapper in
                Alert(
                    title: Text("Creation Failed"),
                    message: Text(errorWrapper.message),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
        .onAppear {
            setupInitialValues()
        }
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
                    
                    TextField("e.g., Daily Steps", text: $name)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                
                // Description Field
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Description")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    TextField("What does this metric track?", text: $description, axis: .vertical)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .lineLimit(3...6)
                }
                
                // Type Selection
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack {
                        Text("Type *")
                            .font(Typography.footnote(.medium))
                            .foregroundColor(Colors.textPrimary)
                        
                        Button {
                            showingTypeInfo = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundColor(Colors.primary)
                                .font(.caption)
                        }
                    }
                    
                    typeSelectionPicker
                }
            }
            .padding(Spacing.md)
        }
        .sheet(isPresented: $showingTypeInfo) {
            MetricTypeInfoView()
        }
    }
    
    private var typeSelectionPicker: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(MetricType.allCases, id: \.self) { type in
                Button {
                    selectedType = type
                    resetTypeConfiguration()
                } label: {
                    HStack {
                        Image(systemName: type.iconName)
                            .foregroundColor(selectedType == type ? Colors.onPrimary : Colors.primary)
                            .frame(width: 24, height: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(type.displayName)
                                .font(Typography.body(.medium))
                                .foregroundColor(selectedType == type ? Colors.onPrimary : Colors.textPrimary)
                            
                            Text(type.description)
                                .font(Typography.caption1(.regular))
                                .foregroundColor(selectedType == type ? Colors.onPrimary.opacity(0.8) : Colors.textSecondary)
                                .lineLimit(2)
                        }
                        
                        Spacer()
                        
                        Image(systemName: selectedType == type ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(selectedType == type ? Colors.onPrimary : Colors.textTertiary)
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.sm)
                    .background(
                        selectedType == type ? Colors.primary : Colors.surfaceSecondary
                    )
                    .cornerRadius(Spacing.radiusMD)
                }
                .buttonStyle(PlainButtonStyle())
            }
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
            }
            .padding(Spacing.md)
        }
    }
    
    // MARK: - Type Configuration Section
    
    @ViewBuilder
    private var typeConfigurationSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SectionHeader(
                    title: "\(selectedType.displayName) Configuration",
                    icon: selectedType.iconName
                )
                
                switch selectedType {
                case .numeric:
                    numericConfigurationView
                case .scale:
                    scaleConfigurationView
                case .boolean:
                    booleanConfigurationView
                case .text:
                    textConfigurationView
                case .duration:
                    durationConfigurationView
                case .photo:
                    photoConfigurationView
                }
            }
            .padding(Spacing.md)
        }
    }
    
    // MARK: - Type-Specific Configuration Views
    
    private var numericConfigurationView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // Unit
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Unit")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                TextField("e.g., steps, kg, ml", text: $numericUnit)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
            
            HStack(spacing: Spacing.md) {
                // Min Value
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Min Value")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    TextField("0", text: $numericMinValue)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .keyboardType(.decimalPad)
                }
                
                // Max Value
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Max Value")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    TextField("100", text: $numericMaxValue)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .keyboardType(.decimalPad)
                }
            }
            
            // Decimal Options
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Toggle("Allow Decimals", isOn: $allowsDecimals)
                    .font(Typography.body(.medium))
                
                if allowsDecimals {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Decimal Places: \(decimalPlaces)")
                            .font(Typography.footnote(.medium))
                            .foregroundColor(Colors.textPrimary)
                        
                        Slider(value: Binding(
                            get: { Double(decimalPlaces) },
                            set: { decimalPlaces = Int($0) }
                        ), in: 1...3, step: 1)
                        .tint(Colors.primary)
                    }
                }
            }
        }
    }
    
    private var scaleConfigurationView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                // Min Value
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Min Value")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    Stepper(value: $scaleMinValue, in: 0...19) {
                        Text("\(scaleMinValue)")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textPrimary)
                    }
                }
                
                // Max Value
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Max Value")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    Stepper(value: $scaleMaxValue, in: (scaleMinValue + 1)...20) {
                        Text("\(scaleMaxValue)")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textPrimary)
                    }
                }
            }
            
            // Show Numeric Values
            Toggle("Show Numeric Values", isOn: $showNumericValues)
                .font(Typography.body(.medium))
            
            // Scale Labels
            scaleLabelsEditor
        }
    }
    
    private var scaleLabelsEditor: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Labels (Optional)")
                .font(Typography.footnote(.medium))
                .foregroundColor(Colors.textPrimary)
            
            Text("Add custom labels for each scale point")
                .font(Typography.caption1(.regular))
                .foregroundColor(Colors.textSecondary)
            
            if scaleLabels.isEmpty {
                Button("Add Labels") {
                    setupScaleLabels()
                }
                .font(Typography.body(.medium))
                .foregroundColor(Colors.primary)
            } else {
                ForEach(0..<scaleLabels.count, id: \.self) { index in
                    HStack {
                        Text("\(scaleMinValue + index):")
                            .font(Typography.body(.medium))
                            .foregroundColor(Colors.textPrimary)
                            .frame(width: 30, alignment: .leading)
                        
                        TextField("Label for \(scaleMinValue + index)", text: Binding(
                            get: { scaleLabels.indices.contains(index) ? scaleLabels[index] : "" },
                            set: { 
                                if scaleLabels.indices.contains(index) {
                                    scaleLabels[index] = $0
                                }
                            }
                        ))
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    }
                }
                
                Button("Clear Labels") {
                    scaleLabels.removeAll()
                }
                .font(Typography.body(.medium))
                .foregroundColor(Colors.error)
            }
        }
    }
    
    private var booleanConfigurationView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // True Label
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("True Label")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                TextField("Yes", text: $trueLabel)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
            
            // False Label
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("False Label")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                TextField("No", text: $falseLabel)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
        }
    }
    
    private var textConfigurationView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // Max Length
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Maximum Length (0 = unlimited)")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                Stepper(value: $textMaxLength, in: 0...10000, step: 50) {
                    Text(textMaxLength == 0 ? "Unlimited" : "\(textMaxLength) characters")
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textPrimary)
                }
            }
            
            // Allow Multiline
            Toggle("Allow Multiline Text", isOn: $allowsMultiline)
                .font(Typography.body(.medium))
            
            // Placeholder
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Placeholder")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                TextField("Enter placeholder text...", text: $textPlaceholder)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
            }
        }
    }
    
    private var durationConfigurationView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // Unit Selection
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Unit")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                Picker("Duration Unit", selection: $durationUnit) {
                    ForEach(DurationConfiguration.DurationUnit.allCases, id: \.self) { unit in
                        Text(unit.displayName).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
            }
            
            HStack(spacing: Spacing.md) {
                // Min Duration
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Min Duration")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    TextField("0", text: $durationMinValue)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .keyboardType(.decimalPad)
                }
                
                // Max Duration
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Max Duration")
                        .font(Typography.footnote(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    TextField("24", text: $durationMaxValue)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .keyboardType(.decimalPad)
                }
            }
        }
    }
    
    private var photoConfigurationView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // Max Photos
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Maximum Photos")
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.textPrimary)
                
                Stepper(value: $maxPhotos, in: 1...10) {
                    Text("\(maxPhotos) photo\(maxPhotos == 1 ? "" : "s")")
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textPrimary)
                }
            }
            
            // Allow Annotations
            Toggle("Allow Annotations", isOn: $allowsAnnotations)
                .font(Typography.body(.medium))
        }
    }
    
    // MARK: - Validation Info Section
    
    private var validationInfoSection: some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundColor(Colors.info)
                    
                    Text("Guest Mode Limits")
                        .font(Typography.subheadline(.semibold))
                        .foregroundColor(Colors.textPrimary)
                }
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("• Maximum 5 metrics allowed")
                    Text("• Currently using \(viewModel.metrics.count)/5 slots")
                    Text("• \(viewModel.remainingMetricSlots) slots remaining")
                }
                .font(Typography.caption1(.regular))
                .foregroundColor(Colors.textSecondary)
            }
            .padding(Spacing.md)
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
        
        let existingNames = viewModel.metrics.map { $0.name.lowercased() }
        if existingNames.contains(name.lowercased()) {
            return "A metric with this name already exists"
        }
        
        return nil
    }
    
    // MARK: - Actions
    
    private func setupInitialValues() {
        // Set default values based on type
        resetTypeConfiguration()
    }
    
    private func resetTypeConfiguration() {
        // Reset configuration when type changes
        switch selectedType {
        case .numeric:
            numericUnit = ""
            numericMinValue = ""
            numericMaxValue = ""
            allowsDecimals = false
            decimalPlaces = 1
            
        case .scale:
            scaleMinValue = 1
            scaleMaxValue = 10
            scaleLabels.removeAll()
            showNumericValues = true
            
        case .boolean:
            trueLabel = "Yes"
            falseLabel = "No"
            
        case .text:
            textMaxLength = 0
            allowsMultiline = true
            textPlaceholder = "Enter text..."
            
        case .duration:
            durationUnit = .minutes
            durationMinValue = ""
            durationMaxValue = ""
            
        case .photo:
            maxPhotos = 1
            allowsAnnotations = false
        }
    }
    
    private func setupScaleLabels() {
        let count = scaleMaxValue - scaleMinValue + 1
        scaleLabels = Array(repeating: "", count: count)
    }
    
    private func saveMetric() {
        do {
            let metric = try buildMetric()
            onSave(metric)
        } catch {
            if let validationError = error as? MetricValidator.ValidationError {
                validationErrors = [validationError.localizedDescription]
                showingValidationAlert = true
            } else {
                validationErrors = [error.localizedDescription]
                showingValidationAlert = true
            }
        }
    }
    
    private func buildMetric() throws -> GuestMetric {
        let configuration = try buildConfiguration()
        
        let metric = GuestMetric(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : description.trimmingCharacters(in: .whitespacesAndNewlines),
            type: selectedType,
            configuration: configuration,
            colorHex: selectedColor,
            iconName: selectedIcon
        )
        
        try MetricValidator.validateMetricCreation(metric, existingMetrics: viewModel.metrics)
        
        return metric
    }
    
    private func buildConfiguration() throws -> any MetricConfiguration {
        switch selectedType {
        case .numeric:
            return NumericConfiguration(
                unit: numericUnit,
                minimumValue: numericMinValue.isEmpty ? nil : Double(numericMinValue),
                maximumValue: numericMaxValue.isEmpty ? nil : Double(numericMaxValue),
                allowsDecimals: allowsDecimals,
                decimalPlaces: decimalPlaces
            )
            
        case .scale:
            return ScaleConfiguration(
                minimumValue: scaleMinValue,
                maximumValue: scaleMaxValue,
                labels: scaleLabels.isEmpty ? nil : scaleLabels,
                showNumericValues: showNumericValues
            )
            
        case .boolean:
            return BooleanConfiguration(
                trueLabel: trueLabel,
                falseLabel: falseLabel
            )
            
        case .text:
            return TextConfiguration(
                maxLength: textMaxLength,
                allowsMultiline: allowsMultiline,
                placeholder: textPlaceholder
            )
            
        case .duration:
            return DurationConfiguration(
                unit: durationUnit,
                minimumDuration: durationMinValue.isEmpty ? nil : TimeInterval(Double(durationMinValue) ?? 0) * durationUnit.secondsMultiplier,
                maximumDuration: durationMaxValue.isEmpty ? nil : TimeInterval(Double(durationMaxValue) ?? 0) * durationUnit.secondsMultiplier
            )
            
        case .photo:
            return PhotoConfiguration(
                maxPhotos: maxPhotos,
                allowsAnnotations: allowsAnnotations
            )
        }
    }
    
    private func showCancelConfirmation() {
        // In a real implementation, this would show a confirmation dialog
        onCancel()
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

// MARK: - Metric Type Info View

private struct MetricTypeInfoView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    ForEach(MetricType.allCases, id: \.self) { type in
                        typeInfoCard(type)
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.lg)
            }
            .background(Colors.background)
            .navigationTitle("Metric Types")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func typeInfoCard(_ type: MetricType) -> some View {
        MLCard {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Image(systemName: type.iconName)
                        .foregroundColor(Colors.primary)
                        .frame(width: 24, height: 24)
                    
                    Text(type.displayName)
                        .font(Typography.headline(.semibold))
                        .foregroundColor(Colors.textPrimary)
                }
                
                Text(type.description)
                    .font(Typography.body(.regular))
                    .foregroundColor(Colors.textSecondary)
                
                // Features
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    if type.supportsNumericAnalysis {
                        featureRow("chart.line.uptrend.xyaxis", "Supports trend analysis")
                    }
                    
                    if type.supportsAveraging {
                        featureRow("function", "Can calculate averages")
                    }
                    
                    featureRow("clock", "Timestamped entries")
                }
            }
            .padding(Spacing.md)
        }
    }
    
    private func featureRow(_ icon: String, _ text: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .foregroundColor(Colors.success)
                .font(.caption)
                .frame(width: 16)
            
            Text(text)
                .font(Typography.caption1(.regular))
                .foregroundColor(Colors.textSecondary)
        }
    }
}

// MARK: - Error Wrapper

private struct ErrorWrapper: Identifiable {
    let id = UUID()
    let message: String
}

// MARK: - Preview

#if DEBUG

// Mock repository for previews
private class MockGuestRepository: GuestRepositoryProtocol {
    @Published private var _metrics: [GuestMetric] = []
    @Published private var _entries: [GuestEntry] = []
    @Published private var _sessionStatus: SessionStatus = .none
    
    var currentSession: AnyPublisher<GuestSession?, Never> {
        Just(nil).eraseToAnyPublisher()
    }
    
    var metrics: AnyPublisher<[GuestMetric], Never> {
        $_metrics.eraseToAnyPublisher()
    }
    
    var entries: AnyPublisher<[GuestEntry], Never> {
        $_entries.eraseToAnyPublisher()
    }
    
    var sessionStatus: AnyPublisher<SessionStatus, Never> {
        $_sessionStatus.eraseToAnyPublisher()
    }
    
    // Session Management
    func initializeSession() async throws -> GuestSession { return GuestSession(id: "", createdAt: Date(), lastAccessedAt: Date()) }
    func getCurrentSession() async throws -> GuestSession? { return nil }
    func extendSession(_ session: GuestSession) async throws -> GuestSession { return session }
    func endCurrentSession() async throws {}
    
    // Metric Management
    func createMetric(_ metric: GuestMetric) async throws -> GuestMetric { return metric }
    func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric { return metric }
    func deleteMetric(_ metricId: String) async throws {}
    func getMetric(id: String) async throws -> GuestMetric? { return nil }
    func getMetrics(includeInactive: Bool) async throws -> [GuestMetric] { return [] }
    func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric] { return [] }
    
    // Entry Management
    func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry { return entry }
    func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry { return entry }
    func deleteEntry(_ entryId: String) async throws {}
    func getEntry(id: String) async throws -> GuestEntry? { return nil }
    func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry] { return [] }
    func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry] { return [] }
    func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry] { return [] }
    
    // Batch Operations
    func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] { return metrics }
    func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry] { return entries }
    func deleteEntries(_ entryIds: [String]) async throws {}
    
    // Data Export
    func exportGuestData() async throws -> GuestDataExport { return GuestDataExport(session: GuestSession(id: "", createdAt: Date(), lastAccessedAt: Date()), metrics: [], entries: []) }
    func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws {}
    
    // Analytics and Insights
    func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int { return 0 }
    func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? { return nil }
    func getLatestEntries() async throws -> [String: GuestEntry] { return [:] }
    
    // Data Retention and Cleanup
    func cleanupExpiredData() async throws -> Int { return 0 }
    func getStorageUsage() async throws -> StorageUsage { return StorageUsage(totalSize: 0, sessionSize: 0, metricsSize: 0, entriesSize: 0, sessionCount: 0, metricsCount: 0, entriesCount: 0, databaseFileSize: 0) }
    func optimizeStorage() async throws {}
}

struct MetricCreationView_Previews: PreviewProvider {
    static var previews: some View {
        let mockRepository = MockGuestRepository()
        let viewModel = MetricsViewModel(guestRepository: mockRepository)
        
        MetricCreationView(
            viewModel: viewModel,
            onCancel: {},
            onSave: { _ in }
        )
        .previewDisplayName("Metric Creation")
    }
}
#endif