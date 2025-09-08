//
//  VoiceRecognitionManager.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import Speech

/// Main manager for voice recognition functionality
@MainActor
public final class VoiceRecognitionManager: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Current recording session
    @Published public private(set) var currentSession: RecordingSession?
    
    /// Whether voice recognition is currently active
    @Published public private(set) var isRecording: Bool = false
    
    /// Current transcript from speech recognition
    @Published public private(set) var transcript: String = ""
    
    /// Current audio level for visualization (0.0 to 1.0)
    @Published public private(set) var audioLevel: Float = 0.0
    
    /// Recognition confidence level (0.0 to 1.0)
    @Published public private(set) var confidence: Float = 0.0
    
    /// Whether all required permissions are granted
    @Published public private(set) var hasPermissions: Bool = false
    
    /// Current error state
    @Published public var error: VoiceRecognitionError?
    
    /// Whether the system is available for voice recognition
    @Published public private(set) var isAvailable: Bool = false
    
    // MARK: - Dependencies
    
    private let permissionsManager: VoiceRecognitionPermissions
    private let audioSessionManager: AudioSessionManager
    private let speechRecognitionService: SpeechRecognitionService
    private let logger: Logger
    
    // MARK: - Private Properties
    
    private var cancellables = Set<AnyCancellable>()
    private var sessionTimer: Timer?
    
    // Configuration
    private let defaultMaxDuration: TimeInterval = 60.0 // 1 minute
    private let defaultLocale: Locale = Locale.current
    
    // MARK: - Initialization
    
    public init(
        permissionsManager: VoiceRecognitionPermissions? = nil,
        audioSessionManager: AudioSessionManager? = nil,
        speechRecognitionService: SpeechRecognitionService? = nil,
        logger: Logger = Logger.shared
    ) {
        self.permissionsManager = permissionsManager ?? VoiceRecognitionPermissions(logger: logger)
        self.audioSessionManager = audioSessionManager ?? AudioSessionManager(logger: logger)
        self.speechRecognitionService = speechRecognitionService ?? SpeechRecognitionService(logger: logger)
        self.logger = logger
        
        setupSubscriptions()
        checkAvailability()
    }
    
    deinit {
        // Clean up is handled by the caller
        sessionTimer?.invalidate()
        cancellables.removeAll()
    }
    
    // MARK: - Setup
    
    private func setupSubscriptions() {
        // Monitor permission changes
        permissionsManager.$allPermissionsGranted
            .assign(to: \.hasPermissions, on: self)
            .store(in: &cancellables)
        
        // Monitor speech recognition service
        speechRecognitionService.$currentTranscript
            .assign(to: \.transcript, on: self)
            .store(in: &cancellables)
        
        speechRecognitionService.$confidence
            .assign(to: \.confidence, on: self)
            .store(in: &cancellables)
        
        speechRecognitionService.$audioLevel
            .assign(to: \.audioLevel, on: self)
            .store(in: &cancellables)
        
        speechRecognitionService.$isAvailable
            .sink { [weak self] available in
                self?.checkAvailability()
            }
            .store(in: &cancellables)
        
        // Monitor recognition state changes
        speechRecognitionService.$recognitionState
            .sink { [weak self] state in
                self?.handleRecognitionStateChange(state)
            }
            .store(in: &cancellables)
    }
    
    private func checkAvailability() {
        isAvailable = speechRecognitionService.isAvailable
        logger.info("Voice recognition availability: \(isAvailable)")
    }
    
    // MARK: - Recording Control
    
    /// Start voice recording and recognition
    public func startRecording(
        maxDuration: TimeInterval? = nil,
        locale: Locale? = nil,
        requiresOnDeviceRecognition: Bool = false
    ) async -> Bool {
        guard !isRecording else {
            logger.warning("Recording already in progress")
            return false
        }
        
        guard isAvailable else {
            setError(.speechRecognitionNotAvailable)
            return false
        }
        
        logger.info("Starting voice recording")
        
        do {
            // Check and request permissions if needed
            guard await ensurePermissions() else {
                setError(.microphonePermissionDenied) // Or speech permission denied
                return false
            }
            
            // Create new recording session
            let session = RecordingSession(
                maxDuration: maxDuration ?? defaultMaxDuration,
                locale: locale ?? defaultLocale,
                requiresOnDeviceRecognition: requiresOnDeviceRecognition
            )
            
            currentSession = session
            
            // Activate audio session
            try await audioSessionManager.activateRecordingSession()
            
            // Configure for voice recognition
            try await audioSessionManager.configureForScenario(.voiceRecognition)
            
            // Start speech recognition
            try await speechRecognitionService.startRecognition(session: session)
            
            // Update state
            currentSession?.start()
            isRecording = true
            clearError()
            
            // Start session monitoring
            startSessionMonitoring()
            
            logger.info("Voice recording started successfully")
            return true
            
        } catch {
            logger.error("Failed to start recording: \(error)")
            handleRecordingError(error)
            await cleanupFailedSession()
            return false
        }
    }
    
    /// Stop voice recording and recognition
    public func stopRecording() {
        guard isRecording else {
            logger.warning("No recording in progress to stop")
            return
        }
        
        logger.info("Stopping voice recording")
        
        // Stop session monitoring
        stopSessionMonitoring()
        
        // Stop speech recognition
        speechRecognitionService.stopRecognition()
        
        // Deactivate audio session
        audioSessionManager.deactivateSession()
        
        // Update session state
        currentSession?.stop()
        isRecording = false
        
        logger.info("Voice recording stopped - Final transcript: '\(transcript)'")
    }
    
    /// Pause voice recording (if supported)
    public func pauseRecording() async {
        guard isRecording, let session = currentSession, session.state == .recording else {
            logger.warning("Cannot pause recording in current state")
            return
        }
        
        logger.info("Pausing voice recording")
        
        do {
            // Pause speech recognition
            speechRecognitionService.pauseRecognition()
            
            // Update session state
            currentSession?.pause()
            
            // Suspend audio session
            audioSessionManager.suspendSession()
            
        } catch {
            logger.error("Failed to pause recording: \(error)")
        }
    }
    
    /// Resume voice recording from pause
    public func resumeRecording() async {
        guard let session = currentSession, session.state == .paused else {
            logger.warning("Cannot resume recording - not in paused state")
            return
        }
        
        logger.info("Resuming voice recording")
        
        do {
            // Resume audio session
            try await audioSessionManager.resumeSession()
            
            // Resume speech recognition
            try await speechRecognitionService.resumeRecognition()
            
            // Update session state
            currentSession?.resume()
            
        } catch {
            logger.error("Failed to resume recording: \(error)")
            handleRecordingError(error)
        }
    }
    
    /// Cancel current recording session
    public func cancelRecording() {
        guard isRecording else { return }
        
        logger.info("Cancelling voice recording")
        
        // Stop all services
        stopSessionMonitoring()
        speechRecognitionService.stopRecognition()
        audioSessionManager.deactivateSession()
        
        // Update session state
        currentSession?.cancel()
        isRecording = false
        
        // Clear transcript
        clearTranscript()
        
        logger.info("Voice recording cancelled")
    }
    
    // MARK: - Permission Management
    
    /// Ensure all required permissions are granted
    private func ensurePermissions() async -> Bool {
        if hasPermissions {
            return true
        }
        
        logger.info("Requesting voice recognition permissions")
        return await permissionsManager.requestAllPermissions()
    }
    
    /// Request permissions with user guidance
    public func requestPermissionsWithGuidance(
        presentAlert: @escaping (String, String, [AlertAction]) -> Void
    ) async -> Bool {
        return await VoicePermissionHelper.requestPermissionsWithUserGuidance(
            permissions: permissionsManager,
            presentAlert: presentAlert
        )
    }
    
    // MARK: - Session Monitoring
    
    private func startSessionMonitoring() {
        sessionTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateSessionStatus()
            }
        }
    }
    
    private func stopSessionMonitoring() {
        sessionTimer?.invalidate()
        sessionTimer = nil
    }
    
    private func updateSessionStatus() {
        guard var session = currentSession else { return }
        
        // Check for timeout
        session.checkTimeout()
        
        if session.hasTimedOut && isRecording {
            logger.info("Recording session timed out")
            setError(.sessionTimeout)
            stopRecording()
        }
        
        // Update session with current audio level
        session.updateAudioLevel(audioLevel)
        
        // Update session with current transcript
        session.updateTranscript(transcript, confidence: confidence)
        
        currentSession = session
    }
    
    // MARK: - Error Handling
    
    private func setError(_ error: VoiceRecognitionError) {
        self.error = error
        logger.error("Voice recognition error: \(error.localizedDescription)")
        
        // Stop recording on error
        if isRecording {
            stopRecording()
        }
        
        // Update session error state
        currentSession?.setError(error)
    }
    
    private func clearError() {
        error = nil
    }
    
    private func handleRecordingError(_ error: Error) {
        if let voiceError = error as? VoiceRecognitionError {
            setError(voiceError)
        } else {
            setError(.unknownError(error.localizedDescription))
        }
    }
    
    private func handleRecognitionStateChange(_ state: RecognitionState) {
        logger.debug("Recognition state changed: \(state.displayName)")
        
        switch state {
        case .error:
            if isRecording {
                setError(.speechRecognitionFailure("Recognition failed"))
            }
        case .completed:
            if isRecording && currentSession?.state == .recording {
                stopRecording()
            }
        default:
            break
        }
    }
    
    // MARK: - Cleanup
    
    private func cleanupFailedSession() async {
        speechRecognitionService.reset()
        audioSessionManager.deactivateSession()
        currentSession = nil
        isRecording = false
    }
    
    private func clearTranscript() {
        speechRecognitionService.reset()
    }
    
    // MARK: - Public Utility Methods
    
    /// Check if recording can be started
    public func canStartRecording() -> Bool {
        return !isRecording && isAvailable && hasPermissions
    }
    
    /// Get current recording duration
    public var currentDuration: TimeInterval {
        return currentSession?.duration ?? 0
    }
    
    /// Get remaining recording time
    public var remainingTime: TimeInterval {
        return currentSession?.remainingTime ?? 0
    }
    
    /// Get current session progress (0.0 to 1.0)
    public var sessionProgress: Double {
        return currentSession?.progress ?? 0.0
    }
    
    /// Whether the current session has useful transcript
    public var hasUsableTranscript: Bool {
        guard let session = currentSession else { return false }
        return session.hasTranscript && confidence > 0.3 // Minimum confidence threshold
    }
    
    /// Get formatted transcript for display
    public var formattedTranscript: String {
        let cleanedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleanedTranscript.isEmpty ? "Start speaking..." : cleanedTranscript
    }
    
    /// Get recording status for display
    public var recordingStatus: String {
        guard let session = currentSession else { return "Ready" }
        return session.state.displayName
    }
}

// MARK: - Public Extensions

public extension VoiceRecognitionManager {
    
    /// Configuration for voice recognition
    struct Configuration {
        public let maxDuration: TimeInterval
        public let locale: Locale
        public let requiresOnDeviceRecognition: Bool
        
        public init(
            maxDuration: TimeInterval = 60.0,
            locale: Locale = Locale.current,
            requiresOnDeviceRecognition: Bool = false
        ) {
            self.maxDuration = maxDuration
            self.locale = locale
            self.requiresOnDeviceRecognition = requiresOnDeviceRecognition
        }
    }
    
    /// Start recording with configuration
    func startRecording(with configuration: Configuration) async -> Bool {
        return await startRecording(
            maxDuration: configuration.maxDuration,
            locale: configuration.locale,
            requiresOnDeviceRecognition: configuration.requiresOnDeviceRecognition
        )
    }
    
    /// Get current session information
    var sessionInfo: SessionInfo? {
        guard let session = currentSession else { return nil }
        
        return SessionInfo(
            duration: session.duration,
            remainingTime: session.remainingTime,
            progress: session.progress,
            state: session.state.displayName,
            transcript: transcript,
            confidence: confidence,
            audioLevel: audioLevel,
            hasError: error != nil
        )
    }
}

// MARK: - Session Info

/// Information about current recording session for UI display
public struct SessionInfo {
    public let duration: TimeInterval
    public let remainingTime: TimeInterval
    public let progress: Double
    public let state: String
    public let transcript: String
    public let confidence: Float
    public let audioLevel: Float
    public let hasError: Bool
    
    public var durationString: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    public var remainingTimeString: String {
        let minutes = Int(remainingTime) / 60
        let seconds = Int(remainingTime) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    public var confidencePercentage: String {
        return String(format: "%.0f%%", confidence * 100)
    }
}