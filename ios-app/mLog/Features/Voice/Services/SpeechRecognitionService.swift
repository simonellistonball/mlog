//
//  SpeechRecognitionService.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Speech
import AVFoundation
import Combine

/// Service for handling speech-to-text conversion
@MainActor
public final class SpeechRecognitionService: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    
    /// Current recognition state
    @Published public private(set) var recognitionState: RecognitionState = .idle
    
    /// Current transcript from recognition
    @Published public private(set) var currentTranscript: String = ""
    
    /// Confidence level of current transcript (0.0 to 1.0)
    @Published public private(set) var confidence: Float = 0.0
    
    /// Whether the recognizer is available
    @Published public private(set) var isAvailable: Bool = false
    
    /// Whether on-device recognition is supported
    @Published public private(set) var supportsOnDeviceRecognition: Bool = false
    
    /// Current audio input level (for visualization)
    @Published public private(set) var audioLevel: Float = 0.0
    
    // MARK: - Private Properties
    
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine?
    
    private let logger: Logger
    private var cancellables = Set<AnyCancellable>()
    
    // Audio processing
    private var inputNode: AVAudioInputNode?
    private var audioLevelTimer: Timer?
    
    // Configuration
    private let locale: Locale
    private let requiresOnDeviceRecognition: Bool
    
    // MARK: - Initialization
    
    public init(
        locale: Locale = Locale.current,
        requiresOnDeviceRecognition: Bool = false,
        logger: Logger = Logger.shared
    ) {
        self.locale = locale
        self.requiresOnDeviceRecognition = requiresOnDeviceRecognition
        self.logger = logger
        
        super.init()
        
        setupSpeechRecognizer()
        setupAudioEngine()
    }
    
    deinit {
        // Clean up is handled by the caller
        audioLevelTimer?.invalidate()
    }
    
    // MARK: - Setup
    
    private func setupSpeechRecognizer() {
        speechRecognizer = SFSpeechRecognizer(locale: locale)
        speechRecognizer?.delegate = self
        
        isAvailable = speechRecognizer?.isAvailable ?? false
        supportsOnDeviceRecognition = speechRecognizer?.supportsOnDeviceRecognition ?? false
        
        logger.info("Speech recognizer setup - Available: \(isAvailable), On-device: \(supportsOnDeviceRecognition), Locale: \(locale.identifier)")
    }
    
    private func setupAudioEngine() {
        audioEngine = AVAudioEngine()
        
        guard let audioEngine = audioEngine else {
            logger.error("Failed to create audio engine")
            return
        }
        
        inputNode = audioEngine.inputNode
        logger.info("Audio engine setup completed")
    }
    
    // MARK: - Recognition Control
    
    /// Start speech recognition
    public func startRecognition(session: RecordingSession) async throws {
        guard recognitionState == .idle else {
            logger.warning("Recognition already in progress")
            return
        }
        
        guard isAvailable else {
            throw VoiceRecognitionError.speechRecognitionNotAvailable
        }
        
        guard let speechRecognizer = speechRecognizer else {
            throw VoiceRecognitionError.speechRecognitionNotAvailable
        }
        
        // Cleanup any previous session
        stopRecognition()
        
        recognitionState = .preparing
        logger.info("Starting speech recognition")
        
        do {
            // Create recognition request
            recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            
            guard let recognitionRequest = recognitionRequest else {
                throw VoiceRecognitionError.speechRecognitionFailure("Failed to create recognition request")
            }
            
            // Configure request
            recognitionRequest.shouldReportPartialResults = true
            recognitionRequest.requiresOnDeviceRecognition = requiresOnDeviceRecognition && supportsOnDeviceRecognition
            
            // Start audio engine
            try startAudioEngine()
            
            // Start recognition task
            recognitionTask = speechRecognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
                Task { @MainActor in
                    await self?.handleRecognitionResult(result, error: error)
                }
            }
            
            recognitionState = .listening
            startAudioLevelMonitoring()
            
            logger.info("Speech recognition started successfully")
            
        } catch {
            logger.error("Failed to start recognition: \(error)")
            recognitionState = .error
            throw VoiceRecognitionError.speechRecognitionFailure(error.localizedDescription)
        }
    }
    
    /// Stop speech recognition
    public func stopRecognition() {
        logger.info("Stopping speech recognition")
        
        // Stop audio monitoring
        stopAudioLevelMonitoring()
        
        // Stop audio engine
        stopAudioEngine()
        
        // Cancel recognition task
        recognitionTask?.cancel()
        recognitionTask = nil
        
        // Clean up request
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        
        // Update state
        if recognitionState == .listening {
            recognitionState = .completed
        }
        
        logger.info("Speech recognition stopped")
    }
    
    /// Pause speech recognition (stops listening but preserves session)
    public func pauseRecognition() {
        guard recognitionState == .listening else { return }
        
        logger.info("Pausing speech recognition")
        
        stopAudioEngine()
        stopAudioLevelMonitoring()
        
        recognitionState = .paused
    }
    
    /// Resume speech recognition from pause
    public func resumeRecognition() async throws {
        guard recognitionState == .paused else { return }
        
        logger.info("Resuming speech recognition")
        
        try startAudioEngine()
        startAudioLevelMonitoring()
        
        recognitionState = .listening
    }
    
    // MARK: - Audio Engine Management
    
    private func startAudioEngine() throws {
        guard let audioEngine = audioEngine,
              let inputNode = inputNode,
              let recognitionRequest = recognitionRequest else {
            throw VoiceRecognitionError.audioEngineFailure("Audio components not available")
        }
        
        // Configure audio format (16kHz mono for speech recognition)
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
            
            // Calculate audio level for visualization
            Task { @MainActor in
                self?.updateAudioLevel(from: buffer)
            }
        }
        
        // Start the audio engine
        audioEngine.prepare()
        try audioEngine.start()
        
        logger.info("Audio engine started for recognition")
    }
    
    private func stopAudioEngine() {
        guard let audioEngine = audioEngine,
              let inputNode = inputNode else { return }
        
        audioEngine.stop()
        inputNode.removeTap(onBus: 0)
        
        logger.info("Audio engine stopped")
    }
    
    private func cleanupAudioEngine() {
        stopAudioEngine()
        audioEngine = nil
        inputNode = nil
    }
    
    // MARK: - Audio Level Monitoring
    
    private func startAudioLevelMonitoring() {
        audioLevelTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            // Audio level is updated in the audio tap callback
            // This timer ensures we reset to zero when there's no audio
            Task { @MainActor in
                if self?.recognitionState != .listening {
                    self?.audioLevel = 0.0
                }
            }
        }
    }
    
    private func stopAudioLevelMonitoring() {
        audioLevelTimer?.invalidate()
        audioLevelTimer = nil
        audioLevel = 0.0
    }
    
    private func updateAudioLevel(from buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData?[0] else { return }
        
        let channelDataArray = Array(UnsafeBufferPointer(start: channelData, count: Int(buffer.frameLength)))
        
        // Calculate RMS (Root Mean Square) for audio level
        let rms = sqrt(channelDataArray.map { $0 * $0 }.reduce(0, +) / Float(channelDataArray.count))
        
        // Convert to a more usable range (0.0 to 1.0)
        let level = min(max(rms * 10, 0.0), 1.0)
        
        audioLevel = level
    }
    
    // MARK: - Recognition Result Handling
    
    private func handleRecognitionResult(_ result: SFSpeechRecognitionResult?, error: Error?) async {
        if let error = error {
            logger.error("Recognition error: \(error)")
            
            // Handle specific error types
            let recognitionError: VoiceRecognitionError
            if let speechError = error as? Error {
                recognitionError = mapSpeechError(speechError)
            } else {
                recognitionError = .speechRecognitionFailure(error.localizedDescription)
            }
            
            recognitionState = .error
            // You might want to emit this error through a publisher or delegate
            return
        }
        
        guard let result = result else { return }
        
        // Update transcript and confidence
        currentTranscript = result.bestTranscription.formattedString
        
        // Calculate average confidence from segments
        let segments = result.bestTranscription.segments
        if !segments.isEmpty {
            let totalConfidence = segments.reduce(0.0) { $0 + $1.confidence }
            confidence = Float(totalConfidence) / Float(segments.count)
        }
        
        // Log transcript updates
        if !currentTranscript.isEmpty {
            logger.debug("Transcript update: '\(currentTranscript)' (confidence: \(confidence))")
        }
        
        // Check if this is the final result
        if result.isFinal {
            logger.info("Final transcript: '\(currentTranscript)'")
            recognitionState = .completed
        }
    }
    
    private func mapSpeechError(_ error: Error) -> VoiceRecognitionError {
        if let nsError = error as NSError? {
            // Handle specific Speech framework error codes if needed
            return .speechRecognitionFailure(nsError.localizedDescription)
        }
        return .speechRecognitionFailure(error.localizedDescription)
    }
    
    // MARK: - Public Methods
    
    /// Get current recognition info
    public var recognitionInfo: RecognitionInfo {
        return RecognitionInfo(
            transcript: currentTranscript,
            confidence: confidence,
            audioLevel: audioLevel,
            state: recognitionState,
            isOnDeviceRecognition: requiresOnDeviceRecognition && supportsOnDeviceRecognition
        )
    }
    
    /// Reset recognition state and clear transcript
    public func reset() {
        stopRecognition()
        currentTranscript = ""
        confidence = 0.0
        audioLevel = 0.0
        recognitionState = .idle
        
        logger.info("Speech recognition service reset")
    }
    
    /// Check if recognition can be started
    public func canStartRecognition() -> Bool {
        return recognitionState == .idle && isAvailable
    }
}

// MARK: - SFSpeechRecognizerDelegate

extension SpeechRecognitionService: SFSpeechRecognizerDelegate {
    
    public func speechRecognizer(_ speechRecognizer: SFSpeechRecognizer, availabilityDidChange available: Bool) {
        Task { @MainActor in
            isAvailable = available
            logger.info("Speech recognizer availability changed: \(available)")
            
            if !available && recognitionState == .listening {
                stopRecognition()
                recognitionState = .error
            }
        }
    }
}

// MARK: - Recognition State

/// States for speech recognition
public enum RecognitionState: String, CaseIterable {
    case idle
    case preparing
    case listening
    case paused
    case processing
    case completed
    case error
    
    public var displayName: String {
        switch self {
        case .idle:
            return "Ready"
        case .preparing:
            return "Preparing"
        case .listening:
            return "Listening"
        case .paused:
            return "Paused"
        case .processing:
            return "Processing"
        case .completed:
            return "Completed"
        case .error:
            return "Error"
        }
    }
    
    public var isActive: Bool {
        return self == .preparing || self == .listening || self == .processing
    }
    
    public var canPause: Bool {
        return self == .listening
    }
    
    public var canResume: Bool {
        return self == .paused
    }
    
    public var canStop: Bool {
        return isActive || self == .paused
    }
}

// MARK: - Recognition Info

/// Information about current recognition session
public struct RecognitionInfo {
    public let transcript: String
    public let confidence: Float
    public let audioLevel: Float
    public let state: RecognitionState
    public let isOnDeviceRecognition: Bool
    
    public var hasTranscript: Bool {
        return !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    public var confidencePercentage: Int {
        return Int(confidence * 100)
    }
    
    public var audioLevelPercentage: Int {
        return Int(audioLevel * 100)
    }
}

// MARK: - Extensions

public extension SpeechRecognitionService {
    
    /// Get supported locales for speech recognition
    static var supportedLocales: Set<Locale> {
        return SFSpeechRecognizer.supportedLocales()
    }
    
    /// Check if a locale is supported
    static func isSupported(locale: Locale) -> Bool {
        return supportedLocales.contains(locale)
    }
    
    /// Get the best available locale for speech recognition
    static var bestAvailableLocale: Locale {
        let preferredLocale = Locale.current
        
        if isSupported(locale: preferredLocale) {
            return preferredLocale
        }
        
        // Fallback to English if current locale is not supported
        let englishLocale = Locale(identifier: "en-US")
        if isSupported(locale: englishLocale) {
            return englishLocale
        }
        
        // Last resort - use any supported locale
        return supportedLocales.first ?? preferredLocale
    }
}