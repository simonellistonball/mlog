//
//  TranscriptDisplayView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for displaying real-time speech-to-text transcription
public struct TranscriptDisplayView: View {
    
    // MARK: - Properties
    
    let transcript: String
    let confidence: Float
    let isRecording: Bool
    let showConfidence: Bool
    let placeholder: String
    let maxHeight: CGFloat?
    
    // MARK: - State
    
    @State private var typingAnimation: Bool = false
    @State private var scrollToBottom: Bool = false
    
    // MARK: - Initialization
    
    public init(
        transcript: String,
        confidence: Float = 0.0,
        isRecording: Bool = false,
        showConfidence: Bool = true,
        placeholder: String = "Start speaking...",
        maxHeight: CGFloat? = nil
    ) {
        self.transcript = transcript
        self.confidence = confidence
        self.isRecording = isRecording
        self.showConfidence = showConfidence
        self.placeholder = placeholder
        self.maxHeight = maxHeight
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            // Header with confidence indicator
            if showConfidence || isRecording {
                header
            }
            
            // Transcript content
            transcriptContent
        }
        .animation(.easeInOut(duration: 0.3), value: transcript)
        .animation(.easeInOut(duration: 0.2), value: isRecording)
        .onChange(of: transcript) { newTranscript in
            handleTranscriptChange(newTranscript)
        }
        .onAppear {
            startAnimations()
        }
    }
    
    // MARK: - Header
    
    @ViewBuilder
    private var header: some View {
        HStack {
            // Recording indicator
            if isRecording {
                recordingIndicator
            }
            
            // Confidence indicator
            if showConfidence && !transcript.isEmpty {
                confidenceIndicator
            }
            
            Spacer()
            
            // Word count
            if !transcript.isEmpty {
                wordCountIndicator
            }
        }
        .font(Typography.caption1(.medium))
    }
    
    // MARK: - Recording Indicator
    
    @ViewBuilder
    private var recordingIndicator: some View {
        HStack(spacing: Spacing.xs) {
            Circle()
                .fill(Colors.error)
                .frame(width: 8, height: 8)
                .opacity(typingAnimation ? 1.0 : 0.3)
                .animation(
                    .easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true),
                    value: typingAnimation
                )
            
            Text("Recording")
                .foregroundColor(Colors.error)
        }
    }
    
    // MARK: - Confidence Indicator
    
    @ViewBuilder
    private var confidenceIndicator: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: confidenceIcon)
                .foregroundColor(confidenceColor)
                .font(Typography.caption2(.medium))
            
            Text(confidenceText)
                .foregroundColor(confidenceColor)
        }
    }
    
    // MARK: - Word Count Indicator
    
    @ViewBuilder
    private var wordCountIndicator: some View {
        Text("\(wordCount) words")
            .foregroundColor(Colors.textTertiary)
    }
    
    // MARK: - Transcript Content
    
    @ViewBuilder
    private var transcriptContent: some View {
        Group {
            if transcript.isEmpty {
                placeholderContent
            } else {
                actualTranscriptContent
            }
        }
    }
    
    // MARK: - Placeholder Content
    
    @ViewBuilder
    private var placeholderContent: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "waveform")
                .font(.system(size: 32))
                .foregroundColor(Colors.textTertiary)
                .opacity(isRecording ? 1.0 : 0.3)
                .scaleEffect(typingAnimation && isRecording ? 1.1 : 1.0)
                .animation(
                    .easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true),
                    value: typingAnimation
                )
            
            Text(effectivePlaceholder)
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 100)
        .padding()
        .background(Colors.surfaceSecondary.opacity(0.3))
        .cornerRadius(Spacing.radiusMD)
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                .strokeBorder(
                    isRecording ? Colors.primary.opacity(0.5) : Colors.border,
                    lineWidth: isRecording ? 2 : 1
                )
                .animation(.easeInOut(duration: 0.3), value: isRecording)
        )
    }
    
    // MARK: - Actual Transcript Content
    
    @ViewBuilder
    private var actualTranscriptContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    // Transcript text
                    Text(formattedTranscript)
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Colors.surface)
                        .cornerRadius(Spacing.radiusMD)
                        .overlay(
                            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                                .strokeBorder(
                                    isRecording ? Colors.primary.opacity(0.3) : Colors.border,
                                    lineWidth: 1
                                )
                        )
                    
                    // Typing indicator (when recording)
                    if isRecording {
                        typingIndicator
                            .id("typing-indicator")
                    }
                }
                .padding(.horizontal, 1) // Prevent clipping of border
            }
            .frame(maxHeight: maxHeight)
            .onChange(of: scrollToBottom) { _ in
                withAnimation(.easeOut(duration: 0.3)) {
                    proxy.scrollTo("typing-indicator", anchor: .bottom)
                }
            }
        }
    }
    
    // MARK: - Typing Indicator
    
    @ViewBuilder
    private var typingIndicator: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Colors.primary)
                    .frame(width: 4, height: 4)
                    .opacity(typingAnimation ? 1.0 : 0.3)
                    .animation(
                        .easeInOut(duration: 0.6)
                        .repeatForever(autoreverses: true)
                        .delay(Double(index) * 0.2),
                        value: typingAnimation
                    )
            }
            
            Text("Processing...")
                .font(Typography.caption1(.regular))
                .foregroundColor(Colors.textSecondary)
        }
        .padding(.horizontal)
        .padding(.vertical, Spacing.sm)
    }
    
    // MARK: - Helper Methods
    
    private func handleTranscriptChange(_ newTranscript: String) {
        // Auto-scroll when new content is added
        if !newTranscript.isEmpty && newTranscript.count > transcript.count {
            scrollToBottom.toggle()
        }
    }
    
    private func startAnimations() {
        if isRecording {
            typingAnimation = true
        }
    }
    
    // MARK: - Computed Properties
    
    private var effectivePlaceholder: String {
        if isRecording {
            return "Listening..."
        } else {
            return placeholder
        }
    }
    
    private var formattedTranscript: String {
        // Clean up and format the transcript
        let cleaned = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Add proper punctuation if missing
        if !cleaned.isEmpty && !cleaned.hasSuffix(".") && !cleaned.hasSuffix("!") && !cleaned.hasSuffix("?") {
            return cleaned + (isRecording ? "" : ".")
        }
        
        return cleaned
    }
    
    private var wordCount: Int {
        return transcript.split(separator: " ").count
    }
    
    private var confidenceIcon: String {
        if confidence >= 0.8 {
            return "checkmark.seal.fill"
        } else if confidence >= 0.6 {
            return "checkmark.circle"
        } else if confidence >= 0.4 {
            return "exclamationmark.triangle"
        } else {
            return "questionmark.circle"
        }
    }
    
    private var confidenceColor: Color {
        if confidence >= 0.8 {
            return Colors.success
        } else if confidence >= 0.6 {
            return Colors.primary
        } else if confidence >= 0.4 {
            return Colors.warning
        } else {
            return Colors.error
        }
    }
    
    private var confidenceText: String {
        let percentage = Int(confidence * 100)
        return "\(percentage)%"
    }
}

// MARK: - Transcript Display Styles

public extension TranscriptDisplayView {
    
    /// Compact style for inline display
    static func compact(
        transcript: String,
        confidence: Float = 0.0,
        isRecording: Bool = false,
        placeholder: String = "Tap to speak..."
    ) -> some View {
        TranscriptDisplayView(
            transcript: transcript,
            confidence: confidence,
            isRecording: isRecording,
            showConfidence: false,
            placeholder: placeholder,
            maxHeight: 80
        )
        .font(Typography.callout(.regular))
    }
    
    /// Full-screen style for detailed display
    static func fullScreen(
        transcript: String,
        confidence: Float = 0.0,
        isRecording: Bool = false,
        placeholder: String = "Start speaking to see your words appear here..."
    ) -> some View {
        TranscriptDisplayView(
            transcript: transcript,
            confidence: confidence,
            isRecording: isRecording,
            showConfidence: true,
            placeholder: placeholder,
            maxHeight: nil
        )
    }
    
    /// Summary style for displaying final transcript
    static func summary(
        transcript: String,
        confidence: Float = 0.0
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Image(systemName: "quote.bubble.fill")
                    .foregroundColor(Colors.primary)
                
                Text("Voice Input")
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                
                Spacer()
                
                if confidence > 0 {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(Colors.success)
                            .font(Typography.caption2(.medium))
                        
                        Text("\(Int(confidence * 100))%")
                            .font(Typography.caption2(.medium))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
            }
            
            Text(transcript.isEmpty ? "No transcript available" : transcript)
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textPrimary)
                .padding(.vertical, Spacing.sm)
        }
        .padding()
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                .strokeBorder(Colors.border, lineWidth: 1)
        )
    }
}

// MARK: - Preview

#if DEBUG
struct TranscriptDisplayView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // Empty state
            VStack {
                Text("Empty State")
                    .font(.headline)
                
                TranscriptDisplayView(
                    transcript: "",
                    isRecording: false
                )
            }
            .padding()
            .previewDisplayName("Empty")
            
            // Recording state
            VStack {
                Text("Recording State")
                    .font(.headline)
                
                TranscriptDisplayView(
                    transcript: "This is a sample transcript that is being",
                    confidence: 0.75,
                    isRecording: true
                )
            }
            .padding()
            .previewDisplayName("Recording")
            
            // Completed state
            VStack {
                Text("Completed State")
                    .font(.headline)
                
                TranscriptDisplayView(
                    transcript: "This is a complete transcript with high confidence speech recognition results.",
                    confidence: 0.92,
                    isRecording: false
                )
            }
            .padding()
            .previewDisplayName("Completed")
            
            // Compact style
            VStack {
                Text("Compact Style")
                    .font(.headline)
                
                TranscriptDisplayView.compact(
                    transcript: "Short transcript text",
                    confidence: 0.8
                )
            }
            .padding()
            .previewDisplayName("Compact")
        }
        .background(Colors.background)
    }
}
#endif