//
//  VoiceRecordingButton.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Voice recording button with animations and visual feedback
public struct VoiceRecordingButton: View {
    
    // MARK: - Properties
    
    let isRecording: Bool
    let audioLevel: Float
    let progress: Double
    let isEnabled: Bool
    let onTapGesture: () -> Void
    let onLongPressGesture: (() -> Void)?
    
    // MARK: - State
    
    @State private var isPressed: Bool = false
    @State private var pulseAnimation: Bool = false
    @State private var waveAnimation: Bool = false
    
    // MARK: - Animation Properties
    
    private let buttonSize: CGFloat = 80
    private let pulseSize: CGFloat = 120
    private let waveCount: Int = 3
    
    // MARK: - Initialization
    
    public init(
        isRecording: Bool,
        audioLevel: Float = 0.0,
        progress: Double = 0.0,
        isEnabled: Bool = true,
        onTapGesture: @escaping () -> Void,
        onLongPressGesture: (() -> Void)? = nil
    ) {
        self.isRecording = isRecording
        self.audioLevel = audioLevel
        self.progress = progress
        self.isEnabled = isEnabled
        self.onTapGesture = onTapGesture
        self.onLongPressGesture = onLongPressGesture
    }
    
    // MARK: - Body
    
    public var body: some View {
        ZStack {
            // Background waves (when recording)
            if isRecording {
                backgroundWaves
            }
            
            // Progress ring
            if progress > 0 {
                progressRing
            }
            
            // Pulse effect (when recording)
            if isRecording {
                pulseEffect
            }
            
            // Main button
            mainButton
        }
        .animation(.easeInOut(duration: 0.3), value: isRecording)
        .animation(.easeInOut(duration: 0.2), value: isPressed)
        .onAppear {
            startAnimations()
        }
        .onChange(of: isRecording) { recording in
            if recording {
                startRecordingAnimations()
            } else {
                stopRecordingAnimations()
            }
        }
    }
    
    // MARK: - Background Waves
    
    @ViewBuilder
    private var backgroundWaves: some View {
        ForEach(0..<waveCount, id: \.self) { index in
            Circle()
                .strokeBorder(
                    Colors.primary.opacity(0.2 - Double(index) * 0.05),
                    lineWidth: 2
                )
                .frame(
                    width: buttonSize + CGFloat(index + 1) * 20,
                    height: buttonSize + CGFloat(index + 1) * 20
                )
                .scaleEffect(waveAnimation ? 1.3 : 1.0)
                .opacity(waveAnimation ? 0.0 : 0.8)
                .animation(
                    .easeOut(duration: 1.5)
                    .repeatForever(autoreverses: false)
                    .delay(Double(index) * 0.2),
                    value: waveAnimation
                )
        }
    }
    
    // MARK: - Progress Ring
    
    @ViewBuilder
    private var progressRing: some View {
        Circle()
            .strokeBorder(Colors.surfaceSecondary, lineWidth: 4)
            .frame(width: buttonSize + 8, height: buttonSize + 8)
            .overlay(
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        Colors.primary,
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: buttonSize + 8, height: buttonSize + 8)
            )
    }
    
    // MARK: - Pulse Effect
    
    @ViewBuilder
    private var pulseEffect: some View {
        Circle()
            .fill(Colors.primary.opacity(0.3))
            .frame(width: pulseSize, height: pulseSize)
            .scaleEffect(pulseAnimation ? 1.2 : 0.8)
            .opacity(pulseAnimation ? 0.0 : 1.0)
            .animation(
                .easeInOut(duration: 1.0)
                .repeatForever(autoreverses: false),
                value: pulseAnimation
            )
    }
    
    // MARK: - Main Button
    
    @ViewBuilder
    private var mainButton: some View {
        Button(action: onTapGesture) {
            ZStack {
                // Button background
                Circle()
                    .fill(buttonBackgroundColor)
                    .frame(width: buttonSize, height: buttonSize)
                    .scaleEffect(isPressed ? 0.95 : 1.0)
                    .shadow(
                        color: buttonShadowColor,
                        radius: isPressed ? 4 : 8,
                        x: 0,
                        y: isPressed ? 2 : 4
                    )
                
                // Audio level visualization (when recording)
                if isRecording {
                    audioLevelVisualization
                } else {
                    // Microphone icon (when not recording)
                    microphoneIcon
                }
            }
        }
        .buttonStyle(VoiceRecordingButtonStyle(isPressed: $isPressed))
        .disabled(!isEnabled)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in
                    onLongPressGesture?()
                }
        )
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
    }
    
    // MARK: - Audio Level Visualization
    
    @ViewBuilder
    private var audioLevelVisualization: some View {
        ZStack {
            // Center dot
            Circle()
                .fill(Colors.surfaceSecondary)
                .frame(width: 8, height: 8)
            
            // Audio level bars
            ForEach(0..<8, id: \.self) { index in
                let angle = Double(index) * 45.0
                let barHeight = calculateBarHeight(for: index)
                
                RoundedRectangle(cornerRadius: 1)
                    .fill(barColor(for: index))
                    .frame(width: 2, height: barHeight)
                    .offset(y: -(buttonSize / 4))
                    .rotationEffect(.degrees(angle))
                    .animation(
                        .easeInOut(duration: 0.1),
                        value: audioLevel
                    )
            }
        }
    }
    
    // MARK: - Microphone Icon
    
    @ViewBuilder
    private var microphoneIcon: some View {
        Image(systemName: microphoneIconName)
            .font(.system(size: 28, weight: .medium))
            .foregroundColor(microphoneIconColor)
    }
    
    // MARK: - Helper Methods
    
    private func calculateBarHeight(for index: Int) -> CGFloat {
        let baseHeight: CGFloat = 4
        let maxHeight: CGFloat = 16
        
        // Create a wave pattern based on audio level
        let wavePhase = Double(index) / 8.0 * 2.0 * .pi
        let waveAmplitude = sin(wavePhase + Date().timeIntervalSince1970 * 4) * 0.5 + 0.5
        let audioAmplitude = Double(audioLevel) * waveAmplitude
        
        return baseHeight + CGFloat(audioAmplitude) * (maxHeight - baseHeight)
    }
    
    private func barColor(for index: Int) -> Color {
        let intensity = calculateBarHeight(for: index) / 16.0
        
        if intensity > 0.7 {
            return Colors.success
        } else if intensity > 0.4 {
            return Colors.primary
        } else {
            return Colors.textTertiary
        }
    }
    
    private func startAnimations() {
        // Start continuous animations if needed
    }
    
    private func startRecordingAnimations() {
        pulseAnimation = true
        waveAnimation = true
    }
    
    private func stopRecordingAnimations() {
        pulseAnimation = false
        waveAnimation = false
    }
    
    // MARK: - Computed Properties
    
    private var buttonBackgroundColor: Color {
        if !isEnabled {
            return Colors.surfaceSecondary
        } else if isRecording {
            return Colors.primary
        } else {
            return Colors.surface
        }
    }
    
    private var buttonShadowColor: Color {
        if isRecording {
            return Colors.primary.opacity(0.4)
        } else {
            return Color.black.opacity(0.1)
        }
    }
    
    private var microphoneIconName: String {
        if !isEnabled {
            return "mic.slash.fill"
        } else {
            return "mic.fill"
        }
    }
    
    private var microphoneIconColor: Color {
        if !isEnabled {
            return Colors.textTertiary
        } else if isRecording {
            return .white
        } else {
            return Colors.primary
        }
    }
    
    private var accessibilityLabel: String {
        if isRecording {
            return "Stop voice recording"
        } else if !isEnabled {
            return "Voice recording unavailable"
        } else {
            return "Start voice recording"
        }
    }
    
    private var accessibilityHint: String {
        if isRecording {
            return "Tap to stop recording and process speech"
        } else if !isEnabled {
            return "Enable microphone permissions to use voice input"
        } else {
            return "Tap to start recording your voice, long press for options"
        }
    }
}

// MARK: - Voice Recording Button Style

private struct VoiceRecordingButtonStyle: ButtonStyle {
    
    @Binding var isPressed: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { pressed in
                isPressed = pressed
            }
    }
}

// MARK: - Preview Helpers

#if DEBUG
struct VoiceRecordingButton_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // Idle state
            VStack {
                Text("Idle State")
                    .font(.headline)
                
                VoiceRecordingButton(
                    isRecording: false,
                    isEnabled: true,
                    onTapGesture: { }
                )
            }
            .padding()
            .previewDisplayName("Idle")
            
            // Recording state
            VStack {
                Text("Recording State")
                    .font(.headline)
                
                VoiceRecordingButton(
                    isRecording: true,
                    audioLevel: 0.6,
                    progress: 0.3,
                    isEnabled: true,
                    onTapGesture: { }
                )
            }
            .padding()
            .previewDisplayName("Recording")
            
            // Disabled state
            VStack {
                Text("Disabled State")
                    .font(.headline)
                
                VoiceRecordingButton(
                    isRecording: false,
                    isEnabled: false,
                    onTapGesture: { }
                )
            }
            .padding()
            .previewDisplayName("Disabled")
        }
        .background(Colors.background)
    }
}
#endif

// MARK: - Extensions

public extension VoiceRecordingButton {
    
    /// Compact version of the voice recording button
    static func compact(
        isRecording: Bool,
        audioLevel: Float = 0.0,
        progress: Double = 0.0,
        isEnabled: Bool = true,
        onTapGesture: @escaping () -> Void
    ) -> some View {
        VoiceRecordingButton(
            isRecording: isRecording,
            audioLevel: audioLevel,
            progress: progress,
            isEnabled: isEnabled,
            onTapGesture: onTapGesture
        )
        .scaleEffect(0.7)
    }
    
    /// Large version of the voice recording button
    static func large(
        isRecording: Bool,
        audioLevel: Float = 0.0,
        progress: Double = 0.0,
        isEnabled: Bool = true,
        onTapGesture: @escaping () -> Void
    ) -> some View {
        VoiceRecordingButton(
            isRecording: isRecording,
            audioLevel: audioLevel,
            progress: progress,
            isEnabled: isEnabled,
            onTapGesture: onTapGesture
        )
        .scaleEffect(1.3)
    }
}