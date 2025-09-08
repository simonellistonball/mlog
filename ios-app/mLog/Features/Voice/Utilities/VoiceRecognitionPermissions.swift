//
//  VoiceRecognitionPermissions.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import AVFoundation
import Speech
import Combine
import UIKit

/// Manager for handling voice recognition permissions
@MainActor
public final class VoiceRecognitionPermissions: ObservableObject {
    
    // MARK: - Published Properties
    
    /// Current microphone permission status
    @Published public private(set) var microphoneStatus: AVAudioSession.RecordPermission = .undetermined
    
    /// Current speech recognition permission status
    @Published public private(set) var speechRecognitionStatus: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    
    /// Whether all required permissions are granted
    @Published public private(set) var allPermissionsGranted: Bool = false
    
    /// Whether permissions are currently being requested
    @Published public private(set) var isRequestingPermissions: Bool = false
    
    // MARK: - Private Properties
    
    private let logger: Logger
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    public init(logger: Logger = Logger.shared) {
        self.logger = logger
        
        setupPermissionMonitoring()
        refreshPermissionStatus()
    }
    
    // MARK: - Setup
    
    private func setupPermissionMonitoring() {
        // Combine microphone and speech recognition status to determine overall permission
        Publishers.CombineLatest($microphoneStatus, $speechRecognitionStatus)
            .map { micStatus, speechStatus in
                return micStatus == .granted && speechStatus == .authorized
            }
            .assign(to: \.allPermissionsGranted, on: self)
            .store(in: &cancellables)
        
        // Monitor app state changes to refresh permissions
        NotificationCenter.default
            .publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.refreshPermissionStatus()
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Permission Status
    
    /// Refresh the current permission status
    public func refreshPermissionStatus() {
        microphoneStatus = AVAudioSession.sharedInstance().recordPermission
        speechRecognitionStatus = SFSpeechRecognizer.authorizationStatus()
        
        logger.info("Permission status - Microphone: \(microphoneStatus.displayName), Speech: \(speechRecognitionStatus.displayName)")
    }
    
    /// Check if voice recognition is available
    public var isVoiceRecognitionAvailable: Bool {
        return SFSpeechRecognizer(locale: Locale.current) != nil
    }
    
    /// Check if on-device recognition is supported
    public var isOnDeviceRecognitionSupported: Bool {
        guard let recognizer = SFSpeechRecognizer(locale: Locale.current) else { return false }
        return recognizer.supportsOnDeviceRecognition
    }
    
    // MARK: - Permission Requests
    
    /// Request all required permissions for voice recognition
    public func requestAllPermissions() async -> Bool {
        guard !isRequestingPermissions else {
            logger.warning("Permission request already in progress")
            return false
        }
        
        isRequestingPermissions = true
        defer { isRequestingPermissions = false }
        
        logger.info("Requesting voice recognition permissions")
        
        // Request microphone permission first
        let microphoneGranted = await requestMicrophonePermission()
        guard microphoneGranted else {
            logger.error("Microphone permission denied")
            return false
        }
        
        // Then request speech recognition permission
        let speechGranted = await requestSpeechRecognitionPermission()
        guard speechGranted else {
            logger.error("Speech recognition permission denied")
            return false
        }
        
        // Refresh status after all requests
        refreshPermissionStatus()
        
        logger.info("All voice recognition permissions granted")
        return allPermissionsGranted
    }
    
    /// Request microphone permission
    public func requestMicrophonePermission() async -> Bool {
        return await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
                Task { @MainActor in
                    self?.microphoneStatus = AVAudioSession.sharedInstance().recordPermission
                    self?.logger.info("Microphone permission: \(granted ? "granted" : "denied")")
                    continuation.resume(returning: granted)
                }
            }
        }
    }
    
    /// Request speech recognition permission
    public func requestSpeechRecognitionPermission() async -> Bool {
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { [weak self] status in
                Task { @MainActor in
                    self?.speechRecognitionStatus = status
                    let granted = status == .authorized
                    self?.logger.info("Speech recognition permission: \(granted ? "granted" : "denied")")
                    continuation.resume(returning: granted)
                }
            }
        }
    }
    
    // MARK: - Permission Guidance
    
    /// Get user-friendly message for current permission state
    public var permissionMessage: String {
        if allPermissionsGranted {
            return "Voice recognition is ready to use."
        }
        
        var messages: [String] = []
        
        if microphoneStatus != .granted {
            messages.append("Microphone access is required to record audio.")
        }
        
        if speechRecognitionStatus != .authorized {
            messages.append("Speech recognition permission is required to convert speech to text.")
        }
        
        return messages.joined(separator: " ")
    }
    
    /// Get instructions for enabling permissions in Settings
    public var settingsInstructions: String {
        return "Go to Settings > Privacy & Security > \(microphoneStatus != .granted ? "Microphone" : "Speech Recognition") and enable access for mLog."
    }
    
    /// Whether user should be directed to Settings
    public var shouldDirectToSettings: Bool {
        return microphoneStatus == .denied || speechRecognitionStatus == .denied
    }
    
    // MARK: - Validation
    
    /// Validate permissions before starting recording
    public func validatePermissions() throws {
        guard isVoiceRecognitionAvailable else {
            throw VoiceRecognitionError.speechRecognitionNotAvailable
        }
        
        switch microphoneStatus {
        case .denied:
            throw VoiceRecognitionError.microphonePermissionDenied
        case .undetermined:
            // This shouldn't happen if permissions were requested properly
            throw VoiceRecognitionError.microphonePermissionDenied
        case .granted:
            break // OK
        @unknown default:
            throw VoiceRecognitionError.microphonePermissionDenied
        }
        
        switch speechRecognitionStatus {
        case .denied, .restricted:
            throw VoiceRecognitionError.speechRecognitionPermissionDenied
        case .notDetermined:
            // This shouldn't happen if permissions were requested properly
            throw VoiceRecognitionError.speechRecognitionPermissionDenied
        case .authorized:
            break // OK
        @unknown default:
            throw VoiceRecognitionError.speechRecognitionPermissionDenied
        }
    }
    
    // MARK: - Utility Methods
    
    /// Open app settings
    public func openAppSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else {
            logger.error("Failed to create settings URL")
            return
        }
        
        UIApplication.shared.open(settingsURL) { [weak self] success in
            self?.logger.info("Opened settings: \(success)")
        }
    }
    
    /// Check if we can request permissions (not already denied)
    public var canRequestPermissions: Bool {
        let canRequestMicrophone = microphoneStatus != .denied
        let canRequestSpeech = speechRecognitionStatus != .denied && speechRecognitionStatus != .restricted
        return canRequestMicrophone && canRequestSpeech
    }
}

// MARK: - Permission Status Extensions

private extension AVAudioSession.RecordPermission {
    var displayName: String {
        switch self {
        case .undetermined:
            return "Undetermined"
        case .denied:
            return "Denied"
        case .granted:
            return "Granted"
        @unknown default:
            return "Unknown"
        }
    }
}

private extension SFSpeechRecognizerAuthorizationStatus {
    var displayName: String {
        switch self {
        case .notDetermined:
            return "Not Determined"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .authorized:
            return "Authorized"
        @unknown default:
            return "Unknown"
        }
    }
}

// MARK: - Permission Helper

/// Helper for managing voice recognition permissions in views
public struct VoicePermissionHelper {
    
    /// Present permission request with user-friendly messaging
    public static func requestPermissionsWithUserGuidance(
        permissions: VoiceRecognitionPermissions,
        presentAlert: @escaping (String, String, [AlertAction]) -> Void
    ) async -> Bool {
        // Check if permissions are already granted
        if await permissions.allPermissionsGranted {
            return true
        }
        
        // Check if we can request permissions
        guard await permissions.canRequestPermissions else {
            // Show settings direction
            await MainActor.run {
                presentAlert(
                    "Permissions Required",
                    permissions.settingsInstructions,
                    [
                        AlertAction(title: "Settings", isDefault: true) {
                            permissions.openAppSettings()
                        },
                        AlertAction(title: "Cancel", isDefault: false) { }
                    ]
                )
            }
            return false
        }
        
        // Show informative message before requesting
        let shouldProceed = await withCheckedContinuation { continuation in
            presentAlert(
                "Voice Input Permissions",
                "mLog needs access to your microphone and speech recognition to enable voice input. This helps you quickly log entries by speaking instead of typing.",
                [
                    AlertAction(title: "Grant Permissions", isDefault: true) {
                        continuation.resume(returning: true)
                    },
                    AlertAction(title: "Not Now", isDefault: false) {
                        continuation.resume(returning: false)
                    }
                ]
            )
        }
        
        guard shouldProceed else { return false }
        
        // Request permissions
        return await permissions.requestAllPermissions()
    }
}

// MARK: - Alert Action

public struct AlertAction {
    public let title: String
    public let isDefault: Bool
    public let action: () -> Void
    
    public init(title: String, isDefault: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isDefault = isDefault
        self.action = action
    }
}