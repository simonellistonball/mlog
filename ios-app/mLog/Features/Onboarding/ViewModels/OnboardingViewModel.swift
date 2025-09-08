//
//  OnboardingViewModel.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import SwiftUI

/// Main view model for onboarding flow
@MainActor
public final class OnboardingViewModel: BaseViewModel {
    
    // MARK: - Published Properties
    
    /// Current onboarding step
    @Published public var currentStep: OnboardingStep = .welcome
    
    /// Selected metrics during onboarding
    @Published public var selectedMetrics: Set<OnboardingMetric> = []
    
    /// Progress through onboarding steps (0.0 - 1.0)
    @Published public var progress: Double = 0.0
    
    /// Whether tutorial interaction has been completed
    @Published public var hasTutorialInteraction = false
    
    /// First log entry from tutorial
    @Published public var tutorialEntry: GuestEntry?
    
    /// Whether onboarding has been completed successfully
    @Published public var isCompleted = false
    
    /// Whether user can skip current step
    @Published public var canSkipStep = false
    
    // MARK: - Dependencies
    
    private let guestRepository: GuestRepositoryProtocol
    private let navigationCoordinator: NavigationCoordinator
    private let appState: AppState
    private let logger: Logger
    
    // MARK: - Private Properties
    
    private var createdSession: GuestSession?
    
    // MARK: - Initialization
    
    public init(
        guestRepository: GuestRepositoryProtocol? = nil,
        navigationCoordinator: NavigationCoordinator? = nil,
        appState: AppState? = nil,
        logger: Logger = Logger.shared
    ) {
        self.guestRepository = guestRepository ?? DIContainer.shared.forceResolve(GuestRepositoryProtocol.self)
        self.navigationCoordinator = navigationCoordinator ?? DIContainer.shared.forceResolve(NavigationCoordinator.self)
        self.appState = appState ?? AppState.shared
        self.logger = logger
        
        super.init()
        
        setupBindings()
        updateProgress()
    }
    
    // MARK: - Public Methods
    
    /// Start the onboarding flow
    public func startOnboarding() {
        logger.info("Starting onboarding flow")
        currentStep = .welcome
        updateProgress()
        trackAnalyticsEvent("onboarding_started")
    }
    
    /// Move to next onboarding step
    public func nextStep() {
        withAnimation(.easeInOut(duration: Spacing.animationStandard)) {
            switch currentStep {
            case .welcome:
                currentStep = .metricSelection
            case .metricSelection:
                if selectedMetrics.isEmpty {
                    setError("Please select at least one metric to continue")
                    return
                }
                createGuestSessionAndMetrics()
                currentStep = .tutorial
            case .tutorial:
                if !hasTutorialInteraction {
                    setError("Please complete the tutorial to continue")
                    return
                }
                currentStep = .completion
            case .completion:
                completeOnboarding()
            }
            updateProgress()
        }
    }
    
    /// Move to previous onboarding step
    public func previousStep() {
        withAnimation(.easeInOut(duration: Spacing.animationStandard)) {
            switch currentStep {
            case .welcome:
                // Can't go back from welcome
                break
            case .metricSelection:
                currentStep = .welcome
            case .tutorial:
                currentStep = .metricSelection
            case .completion:
                currentStep = .tutorial
            }
            updateProgress()
        }
    }
    
    /// Skip current onboarding step if allowed
    public func skipStep() {
        guard canSkipStep else { return }
        
        switch currentStep {
        case .welcome:
            break // Can't skip welcome
        case .metricSelection:
            // Use default metrics if user skips selection
            selectedMetrics = Set(OnboardingMetric.recommended)
            nextStep()
        case .tutorial:
            // Mark tutorial as completed without interaction
            hasTutorialInteraction = true
            nextStep()
        case .completion:
            break // Can't skip completion
        }
        
        trackAnalyticsEvent("onboarding_step_skipped", parameters: [
            "step": currentStep.rawValue
        ])
    }
    
    /// Toggle metric selection
    public func toggleMetric(_ metric: OnboardingMetric) {
        if selectedMetrics.contains(metric) {
            selectedMetrics.remove(metric)
        } else {
            if selectedMetrics.count < 5 { // Limit to 5 metrics
                selectedMetrics.insert(metric)
            }
        }
        
        trackAnalyticsEvent("onboarding_metric_toggled", parameters: [
            "metric": metric.rawValue,
            "selected": selectedMetrics.contains(metric),
            "total_selected": selectedMetrics.count
        ])
    }
    
    /// Complete tutorial interaction
    public func completeTutorialInteraction(with entry: GuestEntry) {
        tutorialEntry = entry
        hasTutorialInteraction = true
        
        trackAnalyticsEvent("onboarding_tutorial_completed", parameters: [
            "metric_type": entry.value.compatibleType?.rawValue ?? "unknown"
        ])
    }
    
    /// Complete entire onboarding flow
    public func completeOnboarding() {
        isLoading = true
        
        Task {
            do {
                // Mark onboarding as completed in app state
                appState.completeGuestOnboarding()
                
                // Navigate to main app
                navigationCoordinator.navigationState.dismissFullScreen()
                navigationCoordinator.navigationState.switchTab(to: .log)
                
                isCompleted = true
                isLoading = false
                
                trackAnalyticsEvent("onboarding_completed", parameters: [
                    "selected_metrics_count": selectedMetrics.count,
                    "had_tutorial_interaction": hasTutorialInteraction
                ])
                
                logger.info("Onboarding completed successfully")
                
            } catch {
                setError("Failed to complete onboarding: \(error.localizedDescription)")
                isLoading = false
            }
        }
    }
    
    /// Restart onboarding flow
    public func restartOnboarding() {
        currentStep = .welcome
        selectedMetrics.removeAll()
        hasTutorialInteraction = false
        tutorialEntry = nil
        isCompleted = false
        createdSession = nil
        clearError()
        updateProgress()
        
        trackAnalyticsEvent("onboarding_restarted")
    }
    
    // MARK: - Private Methods
    
    private func setupBindings() {
        // Update skip availability based on current step
        $currentStep
            .map { step in
                switch step {
                case .welcome: return false
                case .metricSelection: return true
                case .tutorial: return true
                case .completion: return false
                }
            }
            .assign(to: &$canSkipStep)
    }
    
    private func updateProgress() {
        let totalSteps = OnboardingStep.allCases.count
        let currentIndex = OnboardingStep.allCases.firstIndex(of: currentStep) ?? 0
        progress = Double(currentIndex) / Double(totalSteps - 1)
    }
    
    private func createGuestSessionAndMetrics() {
        isLoading = true
        
        Task {
            do {
                // Initialize guest session
                let session = try await guestRepository.initializeSession()
                createdSession = session
                
                // Create guest metrics from selected defaults
                let guestMetrics = selectedMetrics.map { defaultMetric in
                    defaultMetric.toGuestMetric()
                }
                
                // Note: The repository already creates default metrics during session init,
                // but we'll update with user's selection
                if !guestMetrics.isEmpty {
                    _ = try await guestRepository.createMetrics(guestMetrics)
                }
                
                isLoading = false
                logger.info("Created guest session with \(guestMetrics.count) metrics")
                
                trackAnalyticsEvent("onboarding_session_created", parameters: [
                    "metrics_count": guestMetrics.count
                ])
                
            } catch {
                setError("Failed to create session: \(error.localizedDescription)")
                isLoading = false
            }
        }
    }
    
    private func trackAnalyticsEvent(_ event: String, parameters: [String: Any] = [:]) {
        // TODO: Integrate with analytics service
        logger.info("Analytics event: \(event) with parameters: \(parameters)")
    }
}

// MARK: - Onboarding Steps

/// Enumeration of onboarding steps
public enum OnboardingStep: String, CaseIterable {
    case welcome = "welcome"
    case metricSelection = "metric_selection" 
    case tutorial = "tutorial"
    case completion = "completion"
    
    public var title: String {
        switch self {
        case .welcome:
            return "Welcome to mLog"
        case .metricSelection:
            return "Choose Your Metrics"
        case .tutorial:
            return "Your First Log"
        case .completion:
            return "You're All Set!"
        }
    }
    
    public var description: String {
        switch self {
        case .welcome:
            return "Start tracking what matters to you"
        case .metricSelection:
            return "Select the metrics you want to track daily"
        case .tutorial:
            return "Let's log your first entry together"
        case .completion:
            return "Welcome to your personal logging journey"
        }
    }
}

// MARK: - Default Metrics

/// Default metrics that users can choose from during onboarding
public enum OnboardingMetric: String, CaseIterable, Identifiable {
    case mood = "mood"
    case energy = "energy"
    case water = "water"
    case exercise = "exercise"
    case sleep = "sleep"
    case stress = "stress"
    case productivity = "productivity"
    case gratitude = "gratitude"
    case socialTime = "social_time"
    case screenTime = "screen_time"
    
    public var id: String { rawValue }
    
    public var name: String {
        switch self {
        case .mood: return "Mood"
        case .energy: return "Energy Level"
        case .water: return "Water Intake"
        case .exercise: return "Exercise"
        case .sleep: return "Sleep Duration"
        case .stress: return "Stress Level"
        case .productivity: return "Productivity"
        case .gratitude: return "Gratitude"
        case .socialTime: return "Social Time"
        case .screenTime: return "Screen Time"
        }
    }
    
    public var description: String {
        switch self {
        case .mood: return "How are you feeling today?"
        case .energy: return "Your energy level throughout the day"
        case .water: return "Glasses of water consumed"
        case .exercise: return "Did you exercise today?"
        case .sleep: return "How long did you sleep?"
        case .stress: return "How stressed do you feel?"
        case .productivity: return "How productive was your day?"
        case .gratitude: return "What are you grateful for?"
        case .socialTime: return "Time spent with others"
        case .screenTime: return "Hours spent on screens"
        }
    }
    
    public var icon: String {
        switch self {
        case .mood: return "face.smiling"
        case .energy: return "bolt.fill"
        case .water: return "drop.fill"
        case .exercise: return "figure.run"
        case .sleep: return "bed.double.fill"
        case .stress: return "brain.head.profile"
        case .productivity: return "chart.line.uptrend.xyaxis"
        case .gratitude: return "heart.fill"
        case .socialTime: return "person.2.fill"
        case .screenTime: return "display"
        }
    }
    
    public var color: String {
        switch self {
        case .mood: return "#FF6B6B"
        case .energy: return "#4ECDC4"
        case .water: return "#45B7D1"
        case .exercise: return "#96CEB4"
        case .sleep: return "#A8A8F0"
        case .stress: return "#FECA57"
        case .productivity: return "#FF9FF3"
        case .gratitude: return "#FF6B9D"
        case .socialTime: return "#6BCF7F"
        case .screenTime: return "#4D63FF"
        }
    }
    
    public var metricType: MetricType {
        switch self {
        case .mood, .energy, .stress, .productivity:
            return .scale
        case .water, .socialTime, .screenTime:
            return .numeric
        case .exercise:
            return .boolean
        case .sleep:
            return .duration
        case .gratitude:
            return .text
        }
    }
    
    /// Convert to GuestMetric
    public func toGuestMetric(displayOrder: Int = 0) -> GuestMetric {
        let configuration: MetricConfiguration
        
        switch metricType {
        case .scale:
            switch self {
            case .mood:
                configuration = ScaleConfiguration(
                    minimumValue: 1,
                    maximumValue: 10,
                    labels: ["Terrible", "Very Bad", "Bad", "Poor", "OK", "Good", "Pretty Good", "Great", "Excellent", "Perfect"]
                )
            case .energy:
                configuration = ScaleConfiguration(
                    minimumValue: 1,
                    maximumValue: 5,
                    labels: ["Exhausted", "Low", "Moderate", "High", "Energized"]
                )
            case .stress:
                configuration = ScaleConfiguration(
                    minimumValue: 1,
                    maximumValue: 5,
                    labels: ["Very Calm", "Calm", "Moderate", "Stressed", "Very Stressed"]
                )
            case .productivity:
                configuration = ScaleConfiguration(
                    minimumValue: 1,
                    maximumValue: 5,
                    labels: ["Unproductive", "Low", "Moderate", "High", "Very Productive"]
                )
            default:
                configuration = ScaleConfiguration(minimumValue: 1, maximumValue: 5)
            }
            
        case .numeric:
            switch self {
            case .water:
                configuration = NumericConfiguration(
                    unit: "glasses",
                    minimumValue: 0,
                    maximumValue: 20,
                    allowsDecimals: false
                )
            case .socialTime:
                configuration = NumericConfiguration(
                    unit: "hours",
                    minimumValue: 0,
                    maximumValue: 24,
                    allowsDecimals: true
                )
            case .screenTime:
                configuration = NumericConfiguration(
                    unit: "hours",
                    minimumValue: 0,
                    maximumValue: 24,
                    allowsDecimals: true
                )
            default:
                configuration = NumericConfiguration(unit: "", minimumValue: 0, maximumValue: 100)
            }
            
        case .boolean:
            configuration = BooleanConfiguration(
                trueLabel: "Yes",
                falseLabel: "No"
            )
            
        case .duration:
            configuration = DurationConfiguration(
                unit: .hours,
                minimumDuration: 0,
                maximumDuration: 24 * 3600 // 24 hours in seconds
            )
            
        case .text:
            configuration = TextConfiguration(
                maxLength: 500,
                placeholder: "Enter your thoughts..."
            )
            
        case .photo:
            configuration = PhotoConfiguration(
                maxPhotos: 1,
                allowsAnnotations: false
            )
        }
        
        return GuestMetric(
            name: name,
            description: description,
            type: metricType,
            configuration: configuration,
            displayOrder: displayOrder,
            colorHex: color,
            iconName: icon
        )
    }
    
    /// Recommended metrics for new users
    public static let recommended: [OnboardingMetric] = [
        .mood, .energy, .water, .exercise, .sleep
    ]
    
    /// Popular metrics
    public static let popular: [OnboardingMetric] = [
        .mood, .energy, .stress, .productivity, .gratitude
    ]
    
    /// Health-focused metrics
    public static let health: [OnboardingMetric] = [
        .water, .exercise, .sleep, .stress, .energy
    ]
    
    /// Wellness-focused metrics
    public static let wellness: [OnboardingMetric] = [
        .mood, .gratitude, .socialTime, .stress, .productivity
    ]
}