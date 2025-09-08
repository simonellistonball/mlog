//
//  HapticFeedbackManager.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import UIKit
import CoreHaptics
import Combine

/// Manager for providing consistent haptic feedback throughout the app
@MainActor
public final class HapticFeedbackManager: ObservableObject {
    
    // MARK: - Singleton
    
    public static let shared = HapticFeedbackManager()
    
    // MARK: - Properties
    
    /// Whether haptic feedback is enabled
    @Published public private(set) var isHapticsEnabled: Bool = true
    
    /// Whether the device supports haptics
    @Published public private(set) var supportsHaptics: Bool = false
    
    /// Whether advanced haptics (Core Haptics) are supported
    @Published public private(set) var supportsAdvancedHaptics: Bool = false
    
    // MARK: - Private Properties
    
    private var hapticEngine: CHHapticEngine?
    private let logger: Logger
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Feedback Generators
    
    private lazy var lightFeedbackGenerator = UIImpactFeedbackGenerator(style: .light)
    private lazy var mediumFeedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
    private lazy var heavyFeedbackGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private lazy var notificationFeedbackGenerator = UINotificationFeedbackGenerator()
    private lazy var selectionFeedbackGenerator = UISelectionFeedbackGenerator()
    
    // MARK: - Initialization
    
    private init(logger: Logger = Logger.shared) {
        self.logger = logger
        
        setupHaptics()
        observeAppStateChanges()
        loadUserPreferences()
    }
    
    deinit {
        Task { @MainActor in
            cleanupHapticEngine()
        }
        cancellables.removeAll()
    }
    
    // MARK: - Setup
    
    private func setupHaptics() {
        // Check device haptic capabilities
        supportsHaptics = UIDevice.current.supportsHaptics
        supportsAdvancedHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        
        // Prepare feedback generators
        prepareFeedbackGenerators()
        
        // Setup Core Haptics if supported
        if supportsAdvancedHaptics {
            setupHapticEngine()
        }
        
        logger.info("HapticFeedbackManager initialized - Haptics: \(supportsHaptics), Advanced: \(supportsAdvancedHaptics)")
    }
    
    private func prepareFeedbackGenerators() {
        guard supportsHaptics else { return }
        
        // Prepare all feedback generators
        lightFeedbackGenerator.prepare()
        mediumFeedbackGenerator.prepare()
        heavyFeedbackGenerator.prepare()
        notificationFeedbackGenerator.prepare()
        selectionFeedbackGenerator.prepare()
    }
    
    private func setupHapticEngine() {
        guard supportsAdvancedHaptics else { return }
        
        do {
            hapticEngine = try CHHapticEngine()
            
            // Set up engine state change handlers
            hapticEngine?.stoppedHandler = { [weak self] reason in
                Task { @MainActor in
                    self?.logger.warning("Haptic engine stopped: \(reason)")
                }
            }
            
            hapticEngine?.resetHandler = { [weak self] in
                Task { @MainActor in
                    self?.logger.info("Haptic engine reset")
                    self?.restartHapticEngine()
                }
            }
            
            // Start the engine
            try hapticEngine?.start()
            
            logger.info("Core Haptics engine started successfully")
            
        } catch {
            logger.error("Failed to setup haptic engine: \(error)")
            hapticEngine = nil
        }
    }
    
    private func observeAppStateChanges() {
        // Restart haptic engine when app becomes active
        NotificationCenter.default
            .publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                Task { @MainActor in
                    await self?.restartHapticEngineIfNeeded()
                }
            }
            .store(in: &cancellables)
        
        // Stop haptic engine when app becomes inactive
        NotificationCenter.default
            .publisher(for: UIApplication.willResignActiveNotification)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.stopHapticEngine()
                }
            }
            .store(in: &cancellables)
    }
    
    private func loadUserPreferences() {
        // Load user preference for haptics from UserDefaults
        isHapticsEnabled = UserDefaults.standard.bool(forKey: "HapticsEnabled") != false // Default to enabled
    }
    
    // MARK: - Public Interface
    
    /// Enable or disable haptic feedback
    public func setHapticsEnabled(_ enabled: Bool) {
        isHapticsEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "HapticsEnabled")
        
        logger.info("Haptics \(enabled ? "enabled" : "disabled")")
    }
    
    /// Trigger haptic feedback for logging actions
    public func triggerFeedback(for type: HapticFeedbackType) {
        guard isHapticsEnabled && supportsHaptics else { return }
        
        switch type {
        case .light:
            triggerLightFeedback()
        case .medium:
            triggerMediumFeedback()
        case .heavy:
            triggerHeavyFeedback()
        case .success:
            triggerSuccessFeedback()
        case .warning:
            triggerWarningFeedback()
        case .error:
            triggerErrorFeedback()
        }
    }
    
    /// Trigger selection feedback for UI interactions
    public func triggerSelectionFeedback() {
        guard isHapticsEnabled && supportsHaptics else { return }
        selectionFeedbackGenerator.selectionChanged()
    }
    
    /// Trigger custom haptic pattern for entry logging success
    public func triggerEntryLoggedFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomSuccessPattern()
        } else {
            triggerSuccessFeedback()
        }
    }
    
    /// Trigger custom haptic pattern for undo action
    public func triggerUndoFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomUndoPattern()
        } else {
            triggerMediumFeedback()
        }
    }
    
    /// Trigger custom haptic pattern for quick action tap
    public func triggerQuickActionFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomQuickActionPattern()
        } else {
            triggerLightFeedback()
        }
    }
    
    /// Trigger feedback for form validation errors
    public func triggerValidationErrorFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomValidationErrorPattern()
        } else {
            triggerErrorFeedback()
        }
    }
    
    /// Trigger feedback when voice recording starts
    public func triggerVoiceRecordingStartFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomVoiceRecordingStartPattern()
        } else {
            triggerMediumFeedback()
        }
    }
    
    /// Trigger feedback when voice recording stops
    public func triggerVoiceRecordingStopFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomVoiceRecordingStopPattern()
        } else {
            triggerLightFeedback()
        }
    }
    
    /// Trigger subtle pulse feedback during voice recording
    public func triggerVoiceRecordingPulseFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomVoiceRecordingPulsePattern()
        } else {
            triggerLightFeedback()
        }
    }
    
    /// Trigger feedback when voice transcript is accepted
    public func triggerVoiceTranscriptAcceptedFeedback() {
        guard isHapticsEnabled else { return }
        
        if supportsAdvancedHaptics {
            triggerCustomVoiceTranscriptAcceptedPattern()
        } else {
            triggerSuccessFeedback()
        }
    }
    
    // MARK: - Basic Feedback Methods
    
    private func triggerLightFeedback() {
        lightFeedbackGenerator.prepare()
        lightFeedbackGenerator.impactOccurred()
    }
    
    private func triggerMediumFeedback() {
        mediumFeedbackGenerator.prepare()
        mediumFeedbackGenerator.impactOccurred()
    }
    
    private func triggerHeavyFeedback() {
        heavyFeedbackGenerator.prepare()
        heavyFeedbackGenerator.impactOccurred()
    }
    
    private func triggerSuccessFeedback() {
        notificationFeedbackGenerator.prepare()
        notificationFeedbackGenerator.notificationOccurred(.success)
    }
    
    private func triggerWarningFeedback() {
        notificationFeedbackGenerator.prepare()
        notificationFeedbackGenerator.notificationOccurred(.warning)
    }
    
    private func triggerErrorFeedback() {
        notificationFeedbackGenerator.prepare()
        notificationFeedbackGenerator.notificationOccurred(.error)
    }
    
    // MARK: - Advanced Haptic Patterns
    
    private func triggerCustomSuccessPattern() {
        guard let engine = hapticEngine else {
            triggerSuccessFeedback()
            return
        }
        
        do {
            // Create a celebratory pattern: light tap followed by a stronger one
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
                ], relativeTime: 0),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ], relativeTime: 0.1)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play success haptic pattern: \(error)")
            triggerSuccessFeedback()
        }
    }
    
    private func triggerCustomUndoPattern() {
        guard let engine = hapticEngine else {
            triggerMediumFeedback()
            return
        }
        
        do {
            // Create an undo pattern: two quick pulses
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ], relativeTime: 0),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ], relativeTime: 0.05)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play undo haptic pattern: \(error)")
            triggerMediumFeedback()
        }
    }
    
    private func triggerCustomQuickActionPattern() {
        guard let engine = hapticEngine else {
            triggerLightFeedback()
            return
        }
        
        do {
            // Create a quick, light tap pattern
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
                ], relativeTime: 0)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play quick action haptic pattern: \(error)")
            triggerLightFeedback()
        }
    }
    
    private func triggerCustomValidationErrorPattern() {
        guard let engine = hapticEngine else {
            triggerErrorFeedback()
            return
        }
        
        do {
            // Create an error pattern: three quick sharp taps
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ], relativeTime: 0),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ], relativeTime: 0.1),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ], relativeTime: 0.2)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play validation error haptic pattern: \(error)")
            triggerErrorFeedback()
        }
    }
    
    // MARK: - Voice Recognition Haptic Patterns
    
    private func triggerCustomVoiceRecordingStartPattern() {
        guard let engine = hapticEngine else {
            triggerMediumFeedback()
            return
        }
        
        do {
            // Create a recording start pattern: rising intensity
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
                ], relativeTime: 0),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
                ], relativeTime: 0.1)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play voice recording start haptic pattern: \(error)")
            triggerMediumFeedback()
        }
    }
    
    private func triggerCustomVoiceRecordingStopPattern() {
        guard let engine = hapticEngine else {
            triggerLightFeedback()
            return
        }
        
        do {
            // Create a recording stop pattern: falling intensity
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
                ], relativeTime: 0),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4)
                ], relativeTime: 0.1)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play voice recording stop haptic pattern: \(error)")
            triggerLightFeedback()
        }
    }
    
    private func triggerCustomVoiceRecordingPulsePattern() {
        guard let engine = hapticEngine else {
            triggerLightFeedback()
            return
        }
        
        do {
            // Create a subtle pulse pattern for ongoing recording
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.3),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
                ], relativeTime: 0)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play voice recording pulse haptic pattern: \(error)")
            triggerLightFeedback()
        }
    }
    
    private func triggerCustomVoiceTranscriptAcceptedPattern() {
        guard let engine = hapticEngine else {
            triggerSuccessFeedback()
            return
        }
        
        do {
            // Create a transcript accepted pattern: smooth success
            let events: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticContinuous, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4)
                ], relativeTime: 0, duration: 0.2),
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ], relativeTime: 0.15)
            ]
            
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            
        } catch {
            logger.error("Failed to play voice transcript accepted haptic pattern: \(error)")
            triggerSuccessFeedback()
        }
    }
    
    // MARK: - Engine Management
    
    private func restartHapticEngine() {
        guard supportsAdvancedHaptics else { return }
        
        cleanupHapticEngine()
        setupHapticEngine()
    }
    
    private func restartHapticEngineIfNeeded() async {
        guard supportsAdvancedHaptics, hapticEngine == nil else { return }
        
        setupHapticEngine()
    }
    
    private func stopHapticEngine() {
        hapticEngine?.stop()
    }
    
    private func cleanupHapticEngine() {
        hapticEngine?.stop()
        hapticEngine = nil
    }
    
    // MARK: - Performance Tracking
    
    /// Track haptic feedback performance for optimization
    public func trackFeedbackPerformance(for type: HapticFeedbackType, startTime: CFTimeInterval) {
        let duration = CACurrentMediaTime() - startTime
        
        // Log performance if feedback took longer than expected
        if duration > 0.1 { // 100ms threshold
            logger.warning("Haptic feedback for \(type) took \(duration * 1000)ms")
        }
    }
}

// MARK: - UIDevice Extension

private extension UIDevice {
    var supportsHaptics: Bool {
        // Check if device has a Taptic Engine
        switch UIDevice.current.userInterfaceIdiom {
        case .phone:
            // iPhones 6s and later support haptics
            return true
        case .pad:
            // iPads generally don't support haptics (except some models)
            return false
        default:
            return false
        }
    }
}

// MARK: - Performance Wrapper

/// Wrapper for measuring haptic feedback performance
public struct HapticPerformanceWrapper {
    private let startTime: CFTimeInterval
    private let type: HapticFeedbackType
    
    public init(type: HapticFeedbackType) {
        self.type = type
        self.startTime = CACurrentMediaTime()
    }
    
    public func finish() {
        Task { @MainActor in
            HapticFeedbackManager.shared.trackFeedbackPerformance(for: type, startTime: startTime)
        }
    }
}

// MARK: - Convenient Extensions

public extension HapticFeedbackManager {
    
    /// Convenience method for triggering feedback with performance tracking
    func triggerFeedbackWithTracking(for type: HapticFeedbackType) {
        let tracker = HapticPerformanceWrapper(type: type)
        triggerFeedback(for: type)
        tracker.finish()
    }
    
    /// Trigger feedback after a delay (useful for animations)
    func triggerFeedback(for type: HapticFeedbackType, after delay: TimeInterval) {
        guard delay > 0 else {
            triggerFeedback(for: type)
            return
        }
        
        Task {
            try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            await triggerFeedback(for: type)
        }
    }
}