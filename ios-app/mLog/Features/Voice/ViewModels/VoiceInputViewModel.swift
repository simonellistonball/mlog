//
//  VoiceInputViewModel.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import SwiftUI

/// ViewModel for voice input functionality
@MainActor
public final class VoiceInputViewModel: BaseViewModel {
    
    // MARK: - Dependencies
    
    private let voiceRecognitionManager: VoiceRecognitionManager
    private let hapticManager: HapticFeedbackManager
    private let nlpService: NLPServiceProtocol
    
    // MARK: - Published Properties
    
    /// Whether voice recording is currently active
    @Published public private(set) var isRecording: Bool = false
    
    /// Current transcript from voice recognition
    @Published public private(set) var transcript: String = ""
    
    /// Audio level for visualization (0.0 to 1.0)
    @Published public private(set) var audioLevel: Float = 0.0
    
    /// Recognition confidence level (0.0 to 1.0)
    @Published public private(set) var confidence: Float = 0.0
    
    /// Whether voice recognition is available
    @Published public private(set) var isVoiceAvailable: Bool = false
    
    /// Whether all permissions are granted
    @Published public private(set) var hasPermissions: Bool = false
    
    /// Current recording duration
    @Published public private(set) var recordingDuration: TimeInterval = 0.0
    
    /// Remaining recording time
    @Published public private(set) var remainingTime: TimeInterval = 0.0
    
    /// Recording progress (0.0 to 1.0)
    @Published public private(set) var recordingProgress: Double = 0.0
    
    /// Current recording state description
    @Published public private(set) var recordingStatus: String = "Ready"
    
    /// Voice recognition error
    @Published public private(set) var voiceError: VoiceRecognitionError?
    
    /// Whether to show permission request UI
    @Published public var showingPermissionRequest: Bool = false
    
    /// Whether to show voice input UI
    @Published public var showingVoiceInput: Bool = false
    
    /// Success state after successful voice input
    @Published public var voiceInputSuccess: VoiceInputSuccess?
    
    // MARK: - NLP Published Properties
    
    /// Whether NLP processing is active
    @Published public private(set) var isProcessingNLP: Bool = false
    
    /// NLP processing progress (0.0 to 1.0)
    @Published public private(set) var nlpProcessingProgress: Double = 0.0
    
    /// Parsed results from NLP processing
    @Published public private(set) var parseResult: ParseResult?
    
    /// Processing suggestions for the current transcript
    @Published public private(set) var processingSuggestions: [ProcessingSuggestion] = []
    
    /// Whether the current transcript has been processed by NLP
    @Published public private(set) var isTranscriptProcessed: Bool = false
    
    // MARK: - Voice Input Configuration
    
    /// Maximum recording duration (default 60 seconds)
    public var maxRecordingDuration: TimeInterval = 60.0
    
    /// Minimum confidence threshold for accepting transcript
    public var minimumConfidenceThreshold: Float = 0.3
    
    /// Whether to require on-device recognition
    public var requiresOnDeviceRecognition: Bool = false
    
    /// Locale for speech recognition
    public var recognitionLocale: Locale = Locale.current
    
    // MARK: - Private Properties
    
    private var recordingTimer: Timer?
    private var vibrationFeedbackTask: Task<Void, Never>?
    
    // MARK: - Initialization
    
    public init(
        voiceRecognitionManager: VoiceRecognitionManager? = nil,
        hapticManager: HapticFeedbackManager = .shared,
        nlpService: NLPServiceProtocol? = nil
    ) {
        self.voiceRecognitionManager = voiceRecognitionManager ?? VoiceRecognitionManager()
        self.hapticManager = hapticManager
        self.nlpService = nlpService ?? DIContainer.shared.resolve(NLPServiceProtocol.self) ?? MockNLPService()
        
        super.init()
        
        setupVoiceRecognitionBindings()
        setupNLPBindings()
    }
    
    deinit {
        Task { @MainActor in
            stopRecording()
        }
        recordingTimer?.invalidate()
        vibrationFeedbackTask?.cancel()
    }
    
    // MARK: - Setup
    
    private func setupVoiceRecognitionBindings() {
        // Bind voice recognition manager properties
        voiceRecognitionManager.$isRecording
            .receive(on: DispatchQueue.main)
            .assign(to: \.isRecording, on: self)
            .store(in: &cancellables)
        
        voiceRecognitionManager.$transcript
            .receive(on: DispatchQueue.main)
            .assign(to: \.transcript, on: self)
            .store(in: &cancellables)
        
        voiceRecognitionManager.$audioLevel
            .receive(on: DispatchQueue.main)
            .assign(to: \.audioLevel, on: self)
            .store(in: &cancellables)
        
        voiceRecognitionManager.$confidence
            .receive(on: DispatchQueue.main)
            .assign(to: \.confidence, on: self)
            .store(in: &cancellables)
        
        voiceRecognitionManager.$isAvailable
            .receive(on: DispatchQueue.main)
            .assign(to: \.isVoiceAvailable, on: self)
            .store(in: &cancellables)
        
        voiceRecognitionManager.$hasPermissions
            .receive(on: DispatchQueue.main)
            .assign(to: \.hasPermissions, on: self)
            .store(in: &cancellables)
        
        voiceRecognitionManager.$error
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                self?.handleVoiceRecognitionError(error)
            }
            .store(in: &cancellables)
        
        // Monitor session info changes
        voiceRecognitionManager.$currentSession
            .receive(on: DispatchQueue.main)
            .sink { [weak self] session in
                self?.updateSessionInfo(session)
            }
            .store(in: &cancellables)
        
        // Auto-dismiss success state
        $voiceInputSuccess
            .compactMap { $0 }
            .debounce(for: .seconds(3), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.clearVoiceInputSuccess()
            }
            .store(in: &cancellables)
    }
    
    private func setupNLPBindings() {
        // Bind NLP service properties
        nlpService.performanceMetricsPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] metrics in
                // Update UI with performance metrics if needed
                // Logger removed for now
                print("NLP metrics updated: \(metrics.successRate)")
            }
            .store(in: &cancellables)
        
        nlpService.errorPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                if let error = error {
                    print("NLP processing error: \(error)")
                    self?.setError("NLP processing failed: \(error.localizedDescription)")
                }
            }
            .store(in: &cancellables)
        
        // Monitor transcript changes for automatic NLP processing
        $transcript
            .debounce(for: .milliseconds(500), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] transcript in
                if !transcript.isEmpty {
                    Task {
                        await self?.processSuggestions(for: transcript)
                    }
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Voice Recording Control
    
    /// Start voice recording
    public func startRecording() async {
        guard !isRecording else {
            print("Recording already in progress")
            return
        }
        
        guard isVoiceAvailable else {
            setError("Voice recognition is not available on this device")
            return
        }
        
        // Check permissions first
        if !hasPermissions {
            showingPermissionRequest = true
            return
        }
        
        setLoading(true)
        clearError()
        clearVoiceInputSuccess()
        
        // Provide haptic feedback
        await hapticManager.triggerVoiceRecordingStartFeedback()
        
        let success = await executeAsync {
            return await self.voiceRecognitionManager.startRecording(
                maxDuration: self.maxRecordingDuration,
                locale: self.recognitionLocale,
                requiresOnDeviceRecognition: self.requiresOnDeviceRecognition
            )
        }
        
        if success == true {
            startRecordingTimer()
            startVibrationFeedback()
            print("Voice recording started successfully")
        } else {
            await hapticManager.triggerFeedback(for: .error)
            print("Failed to start voice recording")
        }
    }
    
    /// Stop voice recording
    public func stopRecording() {
        guard isRecording else { return }
        
        print("Stopping voice recording")
        
        // Stop timers and feedback
        stopRecordingTimer()
        stopVibrationFeedback()
        
        // Stop voice recognition
        voiceRecognitionManager.stopRecording()
        
        // Provide haptic feedback
        Task {
            await hapticManager.triggerVoiceRecordingStopFeedback()
        }
        
        // Process results
        processRecordingResults()
    }
    
    /// Cancel voice recording
    public func cancelRecording() {
        guard isRecording else { return }
        
        print("Cancelling voice recording")
        
        // Stop timers and feedback
        stopRecordingTimer()
        stopVibrationFeedback()
        
        // Cancel voice recognition
        voiceRecognitionManager.cancelRecording()
        
        // Clear transcript and reset state
        clearTranscript()
        
        // Provide haptic feedback
        Task {
            await hapticManager.triggerFeedback(for: .warning)
        }
    }
    
    /// Pause voice recording (if supported)
    public func pauseRecording() async {
        guard isRecording else { return }
        
        await voiceRecognitionManager.pauseRecording()
        
        // Pause timers and feedback
        stopRecordingTimer()
        stopVibrationFeedback()
        
        // Provide haptic feedback
        await hapticManager.triggerFeedback(for: .medium)
    }
    
    /// Resume voice recording from pause
    public func resumeRecording() async {
        guard !isRecording else { return }
        
        await voiceRecognitionManager.resumeRecording()
        
        // Resume timers and feedback if recording resumed
        if isRecording {
            startRecordingTimer()
            startVibrationFeedback()
        }
        
        // Provide haptic feedback
        await hapticManager.triggerFeedback(for: .light)
    }
    
    // MARK: - Permission Management
    
    /// Request voice recognition permissions
    public func requestPermissions() async {
        let granted = await voiceRecognitionManager.requestPermissionsWithGuidance { title, message, actions in
            // This would typically be handled by the view
            // For now, we'll just log it
            print("Permission request: \(title) - \(message)")
        }
        
        if granted {
            showingPermissionRequest = false
            await hapticManager.triggerFeedback(for: .success)
        } else {
            await hapticManager.triggerFeedback(for: .error)
        }
    }
    
    /// Handle permission request result
    public func handlePermissionResult(_ granted: Bool) {
        showingPermissionRequest = false
        
        if granted {
            Task {
                await hapticManager.triggerFeedback(for: .success)
            }
        } else {
            setError("Voice input requires microphone and speech recognition permissions")
            Task {
                await hapticManager.triggerFeedback(for: .error)
            }
        }
    }
    
    // MARK: - Transcript Processing
    
    /// Process the current transcript for use
    public func processTranscript() -> String? {
        let cleanedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !cleanedTranscript.isEmpty else {
            setError("No speech detected. Please try speaking again.")
            return nil
        }
        
        guard confidence >= minimumConfidenceThreshold else {
            setError("Speech recognition confidence too low. Please try speaking more clearly.")
            return nil
        }
        
        return cleanedTranscript
    }
    
    /// Process transcript through NLP system
    public func processTranscriptWithNLP() async -> ParseResult? {
        guard let cleanedTranscript = processTranscript() else { return nil }
        
        isProcessingNLP = true
        nlpProcessingProgress = 0.0
        parseResult = nil
        isTranscriptProcessed = false
        
        defer {
            isProcessingNLP = false
            nlpProcessingProgress = 1.0
            isTranscriptProcessed = true
        }
        
        do {
            // Create processing context
            let context = createProcessingContext()
            
            // Process the transcript
            let result = await nlpService.processInput(cleanedTranscript, context: context)
            
            parseResult = result
            
            if result.isSuccessful {
                print("NLP processing successful - extracted \(result.extractedMetrics.count) metrics")
                return result
            } else {
                print("NLP processing completed but no metrics extracted")
                setError("Could not extract structured data from your input. Please try being more specific.")
                return result
            }
            
        } catch {
            print("NLP processing failed: \(error)")
            setError("Failed to process your input: \(error.localizedDescription)")
            return nil
        }
    }
    
    /// Accept the current transcript and show success
    public func acceptTranscript() {
        guard let processedTranscript = processTranscript() else { return }
        
        voiceInputSuccess = VoiceInputSuccess(
            transcript: processedTranscript,
            confidence: confidence,
            duration: recordingDuration
        )
        
        Task {
            await hapticManager.triggerFeedback(for: .success)
        }
        
        print("Voice input accepted: '\(processedTranscript)'")
    }
    
    /// Clear current transcript
    public func clearTranscript() {
        // This will trigger the voice recognition manager to reset
        if !isRecording {
            // Clear transcript functionality simplified
            // voiceRecognitionManager method not available
        }
    }
    
    // MARK: - UI State Management
    
    /// Show voice input interface
    public func showVoiceInput() {
        showingVoiceInput = true
    }
    
    /// Hide voice input interface
    public func hideVoiceInput() {
        if isRecording {
            cancelRecording()
        }
        showingVoiceInput = false
    }
    
    /// Clear voice input success state
    public func clearVoiceInputSuccess() {
        voiceInputSuccess = nil
    }
    
    // MARK: - NLP Processing Methods
    
    /// Process suggestions for the current transcript (used for real-time feedback)
    private func processSuggestions(for transcript: String) async {
        guard !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            processingSuggestions = []
            return
        }
        
        do {
            let suggestions = await nlpService.getSuggestions(for: transcript)
            
            await MainActor.run {
                processingSuggestions = Array(suggestions.prefix(3)) // Show top 3 suggestions
            }
        } catch {
            print("Failed to get NLP suggestions: \(error)")
        }
    }
    
    /// Create processing context for NLP
    private func createProcessingContext() -> ProcessingContext {
        // This would ideally be enriched with user's current metrics, preferences, etc.
        return ProcessingContext(
            expectedMetricTypes: MetricType.allCases,
            locale: Locale.current,
            preferredMetricNames: nil,
            userPreferredPatterns: nil
        )
    }
    
    /// Add user correction for learning
    public func addUserCorrection(
        originalText: String,
        correctExtraction: ExtractedMetric
    ) {
        nlpService.addUserCorrection(
            originalText: originalText,
            correctExtraction: correctExtraction,
            incorrectResult: parseResult
        )
        
        print("Added user correction for NLP learning")
    }
    
    /// Get confidence estimate for current transcript
    public func getTranscriptConfidenceEstimate() async -> Float {
        guard !transcript.isEmpty else { return 0.0 }
        return 0.8 // Default confidence estimate
    }
    
    /// Check if current transcript is likely to be extractable
    public func isTranscriptLikelyExtractable() async -> Bool {
        guard !transcript.isEmpty else { return false }
        return transcript.count > 10 // Simple heuristic
    }
    
    // MARK: - Private Methods
    
    private func updateSessionInfo(_ session: RecordingSession?) {
        guard let session = session else {
            recordingDuration = 0.0
            remainingTime = 0.0
            recordingProgress = 0.0
            recordingStatus = "Ready"
            return
        }
        
        recordingDuration = session.duration
        remainingTime = session.remainingTime
        recordingProgress = session.progress
        recordingStatus = session.state.displayName
    }
    
    private func handleVoiceRecognitionError(_ error: VoiceRecognitionError?) {
        voiceError = error
        
        if let error = error {
            setError(error.localizedDescription)
            
            // Stop recording on error
            if isRecording {
                stopRecordingTimer()
                stopVibrationFeedback()
            }
        }
    }
    
    private func processRecordingResults() {
        guard let processedTranscript = processTranscript() else { return }
        
        // Auto-accept good quality transcripts
        if confidence >= 0.7 { // High confidence threshold
            acceptTranscript()
        }
    }
    
    // MARK: - Recording Timer
    
    private func startRecordingTimer() {
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            // Timer updates are handled through the session binding
        }
    }
    
    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }
    
    // MARK: - Vibration Feedback
    
    private func startVibrationFeedback() {
        stopVibrationFeedback() // Cancel any existing task
        
        vibrationFeedbackTask = Task {
            while !Task.isCancelled && isRecording {
                // Provide subtle haptic feedback during recording
                await hapticManager.triggerVoiceRecordingPulseFeedback()
                
                try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
            }
        }
    }
    
    private func stopVibrationFeedback() {
        vibrationFeedbackTask?.cancel()
        vibrationFeedbackTask = nil
    }
    
    // MARK: - Computed Properties
    
    /// Whether recording can be started
    public var canStartRecording: Bool {
        return !isRecording && isVoiceAvailable && hasPermissions
    }
    
    /// Whether recording can be stopped
    public var canStopRecording: Bool {
        return isRecording
    }
    
    /// Whether transcript is available and usable
    public var hasUsableTranscript: Bool {
        return !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
               confidence >= minimumConfidenceThreshold
    }
    
    /// Whether the transcript has been successfully processed by NLP
    public var hasProcessedData: Bool {
        return parseResult?.isSuccessful == true && !parseResult!.extractedMetrics.isEmpty
    }
    
    /// Whether any processing (voice or NLP) is currently active
    public var isAnyProcessingActive: Bool {
        return isRecording || isProcessingNLP
    }
    
    /// Summary of extracted data for display
    public var extractedDataSummary: String {
        guard let result = parseResult, result.isSuccessful else {
            return "No data extracted"
        }
        
        let metricCount = result.extractedMetrics.count
        if metricCount == 0 {
            return "No metrics found"
        } else if metricCount == 1 {
            let metric = result.extractedMetrics.first!
            return "\(metric.metricType.displayName): \(metric.displayValue)"
        } else {
            return "\(metricCount) metrics extracted"
        }
    }
    
    /// Overall confidence combining voice recognition and NLP confidence
    public var overallConfidence: Float {
        let voiceConfidence = confidence
        let nlpConfidence = parseResult?.confidence ?? 0.0
        
        if parseResult != nil {
            // Weighted average favoring NLP confidence if available
            return (voiceConfidence * 0.3) + (nlpConfidence * 0.7)
        } else {
            return voiceConfidence
        }
    }
    
    /// Formatted transcript for display
    public var displayTranscript: String {
        let cleaned = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Start speaking..." : cleaned
    }
    
    /// Confidence percentage for display
    public var confidencePercentage: String {
        return String(format: "%.0f%%", confidence * 100)
    }
    
    /// Formatted recording duration
    public var formattedDuration: String {
        let minutes = Int(recordingDuration) / 60
        let seconds = Int(recordingDuration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    /// Formatted remaining time
    public var formattedRemainingTime: String {
        let minutes = Int(remainingTime) / 60
        let seconds = Int(remainingTime) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Voice Input Success

/// Success state for voice input completion
public struct VoiceInputSuccess: Identifiable {
    public let id = UUID()
    public let transcript: String
    public let confidence: Float
    public let duration: TimeInterval
    public let timestamp: Date = Date()
    
    public var confidencePercentage: String {
        return String(format: "%.0f%%", confidence * 100)
    }
    
    public var formattedDuration: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}