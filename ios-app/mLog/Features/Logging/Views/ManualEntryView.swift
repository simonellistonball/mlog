//
//  ManualEntryView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import PhotosUI
import Combine

/// View for manual entry with type-specific input forms
public struct ManualEntryView: View {
    
    // MARK: - Properties
    
    @ObservedObject private var viewModel: LoggingViewModel
    @Environment(\.presentationMode) private var presentationMode
    
    // MARK: - State
    
    @State private var selectedMetric: GuestMetric?
    @State private var showingMetricPicker = false
    @State private var showingDatePicker = false
    @State private var showingPhotoPicker = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showingVoiceInput = false
    @StateObject private var voiceInputViewModel = VoiceInputViewModel()
    @FocusState private var focusedField: FormField?
    
    // MARK: - Form Fields
    
    private enum FormField: Hashable {
        case numericValue
        case textValue
        case notes
        case durationHours
        case durationMinutes
    }
    
    private var metric: GuestMetric? {
        return selectedMetric ?? viewModel.selectedMetric
    }
    
    private var isFormValid: Bool {
        guard let metric = metric else { return false }
        
        // Check if there are any validation errors
        if !viewModel.validationErrors.isEmpty {
            return false
        }
        
        // Basic presence check for required fields
        switch metric.type {
        case .text:
            return !viewModel.manualEntryFormState.textValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .photo:
            return viewModel.manualEntryFormState.photoPath != nil
        default:
            return true
        }
    }
    
    // MARK: - Initialization
    
    public init(viewModel: LoggingViewModel) {
        self.viewModel = viewModel
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background
                    .ignoresSafeArea()
                
                if let metric = metric {
                    formContent(for: metric)
                } else {
                    metricSelectionView
                }
            }
            .navigationTitle("Manual Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Log") {
                        Task {
                            await viewModel.logManualEntry()
                            if !viewModel.hasError {
                                presentationMode.wrappedValue.dismiss()
                            }
                        }
                    }
                    .disabled(!isFormValid || viewModel.isLoading)
                    .fontWeight(.semibold)
                }
            }
            .alert("Error", isPresented: $viewModel.hasError) {
                Button("OK") {
                    viewModel.clearError()
                }
            } message: {
                Text(viewModel.errorMessage ?? "An unknown error occurred")
            }
        }
        .onAppear {
            if let preselectedMetric = viewModel.selectedMetric {
                selectedMetric = preselectedMetric
                viewModel.resetManualEntryForm()
            }
        }
        .onChange(of: selectedMetric) { metric in
            viewModel.setSelectedMetric(metric)
        }
    }
    
    // MARK: - Metric Selection View
    
    @ViewBuilder
    private var metricSelectionView: some View {
        VStack(spacing: Spacing.xl) {
            // Header
            VStack(spacing: Spacing.md) {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.system(size: 48))
                    .foregroundColor(Colors.primary)
                
                Text("Select Metric")
                    .font(Typography.title2(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Text("Choose which metric you'd like to log an entry for.")
                    .font(Typography.body(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            // Metric List
            ScrollView {
                LazyVStack(spacing: Spacing.sm) {
                    ForEach(viewModel.metrics) { metric in
                        MetricSelectionCard(
                            metric: metric,
                            onTap: {
                                selectedMetric = metric
                            }
                        )
                    }
                }
                .padding()
            }
        }
    }
    
    // MARK: - Form Content
    
    @ViewBuilder
    private func formContent(for metric: GuestMetric) -> some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                // Metric Header
                metricHeader(for: metric)
                
                // Timestamp Section
                timestampSection
                
                // Value Input Section
                valueInputSection(for: metric)
                
                // Notes Section
                notesSection
                
                // Submit Button
                submitButton
            }
            .padding()
        }
        .sheet(isPresented: $showingDatePicker) {
            DatePickerSheet(
                selectedDate: $viewModel.manualEntryFormState.timestamp,
                onDismiss: { showingDatePicker = false }
            )
        }
        .photosPicker(
            isPresented: $showingPhotoPicker,
            selection: $photoPickerItem,
            matching: .images
        )
        .onChange(of: photoPickerItem) { item in
            handlePhotoSelection(item)
        }
        .voiceInputSheet(
            isPresented: $showingVoiceInput,
            viewModel: voiceInputViewModel,
            onTranscriptAccepted: { transcript in
                handleVoiceInputResult(transcript)
            }
        )
    }
    
    // MARK: - Metric Header
    
    @ViewBuilder
    private func metricHeader(for metric: GuestMetric) -> some View {
        MLCard(style: .outlined, size: .medium) {
            HStack(spacing: Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Colors.color(for: metric.type).opacity(0.1))
                        .frame(width: 48, height: 48)
                    
                    Image(systemName: metric.displayIcon)
                        .font(Typography.title2(.medium))
                        .foregroundColor(Colors.color(for: metric.type))
                }
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(metric.name)
                        .font(Typography.headline(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    Text(metric.type.displayName)
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    if let description = metric.description {
                        Text(description)
                            .font(Typography.caption1(.regular))
                            .foregroundColor(Colors.textTertiary)
                            .lineLimit(2)
                    }
                }
                
                Spacer()
                
                Button("Change") {
                    selectedMetric = nil
                }
                .font(Typography.callout(.medium))
                .foregroundColor(Colors.primary)
            }
        }
    }
    
    // MARK: - Timestamp Section
    
    @ViewBuilder
    private var timestampSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("When")
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Button(action: { showingDatePicker = true }) {
                HStack {
                    Image(systemName: "clock")
                        .foregroundColor(Colors.primary)
                    
                    Text(formatTimestamp(viewModel.manualEntryFormState.timestamp))
                        .font(Typography.callout(.regular))
                        .foregroundColor(Colors.textPrimary)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .foregroundColor(Colors.textTertiary)
                        .font(Typography.caption1(.medium))
                }
                .padding()
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusMD)
                        .strokeBorder(Colors.border, lineWidth: 1)
                )
            }
            .buttonStyle(PlainButtonStyle())
            
            if let error = viewModel.validationErrors["timestamp"] {
                Text(error)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.error)
            }
        }
    }
    
    // MARK: - Value Input Section
    
    @ViewBuilder
    private func valueInputSection(for metric: GuestMetric) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Value")
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            switch metric.type {
            case .numeric:
                numericInputView(for: metric)
            case .scale:
                scaleInputView(for: metric)
            case .boolean:
                booleanInputView(for: metric)
            case .text:
                textInputView(for: metric)
            case .duration:
                durationInputView(for: metric)
            case .photo:
                photoInputView(for: metric)
            }
            
            if let error = viewModel.validationErrors["value"] {
                Text(error)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.error)
            }
        }
    }
    
    // MARK: - Type-Specific Input Views
    
    @ViewBuilder
    private func numericInputView(for metric: GuestMetric) -> some View {
        if let config = metric.configuration as? NumericConfiguration {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                MLTextField(
                    text: Binding(
                        get: { String(viewModel.manualEntryFormState.numericValue) },
                        set: { 
                            if let value = Double($0) {
                                viewModel.manualEntryFormState.numericValue = value
                                viewModel.validateFormField("value", value: value)
                            }
                        }
                    ),
                    placeholder: "Enter value...",
                    style: .outlined,
                    keyboardType: config.allowsDecimals ? .decimalPad : .numberPad
                )
                .focused($focusedField, equals: .numericValue)
                
                if !config.unit.isEmpty {
                    Text("Unit: \(config.unit)")
                        .font(Typography.caption2(.regular))
                        .foregroundColor(Colors.textTertiary)
                }
                
                if let min = config.minimumValue, let max = config.maximumValue {
                    Text("Range: \(formatNumber(min)) - \(formatNumber(max))")
                        .font(Typography.caption2(.regular))
                        .foregroundColor(Colors.textTertiary)
                }
            }
        }
    }
    
    @ViewBuilder
    private func scaleInputView(for metric: GuestMetric) -> some View {
        if let config = metric.configuration as? ScaleConfiguration {
            VStack(spacing: Spacing.md) {
                // Slider
                VStack(spacing: Spacing.sm) {
                    Slider(
                        value: Binding(
                            get: { Double(viewModel.manualEntryFormState.scaleValue) },
                            set: { 
                                let intValue = Int($0)
                                viewModel.manualEntryFormState.scaleValue = intValue
                                viewModel.validateFormField("value", value: intValue)
                            }
                        ),
                        in: Double(config.minimumValue)...Double(config.maximumValue),
                        step: 1
                    )
                    .tint(Colors.primary)
                    
                    // Scale labels
                    HStack {
                        Text(String(config.minimumValue))
                            .font(Typography.caption2(.medium))
                            .foregroundColor(Colors.textSecondary)
                        
                        Spacer()
                        
                        Text(String(viewModel.manualEntryFormState.scaleValue))
                            .font(Typography.title2(.bold))
                            .foregroundColor(Colors.primary)
                        
                        Spacer()
                        
                        Text(String(config.maximumValue))
                            .font(Typography.caption2(.medium))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                
                // Current label
                if let label = config.labelForValue(viewModel.manualEntryFormState.scaleValue) {
                    Text(label)
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.sm)
                        .background(Colors.primary.opacity(0.1))
                        .cornerRadius(Spacing.radiusSM)
                }
            }
            .padding()
            .background(Colors.surfaceSecondary)
            .cornerRadius(Spacing.radiusMD)
        }
    }
    
    @ViewBuilder
    private func booleanInputView(for metric: GuestMetric) -> some View {
        if let config = metric.configuration as? BooleanConfiguration {
            VStack(spacing: Spacing.md) {
                HStack(spacing: Spacing.lg) {
                    // True Option
                    Button(action: {
                        viewModel.manualEntryFormState.booleanValue = true
                        viewModel.validateFormField("value", value: true)
                    }) {
                        VStack(spacing: Spacing.sm) {
                            ZStack {
                                Circle()
                                    .fill(viewModel.manualEntryFormState.booleanValue ? Colors.success : Colors.surfaceSecondary)
                                    .frame(width: 60, height: 60)
                                
                                Image(systemName: "checkmark")
                                    .font(Typography.title3(.bold))
                                    .foregroundColor(viewModel.manualEntryFormState.booleanValue ? .white : Colors.textTertiary)
                            }
                            
                            Text(config.trueLabel)
                                .font(Typography.callout(.medium))
                                .foregroundColor(viewModel.manualEntryFormState.booleanValue ? Colors.textPrimary : Colors.textSecondary)
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Spacer()
                    
                    // False Option
                    Button(action: {
                        viewModel.manualEntryFormState.booleanValue = false
                        viewModel.validateFormField("value", value: false)
                    }) {
                        VStack(spacing: Spacing.sm) {
                            ZStack {
                                Circle()
                                    .fill(!viewModel.manualEntryFormState.booleanValue ? Colors.error : Colors.surfaceSecondary)
                                    .frame(width: 60, height: 60)
                                
                                Image(systemName: "xmark")
                                    .font(Typography.title3(.bold))
                                    .foregroundColor(!viewModel.manualEntryFormState.booleanValue ? .white : Colors.textTertiary)
                            }
                            
                            Text(config.falseLabel)
                                .font(Typography.callout(.medium))
                                .foregroundColor(!viewModel.manualEntryFormState.booleanValue ? Colors.textPrimary : Colors.textSecondary)
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding()
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
            }
        }
    }
    
    @ViewBuilder
    private func textInputView(for metric: GuestMetric) -> some View {
        if let config = metric.configuration as? TextConfiguration {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                if config.allowsMultiline {
                    TextField("Enter text...", 
                             text: Binding(
                                get: { viewModel.manualEntryFormState.textValue },
                                set: { 
                                    viewModel.manualEntryFormState.textValue = $0
                                    viewModel.validateFormField("value", value: $0)
                                }
                             ), axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .textValue)
                } else {
                    MLTextField(
                        text: Binding(
                            get: { viewModel.manualEntryFormState.textValue },
                            set: { 
                                viewModel.manualEntryFormState.textValue = $0
                                viewModel.validateFormField("value", value: $0)
                            }
                        ),
                        placeholder: "Enter text...",
                        style: .outlined
                    )
                    .focused($focusedField, equals: .textValue)
                }
                
                HStack {
                    Text("\(viewModel.manualEntryFormState.textValue.count)/\(config.maximumLength)")
                        .font(Typography.caption2(.regular))
                        .foregroundColor(Colors.textTertiary)
                    
                    Spacer()
                    
                    if config.minimumLength > 0 {
                        Text("Min: \(config.minimumLength) characters")
                            .font(Typography.caption2(.regular))
                            .foregroundColor(Colors.textTertiary)
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func durationInputView(for metric: GuestMetric) -> some View {
        HStack(spacing: Spacing.md) {
            // Hours
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Hours")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textSecondary)
                
                MLTextField(
                    text: Binding(
                        get: { String(Int(viewModel.manualEntryFormState.durationValue) / 3600) },
                        set: { 
                            if let hours = Int($0) {
                                let minutes = Int(viewModel.manualEntryFormState.durationValue) % 3600 / 60
                                let totalSeconds = hours * 3600 + minutes * 60
                                viewModel.manualEntryFormState.durationValue = TimeInterval(totalSeconds)
                                viewModel.validateFormField("value", value: TimeInterval(totalSeconds))
                            }
                        }
                    ),
                    placeholder: "0",
                    style: .outlined,
                    keyboardType: .numberPad
                )
                .focused($focusedField, equals: .durationHours)
            }
            
            // Minutes
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Minutes")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textSecondary)
                
                MLTextField(
                    text: Binding(
                        get: { String(Int(viewModel.manualEntryFormState.durationValue) % 3600 / 60) },
                        set: { 
                            if let minutes = Int($0) {
                                let hours = Int(viewModel.manualEntryFormState.durationValue) / 3600
                                let totalSeconds = hours * 3600 + minutes * 60
                                viewModel.manualEntryFormState.durationValue = TimeInterval(totalSeconds)
                                viewModel.validateFormField("value", value: TimeInterval(totalSeconds))
                            }
                        }
                    ),
                    placeholder: "0",
                    style: .outlined,
                    keyboardType: .numberPad
                )
                .focused($focusedField, equals: .durationMinutes)
            }
        }
    }
    
    @ViewBuilder
    private func photoInputView(for metric: GuestMetric) -> some View {
        VStack(spacing: Spacing.md) {
            if let photoPath = viewModel.manualEntryFormState.photoPath {
                // Photo preview
                AsyncImage(url: URL(string: photoPath)) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    RoundedRectangle(cornerRadius: Spacing.radiusMD)
                        .fill(Colors.surfaceSecondary)
                        .frame(height: 200)
                        .overlay {
                            ProgressView()
                        }
                }
                .frame(height: 200)
                .cornerRadius(Spacing.radiusMD)
                .overlay(
                    Button("Remove") {
                        viewModel.manualEntryFormState.photoPath = nil
                        viewModel.validateFormField("value", value: "")
                    }
                    .font(Typography.caption1(.medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(.black.opacity(0.7))
                    .cornerRadius(Spacing.radiusSM),
                    alignment: .topTrailing
                )
            } else {
                // Photo picker button
                Button(action: { showingPhotoPicker = true }) {
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 32))
                            .foregroundColor(Colors.primary)
                        
                        Text("Select Photo")
                            .font(Typography.callout(.medium))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text("Tap to choose from photo library")
                            .font(Typography.caption1(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 120)
                    .background(Colors.primary.opacity(0.1))
                    .cornerRadius(Spacing.radiusMD)
                    .overlay(
                        RoundedRectangle(cornerRadius: Spacing.radiusMD)
                            .stroke(
                                Colors.primary.opacity(0.3),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5])
                            )
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    // MARK: - Notes Section
    
    @ViewBuilder
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text("Notes (Optional)")
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Spacer()
                
                // Voice input button for notes
                if voiceInputViewModel.isVoiceAvailable {
                    Button(action: {
                        showingVoiceInput = true
                    }) {
                        HStack(spacing: Spacing.xs) {
                            Image(systemName: "mic.fill")
                                .font(Typography.caption1(.medium))
                            Text("Voice")
                                .font(Typography.caption1(.medium))
                        }
                        .foregroundColor(Colors.primary)
                        .padding(.horizontal, Spacing.sm)
                        .padding(.vertical, Spacing.xs)
                        .background(Colors.primary.opacity(0.1))
                        .cornerRadius(Spacing.radiusSM)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
            TextField("Add any additional notes...", 
                     text: Binding(
                        get: { viewModel.manualEntryFormState.notes },
                        set: { 
                            viewModel.manualEntryFormState.notes = $0
                            viewModel.validateFormField("notes", value: $0)
                        }
                     ), axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...6)
            .focused($focusedField, equals: .notes)
            
            if let error = viewModel.validationErrors["notes"] {
                Text(error)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.error)
            }
        }
    }
    
    // MARK: - Submit Button
    
    @ViewBuilder
    private var submitButton: some View {
        MLButton(
            viewModel.isLoading ? "Logging..." : "Log Entry",
            style: .primary,
            icon: viewModel.isLoading ? nil : "checkmark.circle.fill"
        ) {
            Task {
                await viewModel.logManualEntry()
                if !viewModel.hasError {
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
        .disabled(!isFormValid || viewModel.isLoading)
        .padding(.top, Spacing.md)
    }
    
    // MARK: - Helper Methods
    
    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatNumber(_ number: Double) -> String {
        if number.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(number))
        } else {
            return String(format: "%.1f", number)
        }
    }
    
    private func handlePhotoSelection(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                // In a real app, you would save this to a file and store the path
                // For now, we'll create a placeholder path
                let filename = "photo_\(Date().timeIntervalSince1970).jpg"
                viewModel.manualEntryFormState.photoPath = filename
                viewModel.validateFormField("value", value: filename)
            }
        }
    }
    
    private func handleVoiceInputResult(_ transcript: String) {
        // Append the transcript to existing notes or replace if empty
        let existingNotes = viewModel.manualEntryFormState.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if existingNotes.isEmpty {
            viewModel.manualEntryFormState.notes = transcript
        } else {
            viewModel.manualEntryFormState.notes = existingNotes + "\n\n" + transcript
        }
        
        // Validate the updated notes
        viewModel.validateFormField("notes", value: viewModel.manualEntryFormState.notes)
        
        // Focus the notes field to show the updated content
        focusedField = .notes
    }
}

// MARK: - Metric Selection Card

struct MetricSelectionCard: View {
    
    let metric: GuestMetric
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            MLCard(style: .outlined) {
                HStack(spacing: Spacing.md) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Colors.color(for: metric.type).opacity(0.1))
                            .frame(width: 40, height: 40)
                        
                        Image(systemName: metric.displayIcon)
                            .font(Typography.title3(.medium))
                            .foregroundColor(Colors.color(for: metric.type))
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(metric.name)
                            .font(Typography.callout(.semibold))
                            .foregroundColor(Colors.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        Text(metric.type.displayName)
                            .font(Typography.caption1(.medium))
                            .foregroundColor(Colors.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        if let description = metric.description {
                            Text(description)
                                .font(Typography.caption2(.regular))
                                .foregroundColor(Colors.textTertiary)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    
                    Image(systemName: "chevron.right")
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.textTertiary)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Date Picker Sheet

struct DatePickerSheet: View {
    
    @Binding var selectedDate: Date
    let onDismiss: () -> Void
    
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                DatePicker(
                    "Select Date and Time",
                    selection: $selectedDate,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.wheel)
                .padding()
                
                Spacer()
            }
            .navigationTitle("When")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                        presentationMode.wrappedValue.dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct ManualEntryView_Previews: PreviewProvider {
    static var previews: some View {
        let mockRepository = MockGuestRepository()
        let viewModel = LoggingViewModel(guestRepository: mockRepository)
        
        ManualEntryView(viewModel: viewModel)
            .previewDisplayName("Manual Entry View")
    }
}

// Mock repository for previews - same as in other files
private class MockGuestRepository: GuestRepositoryProtocol {
    @Published private var _metrics: [GuestMetric] = []
    
    var currentSession: AnyPublisher<GuestSession?, Never> {
        Just(nil).eraseToAnyPublisher()
    }
    
    var metrics: AnyPublisher<[GuestMetric], Never> {
        $_metrics.eraseToAnyPublisher()
    }
    
    var entries: AnyPublisher<[GuestEntry], Never> {
        Just([]).eraseToAnyPublisher()
    }
    
    var sessionStatus: AnyPublisher<SessionStatus, Never> {
        Just(.none).eraseToAnyPublisher()
    }
    
    // Implement required methods with mock data
    func initializeSession() async throws -> GuestSession { GuestSession() }
    func getCurrentSession() async throws -> GuestSession? { nil }
    func extendSession(_ session: GuestSession) async throws -> GuestSession { session }
    func endCurrentSession() async throws {}
    func createMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func deleteMetric(_ metricId: String) async throws {}
    func getMetric(id: String) async throws -> GuestMetric? { nil }
    func getMetrics(includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] { metrics }
    func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry { entry }
    func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry { entry }
    func deleteEntry(_ entryId: String) async throws {}
    func getEntry(id: String) async throws -> GuestEntry? { nil }
    func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry] { [] }
    func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry] { entries }
    func deleteEntries(_ entryIds: [String]) async throws {}
    func exportGuestData() async throws -> GuestDataExport { GuestDataExport(session: GuestSession(), metrics: [], entries: []) }
    func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws {}
    func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int { 0 }
    func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? { nil }
    func getLatestEntries() async throws -> [String: GuestEntry] { [:] }
    func cleanupExpiredData() async throws -> Int { 0 }
    func getStorageUsage() async throws -> StorageUsage { StorageUsage(totalSize: 0, sessionSize: 0, metricsSize: 0, entriesSize: 0, sessionCount: 0, metricsCount: 0, entriesCount: 0, databaseFileSize: 0) }
    func optimizeStorage() async throws {}
}

#endif