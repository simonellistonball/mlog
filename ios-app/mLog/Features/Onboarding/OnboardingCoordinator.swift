//
//  OnboardingCoordinator.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Combine

/// Coordinates the guest onboarding flow and manages state
@MainActor
public class OnboardingCoordinator: ObservableObject {
    
    // MARK: - Onboarding Steps
    
    public enum Step: Int, CaseIterable {
        case welcome = 0
        case metricSelection = 1
        case firstLog = 2
        case completion = 3
        
        var title: String {
            switch self {
            case .welcome:
                return "Welcome to mLog"
            case .metricSelection:
                return "Choose Your Metrics"
            case .firstLog:
                return "Log Your First Entry"
            case .completion:
                return "You're All Set!"
            }
        }
        
        var description: String {
            switch self {
            case .welcome:
                return "Track what matters to you with beautiful, simple logging"
            case .metricSelection:
                return "Select 3-5 metrics to start tracking your daily patterns"
            case .firstLog:
                return "Let's add your first entry to get started"
            case .completion:
                return "Welcome to your personal tracking journey"
            }
        }
    }
    
    // MARK: - Published Properties
    
    @Published public var currentStep: Step = .welcome
    @Published public var selectedMetrics: Set<String> = []
    @Published public var isLoading = false
    @Published public var error: Error?
    
    // MARK: - Dependencies
    
    private let guestRepository: GuestRepositoryProtocol
    private let navigationCoordinator: NavigationCoordinator
    private let logger: Logger
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Constants
    
    private let minMetrics = 3
    private let maxMetrics = 5
    
    // MARK: - Initialization
    
    public init(
        guestRepository: GuestRepositoryProtocol,
        navigationCoordinator: NavigationCoordinator,
        logger: Logger = Logger.shared
    ) {
        self.guestRepository = guestRepository
        self.navigationCoordinator = navigationCoordinator
        self.logger = logger
        
        logger.info("OnboardingCoordinator initialized")
    }
    
    // MARK: - Navigation Methods
    
    public func goToNext() {
        guard let nextStep = Step(rawValue: currentStep.rawValue + 1) else {
            completeOnboarding()
            return
        }
        
        switch currentStep {
        case .welcome:
            currentStep = nextStep
        case .metricSelection:
            if canProceedFromMetricSelection() {
                currentStep = nextStep
            }
        case .firstLog:
            currentStep = nextStep
        case .completion:
            completeOnboarding()
        }
        
        logger.info("Onboarding advanced to step: \(nextStep)")
    }
    
    public func goToPrevious() {
        guard let previousStep = Step(rawValue: currentStep.rawValue - 1) else {
            return
        }
        
        currentStep = previousStep
        logger.info("Onboarding returned to step: \(previousStep)")
    }
    
    public func goToStep(_ step: Step) {
        currentStep = step
        logger.info("Onboarding jumped to step: \(step)")
    }
    
    public func skipOnboarding() {
        logger.info("User skipped onboarding")
        completeOnboarding()
    }
    
    // MARK: - Metric Selection
    
    public func toggleMetric(_ metricType: MetricType) {
        let metricKey = metricType.rawValue
        
        if selectedMetrics.contains(metricKey) {
            selectedMetrics.remove(metricKey)
        } else if selectedMetrics.count < maxMetrics {
            selectedMetrics.insert(metricKey)
        }
        
        logger.info("Metric selection updated: \(selectedMetrics.count) metrics selected")
    }
    
    public func isMetricSelected(_ metricType: MetricType) -> Bool {
        return selectedMetrics.contains(metricType.rawValue)
    }
    
    public func canProceedFromMetricSelection() -> Bool {
        return selectedMetrics.count >= minMetrics
    }
    
    // MARK: - Guest Session Setup
    
    public func setupGuestSession() async {
        isLoading = true
        error = nil
        
        do {
            // Initialize guest session
            let session = try await guestRepository.initializeSession()
            logger.info("Guest session initialized: \(session.id)")
            
            // Create selected metrics
            let metricsToCreate = createSelectedMetrics()
            let createdMetrics = try await guestRepository.createMetrics(metricsToCreate)
            logger.info("Created \(createdMetrics.count) metrics during onboarding")
            
            isLoading = false
            
        } catch {
            self.error = error
            isLoading = false
            logger.error("Failed to setup guest session: \(error)")
        }
    }
    
    private func createSelectedMetrics() -> [GuestMetric] {
        return selectedMetrics.compactMap { metricKey in
            guard let metricType = MetricType(rawValue: metricKey) else { return nil }
            
            switch metricType {
            case .numeric:
                return GuestMetric(
                    name: "Daily Steps",
                    description: "Track your daily step count",
                    type: .numeric,
                    configuration: NumericConfiguration(
                        unit: "steps",
                        minimumValue: 0,
                        maximumValue: 50000,
                        allowsDecimals: false
                    ),
                    displayOrder: 0,
                    colorHex: "#4ECDC4",
                    iconName: "figure.walk"
                )
            case .scale:
                return GuestMetric(
                    name: "Mood",
                    description: "Rate your mood on a scale of 1-10",
                    type: .scale,
                    configuration: ScaleConfiguration(
                        minimumValue: 1,
                        maximumValue: 10,
                        labels: ["😞", "😕", "😐", "🙂", "😊", "😃", "😄", "😁", "🤗", "🥳"]
                    ),
                    displayOrder: 1,
                    colorHex: "#FF6B6B",
                    iconName: "face.smiling"
                )
            case .boolean:
                return GuestMetric(
                    name: "Exercise",
                    description: "Did you exercise today?",
                    type: .boolean,
                    configuration: BooleanConfiguration(
                        trueLabel: "Exercised",
                        falseLabel: "No Exercise"
                    ),
                    displayOrder: 2,
                    colorHex: "#96CEB4",
                    iconName: "figure.run"
                )
            case .text:
                return GuestMetric(
                    name: "Daily Notes",
                    description: "Capture your thoughts and observations",
                    type: .text,
                    configuration: TextConfiguration(
                        maxLength: 500,
                        allowsMultiline: true,
                        placeholder: "What's on your mind today?"
                    ),
                    displayOrder: 3,
                    colorHex: "#F39C12",
                    iconName: "note.text"
                )
            case .duration:
                return GuestMetric(
                    name: "Sleep",
                    description: "Track your sleep duration",
                    type: .duration,
                    configuration: DurationConfiguration(
                        unit: .hours,
                        minimumDuration: 0,
                        maximumDuration: 24 * 3600
                    ),
                    displayOrder: 4,
                    colorHex: "#A8A8F0",
                    iconName: "bed.double"
                )
            case .photo:
                return GuestMetric(
                    name: "Progress Photos",
                    description: "Visual tracking with photos",
                    type: .photo,
                    configuration: PhotoConfiguration(
                        maxPhotos: 1,
                        allowsAnnotations: false
                    ),
                    displayOrder: 5,
                    colorHex: "#E67E22",
                    iconName: "camera"
                )
            }
        }
    }
    
    // MARK: - First Log Entry
    
    public func createFirstLogEntry(for metricType: MetricType, value: Any) async {
        isLoading = true
        error = nil
        
        do {
            // Find the metric
            let metrics = try await guestRepository.getMetrics(includeInactive: false)
            guard let metric = metrics.first(where: { $0.type == metricType }),
                  let session = try await guestRepository.getCurrentSession() else {
                throw OnboardingError.metricNotFound
            }
            
            // Create entry value
            let entryValue = try EntryValue(from: value, type: metricType)
            
            // Create entry
            let entry = GuestEntry(
                metricId: metric.id,
                value: entryValue,
                sessionId: session.id
            )
            
            let loggedEntry = try await guestRepository.logEntry(entry, validateValue: true)
            logger.info("First log entry created: \(loggedEntry.id)")
            
            isLoading = false
            
        } catch {
            self.error = error
            isLoading = false
            logger.error("Failed to create first log entry: \(error)")
        }
    }
    
    // MARK: - Completion
    
    private func completeOnboarding() {
        logger.info("Onboarding completed")
        
        // Mark onboarding as completed
        UserDefaults.standard.set(true, forKey: "OnboardingCompleted")
        
        // Navigate to main app
        navigationCoordinator.navigate(to: .guestDashboard)
    }
    
    // MARK: - Progress
    
    public var progress: Double {
        return Double(currentStep.rawValue) / Double(Step.allCases.count - 1)
    }
    
    public var canGoNext: Bool {
        switch currentStep {
        case .welcome:
            return true
        case .metricSelection:
            return canProceedFromMetricSelection()
        case .firstLog:
            return true
        case .completion:
            return true
        }
    }
    
    public var canGoPrevious: Bool {
        return currentStep.rawValue > 0
    }
}

// MARK: - Onboarding Errors

public enum OnboardingError: LocalizedError {
    case metricNotFound
    case sessionNotFound
    case invalidEntryValue
    
    public var errorDescription: String? {
        switch self {
        case .metricNotFound:
            return "Selected metric not found"
        case .sessionNotFound:
            return "Guest session not found"
        case .invalidEntryValue:
            return "Invalid entry value provided"
        }
    }
}

// MARK: - Analytics Support

public extension OnboardingCoordinator {
    
    func trackStepViewed(_ step: Step) {
        logger.info("Onboarding step viewed: \(step)")
        // TODO: Add analytics tracking
    }
    
    func trackMetricSelected(_ metricType: MetricType) {
        logger.info("Onboarding metric selected: \(metricType)")
        // TODO: Add analytics tracking
    }
    
    func trackOnboardingCompleted() {
        logger.info("Onboarding flow completed")
        // TODO: Add analytics tracking
    }
    
    func trackOnboardingSkipped() {
        logger.info("Onboarding flow skipped")
        // TODO: Add analytics tracking
    }
}