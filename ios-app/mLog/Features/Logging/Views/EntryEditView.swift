//
//  EntryEditView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import PhotosUI
import Combine

/// View for editing existing entries with timestamp modification
public struct EntryEditView: View {
    
    // MARK: - Properties
    
    let originalEntry: GuestEntry
    let metric: GuestMetric
    @ObservedObject private var viewModel: LoggingViewModel
    
    // MARK: - State
    
    @State private var editedValue: EntryValue
    @State private var editedTimestamp: Date
    @State private var editedNotes: String
    @State private var validationErrors: [String: String] = [:]
    @State private var hasUnsavedChanges = false
    @State private var showingDiscardAlert = false
    @State private var showingDatePicker = false
    @State private var showingPhotoPicker = false
    @State private var photoPickerItem: PhotosPickerItem?
    
    @Environment(\.presentationMode) private var presentationMode
    @FocusState private var focusedField: FormField?
    
    // MARK: - Form Fields
    
    private enum FormField: Hashable {
        case numericValue
        case textValue
        case notes
        case durationHours
        case durationMinutes
    }
    
    // MARK: - Computed Properties
    
    private var isFormValid: Bool {
        return validationErrors.isEmpty && hasValidValue
    }
    
    private var hasValidValue: Bool {
        switch editedValue {
        case .text(let value):
            return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .photo(let path):
            return !path.isEmpty
        case .null:
            return false
        default:
            return true
        }
    }
    
    private var hasChanges: Bool {
        return editedValue != originalEntry.value ||
               editedTimestamp != originalEntry.recordedAt ||
               editedNotes != (originalEntry.notes ?? "")
    }
    
    // MARK: - Initialization
    
    public init(
        entry: GuestEntry,
        metric: GuestMetric,
        viewModel: LoggingViewModel
    ) {
        self.originalEntry = entry
        self.metric = metric
        self.viewModel = viewModel
        
        // Initialize state with current values
        self._editedValue = State(initialValue: entry.value)
        self._editedTimestamp = State(initialValue: entry.recordedAt)
        self._editedNotes = State(initialValue: entry.notes ?? "")
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background
                    .ignoresSafeArea()
                
                formContent
            }
            .navigationTitle("Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(hasChanges ? "Cancel" : "Done") {
                        handleDismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        Task {
                            await saveChanges()
                        }
                    }
                    .disabled(!isFormValid || !hasChanges || viewModel.isLoading)
                    .fontWeight(.semibold)
                }
            }
            .alert("Discard Changes", isPresented: $showingDiscardAlert) {
                Button("Discard", role: .destructive) {
                    presentationMode.wrappedValue.dismiss()
                }
                Button("Keep Editing", role: .cancel) {}
            } message: {
                Text("You have unsaved changes. Are you sure you want to discard them?")
            }
            .alert("Error", isPresented: $viewModel.hasError) {
                Button("OK") {
                    viewModel.clearError()
                }
            } message: {
                Text(viewModel.errorMessage ?? "An unknown error occurred")
            }
        }
        .sheet(isPresented: $showingDatePicker) {
            DatePickerSheet(
                selectedDate: $editedTimestamp,
                onDismiss: { 
                    showingDatePicker = false
                    validateField("timestamp", value: editedTimestamp)
                }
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
        .onChange(of: editedValue) { _ in
            hasUnsavedChanges = true
            validateCurrentValue()
        }
        .onChange(of: editedTimestamp) { _ in
            hasUnsavedChanges = true
            validateField("timestamp", value: editedTimestamp)
        }
        .onChange(of: editedNotes) { _ in
            hasUnsavedChanges = true
            validateField("notes", value: editedNotes)
        }
    }
    
    // MARK: - Form Content
    
    @ViewBuilder
    private var formContent: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                // Header Card
                headerCard
                
                // Current Value Display
                currentValueCard
                
                // Value Editor
                valueEditor
                
                // Timestamp Editor
                timestampEditor
                
                // Notes Editor
                notesEditor
                
                // Change Summary
                if hasChanges {
                    changeSummaryCard
                }
                
                // Save Button
                saveButton
            }
            .padding()
        }
    }
    
    // MARK: - Header Card
    
    @ViewBuilder
    private var headerCard: some View {
        MLCard(style: .outlined) {
            HStack(spacing: Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Colors.color(for: metric.type).opacity(0.1))
                        .frame(width: 48, height: 48)
                    
                    Image(systemName: metric.displayIcon)
                        .font(Typography.title3(.medium))
                        .foregroundColor(Colors.color(for: metric.type))
                }
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(metric.name)
                        .font(Typography.headline(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    Text("Editing \(metric.type.displayName) entry")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Text("Created: \(formatShortTimestamp(originalEntry.createdAt))")
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textTertiary)
                }
                
                Spacer()
            }
        }
    }
    
    // MARK: - Current Value Card
    
    @ViewBuilder
    private var currentValueCard: some View {
        MLCard(style: .filled) {
            VStack(spacing: Spacing.sm) {
                HStack {
                    Text("Current Value")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                    
                    Text("Original Value")
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.textTertiary)
                }
                
                HStack {
                    Text(displayString(for: editedValue))
                        .font(Typography.title3(.bold))
                        .foregroundColor(Colors.color(for: metric.type))
                    
                    Spacer()
                    
                    if hasChanges {
                        Text(originalEntry.displayString(using: metric))
                            .font(Typography.callout(.regular))
                            .foregroundColor(Colors.textTertiary)
                            .strikethrough()
                    }
                }
            }
        }
    }
    
    // MARK: - Value Editor
    
    @ViewBuilder
    private var valueEditor: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Edit Value")
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            switch metric.type {
            case .numeric:
                numericValueEditor
            case .scale:
                scaleValueEditor
            case .boolean:
                booleanValueEditor
            case .text:
                textValueEditor
            case .duration:
                durationValueEditor
            case .photo:
                photoValueEditor
            }
            
            if let error = validationErrors["value"] {
                Text(error)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.error)
            }
        }
    }
    
    // MARK: - Type-Specific Editors
    
    @ViewBuilder
    private var numericValueEditor: some View {
        if let config = metric.configuration as? NumericConfiguration {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                MLTextField(
                    text: Binding(
                        get: { 
                            if case .numeric(let value) = editedValue {
                                return formatNumber(value)
                            }
                            return "0"
                        },
                        set: { 
                            if let value = Double($0) {
                                editedValue = .numeric(value)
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
    private var scaleValueEditor: some View {
        if let config = metric.configuration as? ScaleConfiguration {
            VStack(spacing: Spacing.md) {
                Slider(
                    value: Binding(
                        get: {
                            if case .scale(let value) = editedValue {
                                return Double(value)
                            }
                            return Double(config.minimumValue)
                        },
                        set: { 
                            editedValue = .scale(Int($0))
                        }
                    ),
                    in: Double(config.minimumValue)...Double(config.maximumValue),
                    step: 1
                )
                .tint(Colors.primary)
                
                HStack {
                    Text(String(config.minimumValue))
                        .font(Typography.caption2(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                    
                    if case .scale(let value) = editedValue {
                        VStack {
                            Text(String(value))
                                .font(Typography.title2(.bold))
                                .foregroundColor(Colors.primary)
                            
                            if let label = config.labelForValue(value) {
                                Text(label)
                                    .font(Typography.caption1(.medium))
                                    .foregroundColor(Colors.textSecondary)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    Text(String(config.maximumValue))
                        .font(Typography.caption2(.medium))
                        .foregroundColor(Colors.textSecondary)
                }
            }
            .padding()
            .background(Colors.surfaceSecondary)
            .cornerRadius(Spacing.radiusMD)
        }
    }
    
    @ViewBuilder
    private var booleanValueEditor: some View {
        if let config = metric.configuration as? BooleanConfiguration {
            HStack(spacing: Spacing.lg) {
                Button(action: {
                    editedValue = .boolean(true)
                }) {
                    VStack(spacing: Spacing.sm) {
                        ZStack {
                            Circle()
                                .fill(isBooleanValue(true) ? Colors.success : Colors.surfaceSecondary)
                                .frame(width: 60, height: 60)
                            
                            Image(systemName: "checkmark")
                                .font(Typography.title3(.bold))
                                .foregroundColor(isBooleanValue(true) ? .white : Colors.textTertiary)
                        }
                        
                        Text(config.trueLabel)
                            .font(Typography.callout(.medium))
                            .foregroundColor(isBooleanValue(true) ? Colors.textPrimary : Colors.textSecondary)
                    }
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
                
                Button(action: {
                    editedValue = .boolean(false)
                }) {
                    VStack(spacing: Spacing.sm) {
                        ZStack {
                            Circle()
                                .fill(isBooleanValue(false) ? Colors.error : Colors.surfaceSecondary)
                                .frame(width: 60, height: 60)
                            
                            Image(systemName: "xmark")
                                .font(Typography.title3(.bold))
                                .foregroundColor(isBooleanValue(false) ? .white : Colors.textTertiary)
                        }
                        
                        Text(config.falseLabel)
                            .font(Typography.callout(.medium))
                            .foregroundColor(isBooleanValue(false) ? Colors.textPrimary : Colors.textSecondary)
                    }
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding()
            .background(Colors.surfaceSecondary)
            .cornerRadius(Spacing.radiusMD)
        }
    }
    
    @ViewBuilder
    private var textValueEditor: some View {
        if let config = metric.configuration as? TextConfiguration {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                if config.allowsMultiline {
                    TextField("Enter text...", 
                             text: Binding(
                                get: {
                                    if case .text(let value) = editedValue {
                                        return value
                                    }
                                    return ""
                                },
                                set: { 
                                    editedValue = .text($0)
                                }
                             ), axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                        .focused($focusedField, equals: .textValue)
                } else {
                    MLTextField(
                        text: Binding(
                            get: {
                                if case .text(let value) = editedValue {
                                    return value
                                }
                                return ""
                            },
                            set: { 
                                editedValue = .text($0)
                            }
                        ),
                        placeholder: "Enter text...",
                        style: .outlined
                    )
                    .focused($focusedField, equals: .textValue)
                }
                
                HStack {
                    if case .text(let value) = editedValue {
                        Text("\(value.count)/\(config.maximumLength)")
                            .font(Typography.caption2(.regular))
                            .foregroundColor(Colors.textTertiary)
                    }
                    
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
    private var durationValueEditor: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Hours")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textSecondary)
                
                MLTextField(
                    text: Binding(
                        get: {
                            if case .duration(let interval) = editedValue {
                                return String(Int(interval) / 3600)
                            }
                            return "0"
                        },
                        set: { 
                            if let hours = Int($0) {
                                let currentMinutes = getCurrentDurationMinutes()
                                let totalSeconds = hours * 3600 + currentMinutes * 60
                                editedValue = .duration(TimeInterval(totalSeconds))
                            }
                        }
                    ),
                    placeholder: "0",
                    style: .outlined,
                    keyboardType: .numberPad
                )
                .focused($focusedField, equals: .durationHours)
            }
            
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Minutes")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textSecondary)
                
                MLTextField(
                    text: Binding(
                        get: {
                            if case .duration(let interval) = editedValue {
                                return String(Int(interval) % 3600 / 60)
                            }
                            return "0"
                        },
                        set: { 
                            if let minutes = Int($0) {
                                let currentHours = getCurrentDurationHours()
                                let totalSeconds = currentHours * 3600 + minutes * 60
                                editedValue = .duration(TimeInterval(totalSeconds))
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
    private var photoValueEditor: some View {
        VStack(spacing: Spacing.md) {
            if case .photo(let path) = editedValue, !path.isEmpty {
                AsyncImage(url: URL(string: path)) { image in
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
                    Button("Change Photo") {
                        showingPhotoPicker = true
                    }
                    .font(Typography.caption1(.medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(.black.opacity(0.7))
                    .cornerRadius(Spacing.radiusSM),
                    alignment: .bottomTrailing
                )
            } else {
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
    
    // MARK: - Timestamp Editor
    
    @ViewBuilder
    private var timestampEditor: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Recorded Time")
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            Button(action: { showingDatePicker = true }) {
                HStack {
                    Image(systemName: "clock")
                        .foregroundColor(Colors.primary)
                    
                    Text(formatTimestamp(editedTimestamp))
                        .font(Typography.callout(.regular))
                        .foregroundColor(Colors.textPrimary)
                    
                    Spacer()
                    
                    if editedTimestamp != originalEntry.recordedAt {
                        Text("Changed")
                            .font(Typography.caption1(.medium))
                            .foregroundColor(Colors.warning)
                    }
                    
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
            
            if let error = validationErrors["timestamp"] {
                Text(error)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.error)
            }
        }
    }
    
    // MARK: - Notes Editor
    
    @ViewBuilder
    private var notesEditor: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Notes (Optional)")
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.textPrimary)
            
            TextField("Add any additional notes...", text: $editedNotes, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(3...6)
            .focused($focusedField, equals: .notes)
            
            if let error = validationErrors["notes"] {
                Text(error)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.error)
            }
        }
    }
    
    // MARK: - Change Summary Card
    
    @ViewBuilder
    private var changeSummaryCard: some View {
        MLCard(style: .outlined) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(Colors.warning)
                    
                    Text("Unsaved Changes")
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    Spacer()
                }
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    if editedValue != originalEntry.value {
                        ChangeRow(
                            label: "Value",
                            oldValue: originalEntry.displayString(using: metric),
                            newValue: displayString(for: editedValue)
                        )
                    }
                    
                    if editedTimestamp != originalEntry.recordedAt {
                        ChangeRow(
                            label: "Time",
                            oldValue: formatShortTimestamp(originalEntry.recordedAt),
                            newValue: formatShortTimestamp(editedTimestamp)
                        )
                    }
                    
                    if editedNotes != (originalEntry.notes ?? "") {
                        ChangeRow(
                            label: "Notes",
                            oldValue: originalEntry.notes?.isEmpty == false ? "Has notes" : "No notes",
                            newValue: editedNotes.isEmpty ? "No notes" : "Has notes"
                        )
                    }
                }
            }
        }
    }
    
    // MARK: - Save Button
    
    @ViewBuilder
    private var saveButton: some View {
        MLButton(
            viewModel.isLoading ? "Saving..." : "Save Changes",
            style: .primary,
            icon: viewModel.isLoading ? nil : "checkmark.circle.fill"
        ) {
            Task {
                await saveChanges()
            }
        }
        .disabled(!isFormValid || !hasChanges || viewModel.isLoading)
        .padding(.top, Spacing.md)
    }
    
    // MARK: - Actions
    
    private func handleDismiss() {
        if hasChanges {
            showingDiscardAlert = true
        } else {
            presentationMode.wrappedValue.dismiss()
        }
    }
    
    private func saveChanges() async {
        await viewModel.updateEntry(
            originalEntry,
            newValue: editedValue,
            newTimestamp: editedTimestamp,
            newNotes: editedNotes.isEmpty ? nil : editedNotes
        )
        
        if !viewModel.hasError {
            presentationMode.wrappedValue.dismiss()
        }
    }
    
    // MARK: - Validation
    
    private func validateCurrentValue() {
        validateField("value", value: editedValue)
    }
    
    private func validateField(_ fieldName: String, value: Any) {
        do {
            switch fieldName {
            case "value":
                if let entryValue = value as? EntryValue {
                    _ = try EntryInputValidator.validate(value: entryValue.rawValue, for: metric)
                }
            case "timestamp":
                if let date = value as? Date {
                    try EntryInputValidator.validateTimestamp(date)
                }
            case "notes":
                if let notes = value as? String {
                    _ = try EntryInputValidator.validateNotes(notes)
                }
            default:
                break
            }
            
            validationErrors.removeValue(forKey: fieldName)
            
        } catch let validationError as EntryInputValidator.ValidationError {
            validationErrors[fieldName] = validationError.userFriendlyDescription
        } catch {
            validationErrors[fieldName] = error.localizedDescription
        }
    }
    
    // MARK: - Helper Methods
    
    private func displayString(for value: EntryValue) -> String {
        return metric.displayString(for: value.rawValue)
    }
    
    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatShortTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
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
    
    private func isBooleanValue(_ expectedValue: Bool) -> Bool {
        if case .boolean(let value) = editedValue {
            return value == expectedValue
        }
        return false
    }
    
    private func getCurrentDurationHours() -> Int {
        if case .duration(let interval) = editedValue {
            return Int(interval) / 3600
        }
        return 0
    }
    
    private func getCurrentDurationMinutes() -> Int {
        if case .duration(let interval) = editedValue {
            return Int(interval) % 3600 / 60
        }
        return 0
    }
    
    private func handlePhotoSelection(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                let filename = "photo_\(Date().timeIntervalSince1970).jpg"
                editedValue = .photo(filename)
                validateField("value", value: editedValue)
            }
        }
    }
}

// MARK: - Change Row

struct ChangeRow: View {
    
    let label: String
    let oldValue: String
    let newValue: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(Typography.caption1(.medium))
                .foregroundColor(Colors.textTertiary)
            
            HStack {
                Text(oldValue)
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .strikethrough()
                
                Image(systemName: "arrow.right")
                    .font(Typography.caption2(.medium))
                    .foregroundColor(Colors.textTertiary)
                
                Text(newValue)
                    .font(Typography.caption1(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Spacer()
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct EntryEditView_Previews: PreviewProvider {
    static var previews: some View {
        let mockRepository = MockGuestRepository()
        let viewModel = LoggingViewModel(guestRepository: mockRepository)
        
        let metric = GuestMetric(
            name: "Mood",
            description: "How are you feeling today?",
            type: .scale,
            iconName: "face.smiling"
        )
        
        let entry = GuestEntry(
            metricId: metric.id,
            value: .scale(7),
            notes: "Feeling pretty good today!",
            sessionId: "session-id"
        )
        
        EntryEditView(
            entry: entry,
            metric: metric,
            viewModel: viewModel
        )
        .previewDisplayName("Entry Edit View")
    }
}

// Mock repository for previews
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