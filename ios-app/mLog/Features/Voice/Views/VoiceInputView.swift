//
//  VoiceInputView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Main voice input interface with recording and transcript display
public struct VoiceInputView: View {
    
    // MARK: - Properties
    
    @ObservedObject private var viewModel: VoiceInputViewModel
    @Environment(\.presentationMode) private var presentationMode
    
    // MARK: - State
    
    @State private var showingPermissionAlert = false
    @State private var showingErrorAlert = false
    @State private var showingSuccessView = false
    
    // MARK: - Callbacks
    
    let onTranscriptAccepted: ((String) -> Void)?
    let onCancel: (() -> Void)?
    
    // MARK: - Initialization
    
    public init(
        viewModel: VoiceInputViewModel,
        onTranscriptAccepted: ((String) -> Void)? = nil,
        onCancel: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onTranscriptAccepted = onTranscriptAccepted
        self.onCancel = onCancel
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            ZStack {
                Colors.background
                    .ignoresSafeArea()
                
                if viewModel.isVoiceAvailable {
                    mainContent
                } else {
                    unavailableView
                }
            }
            .navigationTitle("Voice Input")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        handleCancel()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if viewModel.hasUsableTranscript {
                        Button("Use") {
                            acceptTranscript()
                        }
                        .fontWeight(.semibold)
                        .foregroundColor(Colors.primary)
                    }
                }
            }
            .alert("Permissions Required", isPresented: $showingPermissionAlert) {
                Button("Settings") {
                    openSettings()
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Voice input requires microphone and speech recognition permissions. Please enable them in Settings.")
            }
            .alert("Error", isPresented: $showingErrorAlert) {
                Button("OK") {
                    viewModel.clearError()
                }
            } message: {
                Text(viewModel.errorMessage ?? "An unknown error occurred")
            }
            .sheet(isPresented: $showingSuccessView) {
                if let success = viewModel.voiceInputSuccess {
                    VoiceInputSuccessView(success: success) {
                        showingSuccessView = false
                        dismissView()
                    }
                }
            }
        }
        .onAppear {
            setupViewBindings()
        }
        .onChange(of: viewModel.showingPermissionRequest) { showing in
            showingPermissionAlert = showing
        }
        .onChange(of: viewModel.hasError) { hasError in
            showingErrorAlert = hasError
        }
        .onChange(of: viewModel.voiceInputSuccess?.id) { successId in
            if successId != nil {
                showingSuccessView = true
            }
        }
    }
    
    // MARK: - Main Content
    
    @ViewBuilder
    private var mainContent: some View {
        VStack(spacing: Spacing.xl) {
            // Status and timer
            recordingStatusView
            
            // Transcript display
            transcriptSection
            
            Spacer()
            
            // Voice recording button
            voiceRecordingButton
            
            // Control buttons
            if viewModel.isRecording {
                recordingControls
            } else if viewModel.hasUsableTranscript {
                transcriptControls
            }
            
            Spacer()
        }
        .padding()
    }
    
    // MARK: - Recording Status View
    
    @ViewBuilder
    private var recordingStatusView: some View {
        VStack(spacing: Spacing.sm) {
            // Status text
            Text(viewModel.recordingStatus)
                .font(Typography.headline(.semibold))
                .foregroundColor(statusColor)
            
            // Timer and progress
            if viewModel.isRecording {
                HStack(spacing: Spacing.lg) {
                    // Duration
                    Text(viewModel.formattedDuration)
                        .font(Typography.title2(.bold))
                        .foregroundColor(Colors.textPrimary)
                        .monospacedDigit()
                    
                    Text("/")
                        .foregroundColor(Colors.textTertiary)
                    
                    // Remaining time
                    Text(viewModel.formattedRemainingTime)
                        .font(Typography.body(.medium))
                        .foregroundColor(Colors.textSecondary)
                        .monospacedDigit()
                }
                
                // Progress bar
                ProgressView(value: viewModel.recordingProgress)
                    .tint(Colors.primary)
                    .scaleEffect(y: 2.0)
                    .padding(.horizontal)
            }
        }
    }
    
    // MARK: - Transcript Section
    
    @ViewBuilder
    private var transcriptSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text("Transcript")
                    .font(Typography.title3(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Spacer()
                
                if viewModel.confidence > 0 {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "waveform")
                            .foregroundColor(confidenceColor)
                        
                        Text(viewModel.confidencePercentage)
                            .font(Typography.caption1(.medium))
                            .foregroundColor(confidenceColor)
                    }
                }
            }
            
            TranscriptDisplayView(
                transcript: viewModel.displayTranscript,
                confidence: viewModel.confidence,
                isRecording: viewModel.isRecording,
                placeholder: "Tap the microphone button and start speaking...",
                maxHeight: 200
            )
        }
    }
    
    // MARK: - Voice Recording Button
    
    @ViewBuilder
    private var voiceRecordingButton: some View {
        VoiceRecordingButton(
            isRecording: viewModel.isRecording,
            audioLevel: viewModel.audioLevel,
            progress: viewModel.recordingProgress,
            isEnabled: viewModel.canStartRecording || viewModel.canStopRecording,
            onTapGesture: {
                handleRecordingButtonTap()
            },
            onLongPressGesture: {
                handleRecordingButtonLongPress()
            }
        )
        .disabled(viewModel.isLoading)
    }
    
    // MARK: - Recording Controls
    
    @ViewBuilder
    private var recordingControls: some View {
        HStack(spacing: Spacing.lg) {
            // Cancel button
            Button(action: {
                handleCancelRecording()
            }) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "xmark")
                    Text("Cancel")
                }
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.error)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .background(Colors.error.opacity(0.1))
                .cornerRadius(Spacing.radiusMD)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Stop button
            Button(action: {
                handleStopRecording()
            }) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "stop.fill")
                    Text("Stop")
                }
                .font(Typography.callout(.semibold))
                .foregroundColor(.white)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .background(Colors.primary)
                .cornerRadius(Spacing.radiusMD)
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
    
    // MARK: - Transcript Controls
    
    @ViewBuilder
    private var transcriptControls: some View {
        HStack(spacing: Spacing.lg) {
            // Clear button
            Button(action: {
                handleClearTranscript()
            }) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "trash")
                    Text("Clear")
                }
                .font(Typography.callout(.medium))
                .foregroundColor(Colors.textSecondary)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Accept button
            Button(action: {
                acceptTranscript()
            }) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "checkmark")
                    Text("Use Transcript")
                }
                .font(Typography.callout(.semibold))
                .foregroundColor(.white)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
                .background(Colors.success)
                .cornerRadius(Spacing.radiusMD)
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
    
    // MARK: - Unavailable View
    
    @ViewBuilder
    private var unavailableView: some View {
        VStack(spacing: Spacing.xl) {
            Image(systemName: "mic.slash.circle.fill")
                .font(.system(size: 64))
                .foregroundColor(Colors.textTertiary)
            
            VStack(spacing: Spacing.md) {
                Text("Voice Input Unavailable")
                    .font(Typography.title2(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Text("Speech recognition is not available on this device or is currently disabled.")
                    .font(Typography.body(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            Button("Use Manual Input Instead") {
                dismissView()
            }
            .font(Typography.callout(.semibold))
            .foregroundColor(Colors.primary)
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
            .background(Colors.primary.opacity(0.1))
            .cornerRadius(Spacing.radiusMD)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Action Handlers
    
    private func handleRecordingButtonTap() {
        if viewModel.isRecording {
            handleStopRecording()
        } else {
            handleStartRecording()
        }
    }
    
    private func handleRecordingButtonLongPress() {
        // Could show recording options or settings
        // For now, just trigger the same action as tap
        handleRecordingButtonTap()
    }
    
    private func handleStartRecording() {
        Task {
            await viewModel.startRecording()
        }
    }
    
    private func handleStopRecording() {
        viewModel.stopRecording()
    }
    
    private func handleCancelRecording() {
        viewModel.cancelRecording()
    }
    
    private func handleClearTranscript() {
        viewModel.clearTranscript()
    }
    
    private func acceptTranscript() {
        guard let processedTranscript = viewModel.processTranscript() else { return }
        
        onTranscriptAccepted?(processedTranscript)
        viewModel.acceptTranscript()
    }
    
    private func handleCancel() {
        if viewModel.isRecording {
            viewModel.cancelRecording()
        }
        
        onCancel?()
        dismissView()
    }
    
    private func dismissView() {
        presentationMode.wrappedValue.dismiss()
    }
    
    private func openSettings() {
        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settingsURL)
        }
    }
    
    // MARK: - Setup
    
    private func setupViewBindings() {
        // Any additional setup needed when view appears
    }
    
    // MARK: - Computed Properties
    
    private var statusColor: Color {
        if viewModel.hasError {
            return Colors.error
        } else if viewModel.isRecording {
            return Colors.primary
        } else if viewModel.hasUsableTranscript {
            return Colors.success
        } else {
            return Colors.textPrimary
        }
    }
    
    private var confidenceColor: Color {
        if viewModel.confidence >= 0.8 {
            return Colors.success
        } else if viewModel.confidence >= 0.6 {
            return Colors.primary
        } else if viewModel.confidence >= 0.4 {
            return Colors.warning
        } else {
            return Colors.error
        }
    }
}

// MARK: - Voice Input Success View

private struct VoiceInputSuccessView: View {
    
    let success: VoiceInputSuccess
    let onDismiss: () -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: Spacing.xl) {
                // Success icon
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundColor(Colors.success)
                
                // Success message
                VStack(spacing: Spacing.md) {
                    Text("Voice Input Complete")
                        .font(Typography.title2(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    Text("Your speech was successfully converted to text.")
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                
                // Transcript summary
                TranscriptDisplayView.summary(
                    transcript: success.transcript,
                    confidence: success.confidence
                )
                
                // Stats
                HStack(spacing: Spacing.xl) {
                    VStack {
                        Text(success.formattedDuration)
                            .font(Typography.title3(.bold))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text("Duration")
                            .font(Typography.caption1(.medium))
                            .foregroundColor(Colors.textSecondary)
                    }
                    
                    VStack {
                        Text(success.confidencePercentage)
                            .font(Typography.title3(.bold))
                            .foregroundColor(Colors.success)
                        
                        Text("Accuracy")
                            .font(Typography.caption1(.medium))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                .padding()
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
                
                Spacer()
            }
            .padding()
            .navigationTitle("Success")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(Colors.primary)
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
struct VoiceInputView_Previews: PreviewProvider {
    static var previews: some View {
        let viewModel = VoiceInputViewModel()
        
        Group {
            VoiceInputView(viewModel: viewModel)
                .previewDisplayName("Voice Input View")
            
            VoiceInputSuccessView(
                success: VoiceInputSuccess(
                    transcript: "This is a sample transcript from voice recognition.",
                    confidence: 0.92,
                    duration: 15.5
                ),
                onDismiss: { }
            )
            .previewDisplayName("Success View")
        }
    }
}
#endif