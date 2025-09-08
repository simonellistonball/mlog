//
//  AudioSessionManager.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import AVFoundation
import Combine

/// Manager for configuring and managing audio sessions for voice recording
@MainActor
public final class AudioSessionManager: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Whether the audio session is currently active
    @Published public private(set) var isSessionActive: Bool = false
    
    /// Current audio session category
    @Published public private(set) var sessionCategory: AVAudioSession.Category = .playAndRecord
    
    /// Current audio route (e.g., speaker, headphones)
    @Published public private(set) var currentRoute: AVAudioSessionRouteDescription?
    
    /// Whether the session is optimized for voice recording
    @Published public private(set) var isOptimizedForRecording: Bool = false
    
    /// Current input gain level (0.0 to 1.0)
    @Published public private(set) var inputGain: Float = 0.0
    
    /// Whether the input is currently available
    @Published public private(set) var isInputAvailable: Bool = false
    
    // MARK: - Private Properties
    
    private let audioSession: AVAudioSession
    private let logger: Logger
    private var cancellables = Set<AnyCancellable>()
    private var routeChangeObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    
    // MARK: - Initialization
    
    public init(logger: Logger = Logger.shared) {
        self.audioSession = AVAudioSession.sharedInstance()
        self.logger = logger
        
        setupAudioSessionObservers()
        updateSessionStatus()
    }
    
    deinit {
        // Clean up is handled by the caller
    }
    
    // MARK: - Setup
    
    private func setupAudioSessionObservers() {
        // Observe route changes (headphones connected/disconnected, etc.)
        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor in
                self?.handleRouteChange(notification)
            }
        }
        
        // Observe audio interruptions (phone calls, etc.)
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor in
                self?.handleInterruption(notification)
            }
        }
    }
    
    private func cleanupObservers() {
        if let observer = routeChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        
        if let observer = interruptionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    // MARK: - Session Management
    
    /// Configure and activate audio session for voice recording
    public func activateRecordingSession() async throws {
        do {
            // Configure session for recording
            try audioSession.setCategory(
                .playAndRecord,
                mode: .measurement, // Optimized for accurate recording
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            
            // Set preferred settings for voice recording
            try audioSession.setPreferredSampleRate(44100.0)
            try audioSession.setPreferredIOBufferDuration(0.005) // 5ms for low latency
            try audioSession.setPreferredInputNumberOfChannels(1) // Mono recording
            
            // Activate the session
            try audioSession.setActive(true, options: [])
            
            isSessionActive = true
            isOptimizedForRecording = true
            sessionCategory = .playAndRecord
            
            updateSessionStatus()
            
            logger.info("Audio session activated for recording")
            
        } catch {
            logger.error("Failed to activate recording session: \(error)")
            throw VoiceRecognitionError.audioEngineFailure(error.localizedDescription)
        }
    }
    
    /// Deactivate the audio session
    public func deactivateSession() {
        do {
            try audioSession.setActive(false, options: .notifyOthersOnDeactivation)
            isSessionActive = false
            isOptimizedForRecording = false
            
            logger.info("Audio session deactivated")
            
        } catch {
            logger.error("Failed to deactivate audio session: \(error)")
        }
        
        updateSessionStatus()
    }
    
    /// Temporarily suspend the session (for interruptions)
    public func suspendSession() {
        guard isSessionActive else { return }
        
        do {
            try audioSession.setActive(false)
            logger.info("Audio session suspended")
        } catch {
            logger.error("Failed to suspend audio session: \(error)")
        }
    }
    
    /// Resume the session after suspension
    public func resumeSession() async throws {
        guard !isSessionActive else { return }
        
        try await activateRecordingSession()
        logger.info("Audio session resumed")
    }
    
    // MARK: - Session Configuration
    
    /// Configure session for different recording scenarios
    public func configureForScenario(_ scenario: RecordingScenario) async throws {
        guard isSessionActive else {
            throw VoiceRecognitionError.audioEngineFailure("Audio session not active")
        }
        
        do {
            switch scenario {
            case .voiceRecognition:
                // Optimized for speech recognition
                try audioSession.setCategory(
                    .playAndRecord,
                    mode: .measurement,
                    options: [.defaultToSpeaker, .allowBluetooth]
                )
                try audioSession.setPreferredSampleRate(16000.0) // Lower sample rate for speech
                
            case .highQualityRecording:
                // High quality audio recording
                try audioSession.setCategory(
                    .record,
                    mode: .measurement,
                    options: [.allowBluetooth]
                )
                try audioSession.setPreferredSampleRate(44100.0)
                
            case .backgroundRecording:
                // Background compatible recording
                try audioSession.setCategory(
                    .playAndRecord,
                    mode: .voiceChat,
                    options: [.mixWithOthers, .allowBluetooth]
                )
            }
            
            logger.info("Audio session configured for scenario: \(scenario)")
            
        } catch {
            logger.error("Failed to configure session for scenario \(scenario): \(error)")
            throw VoiceRecognitionError.audioEngineFailure(error.localizedDescription)
        }
    }
    
    // MARK: - Input Monitoring
    
    /// Start monitoring input levels
    public func startInputMonitoring() {
        guard isSessionActive else { return }
        
        // Monitor input availability
        isInputAvailable = audioSession.isInputAvailable
        
        // Get input gain if available
        if let inputNode = audioSession.currentRoute.inputs.first {
            // Note: Input gain access requires additional configuration
            // This is a simplified implementation
            inputGain = 0.5 // Default middle gain
        }
        
        logger.info("Started input monitoring - Available: \(isInputAvailable)")
    }
    
    /// Stop monitoring input levels
    public func stopInputMonitoring() {
        inputGain = 0.0
        logger.info("Stopped input monitoring")
    }
    
    // MARK: - Route Information
    
    /// Get current audio route description
    public var routeDescription: String {
        guard let route = currentRoute else { return "No route" }
        
        let inputs = route.inputs.map { $0.portName }.joined(separator: ", ")
        let outputs = route.outputs.map { $0.portName }.joined(separator: ", ")
        
        return "Input: \(inputs.isEmpty ? "None" : inputs), Output: \(outputs.isEmpty ? "None" : outputs)"
    }
    
    /// Whether headphones are connected
    public var hasHeadphonesConnected: Bool {
        guard let route = currentRoute else { return false }
        
        return route.outputs.contains { output in
            output.portType == .headphones || 
            output.portType == .bluetoothA2DP || 
            output.portType == .bluetoothHFP
        }
    }
    
    /// Whether external microphone is connected
    public var hasExternalMicrophoneConnected: Bool {
        guard let route = currentRoute else { return false }
        
        return route.inputs.contains { input in
            input.portType != .builtInMic
        }
    }
    
    // MARK: - Private Methods
    
    private func updateSessionStatus() {
        sessionCategory = audioSession.category
        currentRoute = audioSession.currentRoute
        isInputAvailable = audioSession.isInputAvailable
        
        if isSessionActive {
            startInputMonitoring()
        }
    }
    
    private func handleRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
            return
        }
        
        logger.info("Audio route changed: \(reason.displayName)")
        
        updateSessionStatus()
        
        // Handle specific route change scenarios
        switch reason {
        case .newDeviceAvailable:
            logger.info("New audio device available")
            
        case .oldDeviceUnavailable:
            logger.info("Audio device disconnected")
            
        case .categoryChange:
            logger.info("Audio category changed")
            
        default:
            break
        }
    }
    
    private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        switch type {
        case .began:
            logger.info("Audio interruption began")
            suspendSession()
            
        case .ended:
            logger.info("Audio interruption ended")
            
            // Check if we should resume
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    Task {
                        try? await resumeSession()
                    }
                }
            }
            
        @unknown default:
            logger.warning("Unknown interruption type: \(typeValue)")
        }
    }
}

// MARK: - Recording Scenario

/// Different scenarios for audio recording
public enum RecordingScenario {
    case voiceRecognition
    case highQualityRecording
    case backgroundRecording
    
    public var displayName: String {
        switch self {
        case .voiceRecognition:
            return "Voice Recognition"
        case .highQualityRecording:
            return "High Quality Recording"
        case .backgroundRecording:
            return "Background Recording"
        }
    }
}

// MARK: - Extensions

private extension AVAudioSession.RouteChangeReason {
    var displayName: String {
        switch self {
        case .unknown:
            return "Unknown"
        case .newDeviceAvailable:
            return "New Device Available"
        case .oldDeviceUnavailable:
            return "Device Unavailable"
        case .categoryChange:
            return "Category Change"
        case .override:
            return "Override"
        case .wakeFromSleep:
            return "Wake From Sleep"
        case .noSuitableRouteForCategory:
            return "No Suitable Route"
        case .routeConfigurationChange:
            return "Route Configuration Change"
        @unknown default:
            return "Unknown (\(rawValue))"
        }
    }
}

// MARK: - Public Extensions

public extension AudioSessionManager {
    
    /// Get recommended settings for the current audio route
    var recommendedSettings: AudioSettings {
        let sampleRate: Double = hasExternalMicrophoneConnected ? 44100.0 : 16000.0
        let channels: Int = 1 // Always mono for voice
        let bitDepth: Int = 16
        
        return AudioSettings(
            sampleRate: sampleRate,
            channels: channels,
            bitDepth: bitDepth
        )
    }
    
    /// Check if current setup is optimal for voice recognition
    var isOptimalForVoiceRecognition: Bool {
        return isSessionActive && 
               isInputAvailable && 
               sessionCategory == .playAndRecord &&
               isOptimizedForRecording
    }
}

// MARK: - Audio Settings

/// Recommended audio settings
public struct AudioSettings {
    public let sampleRate: Double
    public let channels: Int
    public let bitDepth: Int
    
    public var description: String {
        return "\(Int(sampleRate))Hz, \(channels)ch, \(bitDepth)bit"
    }
}