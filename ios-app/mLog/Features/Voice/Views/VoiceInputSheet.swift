//
//  VoiceInputSheet.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Modal sheet for voice input with compact interface
public struct VoiceInputSheet: View {
    
    // MARK: - Properties
    
    @ObservedObject private var viewModel: VoiceInputViewModel
    @Environment(\.presentationMode) private var presentationMode
    
    // MARK: - State
    
    @State private var dragOffset: CGSize = .zero
    @State private var showingFullInterface = false
    
    // MARK: - Callbacks
    
    let onTranscriptAccepted: ((String) -> Void)?
    let onCancel: (() -> Void)?
    
    // MARK: - Configuration
    
    private let compactHeight: CGFloat = 280
    private let dragThreshold: CGFloat = 100
    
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
        ZStack {
            // Background
            Colors.background
                .ignoresSafeArea()
            
            if viewModel.isVoiceAvailable {
                if showingFullInterface {
                    fullInterface
                } else {
                    compactInterface
                }
            } else {
                unavailableInterface
            }
        }
        .offset(y: dragOffset.height)
        .gesture(
            DragGesture()
                .onChanged { value in
                    if value.translation.height > 0 {
                        dragOffset = value.translation
                    }
                }
                .onEnded { value in
                    if value.translation.height > dragThreshold {
                        dismissSheet()
                    } else {
                        withAnimation(.spring()) {
                            dragOffset = .zero
                        }
                    }
                }
        )
        .presentationDetents([.height(compactHeight), .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(viewModel.isRecording)
    }
    
    // MARK: - Compact Interface
    
    @ViewBuilder
    private var compactInterface: some View {
        VStack(spacing: Spacing.lg) {
            // Header
            sheetHeader
            
            // Voice recording button (large)
            VoiceRecordingButton.large(
                isRecording: viewModel.isRecording,
                audioLevel: viewModel.audioLevel,
                progress: viewModel.recordingProgress,
                isEnabled: viewModel.canStartRecording || viewModel.canStopRecording,
                onTapGesture: {
                    handleRecordingButtonTap()
                }
            )
            .disabled(viewModel.isLoading)
            
            // Status and timer
            statusSection
            
            // Transcript preview
            transcriptPreview
            
            // Action buttons
            actionButtons
            
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Full Interface
    
    @ViewBuilder
    private var fullInterface: some View {
        VoiceInputView(
            viewModel: viewModel,
            onTranscriptAccepted: onTranscriptAccepted,
            onCancel: onCancel
        )
    }
    
    // MARK: - Sheet Header
    
    @ViewBuilder
    private var sheetHeader: some View {
        HStack {
            Button("Cancel") {
                handleCancel()
            }
            .font(Typography.callout(.medium))
            .foregroundColor(Colors.textSecondary)
            
            Spacer()
            
            VStack {
                Text("Voice Input")
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                if viewModel.isRecording {
                    Text("Recording...")
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.primary)
                }
            }
            
            Spacer()
            
            Button("Expand") {
                showingFullInterface = true
            }
            .font(Typography.callout(.medium))
            .foregroundColor(Colors.primary)
        }
    }
    
    // MARK: - Status Section
    
    @ViewBuilder
    private var statusSection: some View {
        VStack(spacing: Spacing.sm) {
            // Status text
            Text(statusText)
                .font(Typography.body(.medium))
                .foregroundColor(statusColor)
                .multilineTextAlignment(.center)
            
            // Timer (when recording)
            if viewModel.isRecording {
                HStack(spacing: Spacing.sm) {
                    Text(viewModel.formattedDuration)
                        .font(Typography.title3(.bold))
                        .foregroundColor(Colors.textPrimary)
                        .monospacedDigit()
                    
                    Text("•")
                        .foregroundColor(Colors.textTertiary)
                    
                    Text("\(Int(viewModel.audioLevel * 100))%")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                }
                
                // Mini progress bar
                ProgressView(value: viewModel.recordingProgress)
                    .tint(Colors.primary)
                    .padding(.horizontal, Spacing.xl)
            }
        }
    }
    
    // MARK: - Transcript Preview
    
    @ViewBuilder
    private var transcriptPreview: some View {
        if !viewModel.transcript.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text("Preview")
                        .font(Typography.caption1(.semibold))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                    
                    if viewModel.confidence > 0 {
                        Text(viewModel.confidencePercentage)
                            .font(Typography.caption2(.medium))
                            .foregroundColor(confidenceColor)
                    }
                }
                
                Text(previewText)
                    .font(Typography.callout(.regular))
                    .foregroundColor(Colors.textPrimary)
                    .lineLimit(2)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.sm)
                    .background(Colors.surfaceSecondary)
                    .cornerRadius(Spacing.radiusSM)
            }
        }
    }
    
    // MARK: - Action Buttons
    
    @ViewBuilder
    private var actionButtons: some View {
        if viewModel.isRecording {
            HStack(spacing: Spacing.md) {
                // Cancel recording
                Button(action: {
                    viewModel.cancelRecording()
                }) {
                    Text("Cancel")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.error)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.sm)
                        .background(Colors.error.opacity(0.1))
                        .cornerRadius(Spacing.radiusSM)
                }
                .buttonStyle(PlainButtonStyle())
                
                // Stop recording
                Button(action: {
                    viewModel.stopRecording()
                }) {
                    Text("Stop")
                        .font(Typography.callout(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.sm)
                        .background(Colors.primary)
                        .cornerRadius(Spacing.radiusSM)
                }
                .buttonStyle(PlainButtonStyle())
            }
        } else if viewModel.hasUsableTranscript {
            HStack(spacing: Spacing.md) {
                // Try again
                Button(action: {
                    viewModel.clearTranscript()
                }) {
                    Text("Try Again")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.sm)
                        .background(Colors.surfaceSecondary)
                        .cornerRadius(Spacing.radiusSM)
                }
                .buttonStyle(PlainButtonStyle())
                
                // Use transcript
                Button(action: {
                    acceptTranscript()
                }) {
                    Text("Use Text")
                        .font(Typography.callout(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.sm)
                        .background(Colors.success)
                        .cornerRadius(Spacing.radiusSM)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    // MARK: - Unavailable Interface
    
    @ViewBuilder
    private var unavailableInterface: some View {
        VStack(spacing: Spacing.lg) {
            sheetHeader
            
            VStack(spacing: Spacing.md) {
                Image(systemName: "mic.slash.circle")
                    .font(.system(size: 48))
                    .foregroundColor(Colors.textTertiary)
                
                Text("Voice Input Unavailable")
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Text("Speech recognition is not available or permissions are not granted.")
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            Button("Use Manual Input") {
                dismissSheet()
            }
            .font(Typography.callout(.medium))
            .foregroundColor(Colors.primary)
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.sm)
            .background(Colors.primary.opacity(0.1))
            .cornerRadius(Spacing.radiusSM)
            
            Spacer()
        }
        .padding()
    }
    
    // MARK: - Action Handlers
    
    private func handleRecordingButtonTap() {
        if viewModel.isRecording {
            viewModel.stopRecording()
        } else {
            Task {
                await viewModel.startRecording()
            }
        }
    }
    
    private func acceptTranscript() {
        guard let processedTranscript = viewModel.processTranscript() else { return }
        
        onTranscriptAccepted?(processedTranscript)
        viewModel.acceptTranscript()
        
        // Dismiss after a short delay to show success
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            dismissSheet()
        }
    }
    
    private func handleCancel() {
        if viewModel.isRecording {
            viewModel.cancelRecording()
        }
        
        onCancel?()
        dismissSheet()
    }
    
    private func dismissSheet() {
        presentationMode.wrappedValue.dismiss()
    }
    
    // MARK: - Computed Properties
    
    private var statusText: String {
        if viewModel.isRecording {
            return "Listening... Speak clearly into the microphone"
        } else if viewModel.hasUsableTranscript {
            return "Voice input captured successfully"
        } else if !viewModel.hasPermissions {
            return "Microphone permissions required"
        } else if viewModel.hasError {
            return viewModel.errorMessage ?? "An error occurred"
        } else {
            return "Tap the microphone to start recording"
        }
    }
    
    private var statusColor: Color {
        if viewModel.hasError {
            return Colors.error
        } else if viewModel.isRecording {
            return Colors.primary
        } else if viewModel.hasUsableTranscript {
            return Colors.success
        } else {
            return Colors.textSecondary
        }
    }
    
    private var confidenceColor: Color {
        if viewModel.confidence >= 0.8 {
            return Colors.success
        } else if viewModel.confidence >= 0.6 {
            return Colors.primary
        } else {
            return Colors.warning
        }
    }
    
    private var previewText: String {
        let maxLength = 80
        let cleanedTranscript = viewModel.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if cleanedTranscript.count > maxLength {
            let index = cleanedTranscript.index(cleanedTranscript.startIndex, offsetBy: maxLength)
            return String(cleanedTranscript[..<index]) + "..."
        }
        
        return cleanedTranscript
    }
}

// MARK: - Sheet Presentation Extension

public extension View {
    
    /// Present voice input as a sheet
    func voiceInputSheet(
        isPresented: Binding<Bool>,
        viewModel: VoiceInputViewModel,
        onTranscriptAccepted: @escaping (String) -> Void
    ) -> some View {
        sheet(isPresented: isPresented) {
            VoiceInputSheet(
                viewModel: viewModel,
                onTranscriptAccepted: onTranscriptAccepted,
                onCancel: {
                    isPresented.wrappedValue = false
                }
            )
        }
    }
}

// MARK: - Preview

#if DEBUG
struct VoiceInputSheet_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // Compact interface - idle
            VoiceInputSheet(
                viewModel: VoiceInputViewModel(),
                onTranscriptAccepted: { _ in },
                onCancel: { }
            )
            .previewDisplayName("Compact - Idle")
            
            // Compact interface - recording
            VoiceInputSheet(
                viewModel: {
                    let vm = VoiceInputViewModel()
                    // Would need to set recording state for preview
                    return vm
                }(),
                onTranscriptAccepted: { _ in },
                onCancel: { }
            )
            .previewDisplayName("Compact - Recording")
        }
    }
}
#endif