//
//  RecordingSession.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Speech

/// Model representing a voice recording session
public struct RecordingSession: Identifiable, Equatable {
    
    // MARK: - Properties
    
    /// Unique identifier for the session
    public let id: String
    
    /// When the session started
    public let startTime: Date
    
    /// When the session ended (nil if still active)
    public var endTime: Date?
    
    /// Current state of the recording session
    public var state: RecordingState
    
    /// Current transcript from speech recognition
    public var transcript: String
    
    /// Confidence level of the speech recognition (0.0 to 1.0)
    public var confidence: Float
    
    /// Current audio level (0.0 to 1.0)
    public var audioLevel: Float
    
    /// Duration of the recording in seconds
    public var duration: TimeInterval {
        let end = endTime ?? Date()
        return end.timeIntervalSince(startTime)
    }
    
    /// Whether the session is currently active
    public var isActive: Bool {
        return endTime == nil && (state == .recording || state == .paused)
    }
    
    /// Maximum recording duration in seconds
    public let maxDuration: TimeInterval
    
    /// Remaining recording time in seconds
    public var remainingTime: TimeInterval {
        return max(0, maxDuration - duration)
    }
    
    /// Whether the session has timed out
    public var hasTimedOut: Bool {
        return duration >= maxDuration
    }
    
    /// Error that occurred during recording (if any)
    public var error: VoiceRecognitionError?
    
    /// Language locale for speech recognition
    public let locale: Locale
    
    /// Whether to use on-device speech recognition
    public let requiresOnDeviceRecognition: Bool
    
    // MARK: - Initialization
    
    public init(
        id: String = UUID().uuidString,
        startTime: Date = Date(),
        maxDuration: TimeInterval = 60.0, // 1 minute default
        locale: Locale = Locale.current,
        requiresOnDeviceRecognition: Bool = false
    ) {
        self.id = id
        self.startTime = startTime
        self.endTime = nil
        self.state = .idle
        self.transcript = ""
        self.confidence = 0.0
        self.audioLevel = 0.0
        self.maxDuration = maxDuration
        self.error = nil
        self.locale = locale
        self.requiresOnDeviceRecognition = requiresOnDeviceRecognition
    }
    
    // MARK: - Methods
    
    /// Update the session with new transcript
    public mutating func updateTranscript(_ newTranscript: String, confidence: Float) {
        self.transcript = newTranscript
        self.confidence = confidence
    }
    
    /// Update the current audio level
    public mutating func updateAudioLevel(_ level: Float) {
        self.audioLevel = max(0.0, min(1.0, level))
    }
    
    /// Start the recording session
    public mutating func start() {
        guard state == .idle else { return }
        state = .recording
        error = nil
    }
    
    /// Pause the recording session
    public mutating func pause() {
        guard state == .recording else { return }
        state = .paused
    }
    
    /// Resume the recording session
    public mutating func resume() {
        guard state == .paused else { return }
        state = .recording
    }
    
    /// Stop the recording session
    public mutating func stop() {
        guard isActive else { return }
        state = .completed
        endTime = Date()
    }
    
    /// Cancel the recording session
    public mutating func cancel() {
        state = .cancelled
        endTime = Date()
        transcript = ""
    }
    
    /// Set an error state
    public mutating func setError(_ error: VoiceRecognitionError) {
        self.error = error
        self.state = .error
        self.endTime = Date()
    }
    
    /// Check if session needs timeout
    public mutating func checkTimeout() {
        if hasTimedOut && isActive {
            state = .timedOut
            endTime = Date()
        }
    }
    
    /// Create a copy with updated state
    public func updating(
        state: RecordingState? = nil,
        transcript: String? = nil,
        confidence: Float? = nil,
        audioLevel: Float? = nil,
        error: VoiceRecognitionError? = nil
    ) -> RecordingSession {
        var updated = self
        
        if let state = state {
            updated.state = state
        }
        
        if let transcript = transcript {
            updated.transcript = transcript
        }
        
        if let confidence = confidence {
            updated.confidence = confidence
        }
        
        if let audioLevel = audioLevel {
            updated.audioLevel = audioLevel
        }
        
        if let error = error {
            updated.error = error
            updated.state = .error
            updated.endTime = Date()
        }
        
        return updated
    }
}

// MARK: - Recording State

/// States a recording session can be in
public enum RecordingState: String, CaseIterable, Codable {
    case idle
    case recording
    case paused
    case processing
    case completed
    case cancelled
    case error
    case timedOut
    
    public var displayName: String {
        switch self {
        case .idle:
            return "Ready"
        case .recording:
            return "Recording"
        case .paused:
            return "Paused"
        case .processing:
            return "Processing"
        case .completed:
            return "Completed"
        case .cancelled:
            return "Cancelled"
        case .error:
            return "Error"
        case .timedOut:
            return "Timed Out"
        }
    }
    
    public var isActive: Bool {
        return self == .recording || self == .paused
    }
    
    public var canRecord: Bool {
        return self == .idle || self == .paused
    }
    
    public var canPause: Bool {
        return self == .recording
    }
    
    public var canStop: Bool {
        return self == .recording || self == .paused
    }
    
    public var canCancel: Bool {
        return isActive
    }
}

// MARK: - Voice Recognition Errors

/// Errors that can occur during voice recognition
public enum VoiceRecognitionError: Error, LocalizedError, Equatable {
    case microphonePermissionDenied
    case speechRecognitionPermissionDenied
    case speechRecognitionNotAvailable
    case audioEngineFailure(String)
    case speechRecognitionFailure(String)
    case sessionTimeout
    case cancelled
    case unknownError(String)
    
    public var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone access is required for voice input. Please enable in Settings."
        case .speechRecognitionPermissionDenied:
            return "Speech recognition permission is required. Please enable in Settings."
        case .speechRecognitionNotAvailable:
            return "Speech recognition is not available on this device."
        case .audioEngineFailure(let message):
            return "Audio recording failed: \(message)"
        case .speechRecognitionFailure(let message):
            return "Speech recognition failed: \(message)"
        case .sessionTimeout:
            return "Recording session timed out. Please try again."
        case .cancelled:
            return "Recording was cancelled."
        case .unknownError(let message):
            return "An unexpected error occurred: \(message)"
        }
    }
    
    public var recoverySuggestion: String? {
        switch self {
        case .microphonePermissionDenied, .speechRecognitionPermissionDenied:
            return "Check your privacy settings and grant the necessary permissions."
        case .speechRecognitionNotAvailable:
            return "Try using manual input instead."
        case .audioEngineFailure, .speechRecognitionFailure:
            return "Please try recording again."
        case .sessionTimeout:
            return "Try speaking in shorter segments."
        case .cancelled:
            return nil
        case .unknownError:
            return "Please try again or contact support if the problem persists."
        }
    }
    
    public var isRetryable: Bool {
        switch self {
        case .microphonePermissionDenied, .speechRecognitionPermissionDenied, .speechRecognitionNotAvailable:
            return false
        case .audioEngineFailure, .speechRecognitionFailure, .sessionTimeout, .unknownError:
            return true
        case .cancelled:
            return false
        }
    }
}

// MARK: - Extensions

public extension RecordingSession {
    
    /// Format the duration as a display string
    var durationDisplayString: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    /// Format the remaining time as a display string
    var remainingTimeDisplayString: String {
        let minutes = Int(remainingTime) / 60
        let seconds = Int(remainingTime) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    /// Progress as a percentage (0.0 to 1.0)
    var progress: Double {
        return min(1.0, duration / maxDuration)
    }
    
    /// Whether the transcript has content
    var hasTranscript: Bool {
        return !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    /// Confidence level as a percentage string
    var confidenceDisplayString: String {
        return String(format: "%.0f%%", confidence * 100)
    }
    
    /// Whether the session was successful
    var wasSuccessful: Bool {
        return state == .completed && hasTranscript
    }
}