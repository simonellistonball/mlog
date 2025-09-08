//
//  NLPService.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine

/// Service protocol for Natural Language Processing functionality
public protocol NLPServiceProtocol: AnyObject {
    /// Process natural language input and extract structured data
    func processInput(
        _ text: String,
        context: ProcessingContext?
    ) async -> ParseResult
    
    /// Process multiple inputs in batch
    func processBatch(
        _ inputs: [String],
        context: ProcessingContext?
    ) async -> [ParseResult]
    
    /// Add user correction to improve future processing
    func addUserCorrection(
        originalText: String,
        correctExtraction: ExtractedMetric,
        incorrectResult: ParseResult?
    )
    
    /// Get processing suggestions for text
    func getSuggestions(for text: String) async -> [ProcessingSuggestion]
    
    /// Check if the service is currently processing
    var isProcessing: Bool { get }
    
    /// Current processing progress (0.0 to 1.0)
    var processingProgress: Double { get }
    
    /// Performance metrics publisher
    var performanceMetricsPublisher: AnyPublisher<ProcessingMetrics, Never> { get }
    
    /// Processing errors publisher
    var errorPublisher: AnyPublisher<NLPProcessingError?, Never> { get }
}

/// Production implementation of NLP service
@MainActor
public final class NLPService: NLPServiceProtocol, ObservableObject {
    
    // MARK: - Published Properties
    
    @Published private var _isProcessing: Bool = false
    @Published private var _processingProgress: Double = 0.0
    @Published private var _performanceMetrics: ProcessingMetrics = ProcessingMetrics()
    @Published private var _lastError: NLPProcessingError?
    
    // MARK: - Protocol Conformance
    
    public var isProcessing: Bool {
        return _isProcessing
    }
    
    public var processingProgress: Double {
        return _processingProgress
    }
    
    public var performanceMetricsPublisher: AnyPublisher<ProcessingMetrics, Never> {
        return $_performanceMetrics.eraseToAnyPublisher()
    }
    
    public var errorPublisher: AnyPublisher<NLPProcessingError?, Never> {
        return $_lastError.eraseToAnyPublisher()
    }
    
    // MARK: - Dependencies
    
    private let nlpProcessor: NLPProcessor
    private let logger: Logger
    
    // MARK: - Private Properties
    
    private var cancellables = Set<AnyCancellable>()
    private let configuration: NLPProcessor.Configuration
    
    // Cache for frequently processed patterns
    private let suggestionCache = NSCache<NSString, CachedSuggestions>()
    
    // User context management
    private var currentUserContext: UserContext = UserContext()
    
    // MARK: - Initialization
    
    public init(
        configuration: NLPProcessor.Configuration = .default,
        logger: Logger = Logger.shared
    ) {
        self.configuration = configuration
        self.logger = logger
        self.nlpProcessor = NLPProcessor(configuration: configuration, logger: logger)
        
        setupBindings()
        configureSuggestionCache()
        
        logger.info("NLP Service initialized")
    }
    
    // MARK: - Service Protocol Implementation
    
    public func processInput(
        _ text: String,
        context: ProcessingContext? = nil
    ) async -> ParseResult {
        
        logger.debug("Processing input: '\(text.prefix(50))...'")
        
        // Create enriched context if none provided
        let enrichedContext = context ?? createDefaultContext()
        
        // Update user context
        updateUserContext(with: text, context: enrichedContext)
        
        // Process the input
        let result = await nlpProcessor.processInput(text, context: enrichedContext)
        
        // Cache successful patterns for suggestions
        if result.isSuccessful {
            cacheSuccessfulPatterns(from: result)
        }
        
        logger.info("Processing completed - Success: \(result.isSuccessful), Confidence: \(String(format: "%.2f", result.confidence))")
        
        return result
    }
    
    public func processBatch(
        _ inputs: [String],
        context: ProcessingContext? = nil
    ) async -> [ParseResult] {
        
        logger.info("Processing batch of \(inputs.count) inputs")
        
        let enrichedContext = context ?? createDefaultContext()
        let results = await nlpProcessor.processBatch(inputs, context: enrichedContext)
        
        // Update metrics and cache based on batch results
        for (input, result) in zip(inputs, results) {
            updateUserContext(with: input, context: enrichedContext)
            if result.isSuccessful {
                cacheSuccessfulPatterns(from: result)
            }
        }
        
        logger.info("Batch processing completed - \(results.filter { $0.isSuccessful }.count)/\(results.count) successful")
        
        return results
    }
    
    public func addUserCorrection(
        originalText: String,
        correctExtraction: ExtractedMetric,
        incorrectResult: ParseResult? = nil
    ) {
        
        logger.info("Adding user correction for: '\(originalText)'")
        
        nlpProcessor.addUserCorrection(
            originalText: originalText,
            correctExtraction: correctExtraction,
            incorrectResult: incorrectResult
        )
        
        // Update user context with successful pattern
        currentUserContext.addSuccessfulPattern(
            text: originalText,
            metricType: correctExtraction.metricType,
            metricName: correctExtraction.metricName
        )
        
        // Invalidate suggestion cache for similar inputs
        invalidateSuggestionCache(for: originalText)
    }
    
    public func getSuggestions(for text: String) async -> [ProcessingSuggestion] {
        let cacheKey = NSString(string: text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
        
        // Check cache first
        if let cached = suggestionCache.object(forKey: cacheKey),
           !cached.isExpired {
            return cached.suggestions
        }
        
        // Generate new suggestions
        let suggestions = await nlpProcessor.getSuggestions(for: text)
        
        // Cache the suggestions
        let cachedSuggestions = CachedSuggestions(
            suggestions: suggestions,
            timestamp: Date()
        )
        suggestionCache.setObject(cachedSuggestions, forKey: cacheKey)
        
        return suggestions
    }
    
    // MARK: - Additional Public Methods
    
    /// Update user's metric preferences for better context
    public func updateUserMetrics(_ metrics: [String]) {
        currentUserContext.activeMetrics = Set(metrics)
        logger.debug("Updated user metrics: \(metrics.joined(separator: ", "))")
    }
    
    /// Set user's locale preference
    public func setUserLocale(_ locale: Locale) {
        currentUserContext.preferredLocale = locale
        logger.debug("Updated user locale: \(locale.identifier)")
    }
    
    /// Clear user learning data and caches
    public func clearUserData() {
        currentUserContext = UserContext()
        suggestionCache.removeAllObjects()
        logger.info("Cleared user data and caches")
    }
    
    /// Get current performance metrics
    public var currentMetrics: ProcessingMetrics {
        return nlpProcessor.performanceMetrics
    }
    
    /// Clear performance metrics
    public func clearMetrics() {
        nlpProcessor.clearMetrics()
    }
    
    /// Reload NLP configuration and patterns
    public func reloadConfiguration() async {
        await nlpProcessor.reloadConfiguration()
        suggestionCache.removeAllObjects()
        logger.info("NLP configuration reloaded")
    }
    
    /// Check if text is likely to contain extractable data
    public func isLikelyExtractable(_ text: String) async -> Bool {
        let suggestions = await getSuggestions(for: text)
        return !suggestions.isEmpty && suggestions.first?.confidence ?? 0 > 0.4
    }
    
    /// Get quick confidence estimate for text
    public func getConfidenceEstimate(for text: String) async -> Float {
        let suggestions = await getSuggestions(for: text)
        return suggestions.first?.confidence ?? 0.0
    }
    
    // MARK: - Private Methods
    
    private func setupBindings() {
        // Bind processor's published properties to service properties
        nlpProcessor.$isProcessing
            .receive(on: DispatchQueue.main)
            .assign(to: \._isProcessing, on: self)
            .store(in: &cancellables)
        
        nlpProcessor.$processingProgress
            .receive(on: DispatchQueue.main)
            .assign(to: \._processingProgress, on: self)
            .store(in: &cancellables)
        
        nlpProcessor.$performanceMetrics
            .receive(on: DispatchQueue.main)
            .assign(to: \._performanceMetrics, on: self)
            .store(in: &cancellables)
        
        nlpProcessor.$lastError
            .receive(on: DispatchQueue.main)
            .assign(to: \._lastError, on: self)
            .store(in: &cancellables)
    }
    
    private func configureSuggestionCache() {
        suggestionCache.countLimit = 100 // Limit cache size
        suggestionCache.totalCostLimit = 1024 * 1024 // 1MB limit
    }
    
    private func createDefaultContext() -> ProcessingContext {
        return ProcessingContext(
            expectedMetricTypes: Array(currentUserContext.activeMetricTypes),
            locale: currentUserContext.preferredLocale,
            preferredMetricNames: Array(currentUserContext.activeMetrics),
            userPreferredPatterns: currentUserContext.preferredPatterns,
            sessionContext: SessionContext(
                timeOfDay: TimeOfDay.current,
                recentMetrics: currentUserContext.recentlyUsedMetrics,
                userLocation: currentUserContext.currentLocation
            )
        )
    }
    
    private func updateUserContext(with text: String, context: ProcessingContext) {
        // Track recent inputs for context
        currentUserContext.addRecentInput(text)
        
        // Update expected metric types based on context
        for metricType in context.expectedMetricTypes {
            currentUserContext.activeMetricTypes.insert(metricType)
        }
    }
    
    private func cacheSuccessfulPatterns(from result: ParseResult) {
        for metric in result.extractedMetrics {
            if let pattern = metric.matchedPattern {
                currentUserContext.addPreferredPattern(pattern.id)
                currentUserContext.addSuccessfulPattern(
                    text: result.originalText,
                    metricType: metric.metricType,
                    metricName: metric.metricName
                )
            }
        }
    }
    
    private func invalidateSuggestionCache(for text: String) {
        let key = NSString(string: text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
        suggestionCache.removeObject(forKey: key)
        
        // Also remove similar entries
        // Note: NSCache doesn't provide enumeration, so this is a simplified approach
        // A production implementation might use a different caching strategy
    }
}

// MARK: - Supporting Types

/// User context for personalized NLP processing
private struct UserContext {
    var preferredLocale: Locale = Locale.current
    var activeMetrics: Set<String> = []
    var activeMetricTypes: Set<MetricType> = Set(MetricType.allCases)
    var preferredPatterns: [UUID] = []
    var recentlyUsedMetrics: [String] = []
    var recentInputs: [String] = []
    var currentLocation: String?
    var successfulPatterns: [SuccessfulPattern] = []
    
    // Pattern learning
    private let maxRecentInputs = 20
    private let maxSuccessfulPatterns = 50
    
    mutating func addRecentInput(_ input: String) {
        recentInputs.insert(input, at: 0)
        if recentInputs.count > maxRecentInputs {
            recentInputs.removeLast()
        }
    }
    
    mutating func addPreferredPattern(_ patternId: UUID) {
        if !preferredPatterns.contains(patternId) {
            preferredPatterns.append(patternId)
            // Limit the number of preferred patterns
            if preferredPatterns.count > 20 {
                preferredPatterns.removeFirst(5)
            }
        }
    }
    
    mutating func addSuccessfulPattern(text: String, metricType: MetricType, metricName: String) {
        let pattern = SuccessfulPattern(
            text: text,
            metricType: metricType,
            metricName: metricName,
            timestamp: Date()
        )
        
        successfulPatterns.insert(pattern, at: 0)
        if successfulPatterns.count > maxSuccessfulPatterns {
            successfulPatterns.removeLast()
        }
        
        // Update recently used metrics
        if !recentlyUsedMetrics.contains(metricName) {
            recentlyUsedMetrics.insert(metricName, at: 0)
            if recentlyUsedMetrics.count > 10 {
                recentlyUsedMetrics.removeLast()
            }
        }
    }
}

/// Record of a successful pattern match
private struct SuccessfulPattern {
    let text: String
    let metricType: MetricType
    let metricName: String
    let timestamp: Date
}

/// Cached suggestions with expiration
private class CachedSuggestions {
    let suggestions: [ProcessingSuggestion]
    let timestamp: Date
    private let expirationTime: TimeInterval = 300 // 5 minutes
    
    init(suggestions: [ProcessingSuggestion], timestamp: Date) {
        self.suggestions = suggestions
        self.timestamp = timestamp
    }
    
    var isExpired: Bool {
        return Date().timeIntervalSince(timestamp) > expirationTime
    }
}

// MARK: - Mock Implementation for Testing

/// Mock implementation of NLP service for testing
public final class MockNLPService: NLPServiceProtocol {
    
    public var isProcessing: Bool = false
    public var processingProgress: Double = 0.0
    
    private let performanceMetricsSubject = PassthroughSubject<ProcessingMetrics, Never>()
    private let errorSubject = PassthroughSubject<NLPProcessingError?, Never>()
    
    public var performanceMetricsPublisher: AnyPublisher<ProcessingMetrics, Never> {
        return performanceMetricsSubject.eraseToAnyPublisher()
    }
    
    public var errorPublisher: AnyPublisher<NLPProcessingError?, Never> {
        return errorSubject.eraseToAnyPublisher()
    }
    
    // Mock data for testing
    public var mockResults: [String: ParseResult] = [:]
    public var mockSuggestions: [String: [ProcessingSuggestion]] = [:]
    public var shouldSimulateError: Bool = false
    public var simulatedError: NLPProcessingError?
    public var processingDelay: TimeInterval = 0.1
    
    public init() {}
    
    public func processInput(
        _ text: String,
        context: ProcessingContext?
    ) async -> ParseResult {
        
        isProcessing = true
        processingProgress = 0.0
        
        // Simulate processing delay
        try? await Task.sleep(nanoseconds: UInt64(processingDelay * 1_000_000_000))
        
        isProcessing = false
        processingProgress = 1.0
        
        if shouldSimulateError {
            let error = simulatedError ?? .unknownError("Mock error")
            errorSubject.send(error)
            return createMockErrorResult(text: text, error: error)
        }
        
        // Return mock result or create a default successful one
        return mockResults[text] ?? createMockSuccessResult(text: text)
    }
    
    public func processBatch(
        _ inputs: [String],
        context: ProcessingContext?
    ) async -> [ParseResult] {
        var results: [ParseResult] = []
        
        for input in inputs {
            let result = await processInput(input, context: context)
            results.append(result)
        }
        
        return results
    }
    
    public func addUserCorrection(
        originalText: String,
        correctExtraction: ExtractedMetric,
        incorrectResult: ParseResult?
    ) {
        // Mock implementation - just store for verification in tests
    }
    
    public func getSuggestions(for text: String) async -> [ProcessingSuggestion] {
        // Simulate processing delay
        try? await Task.sleep(nanoseconds: UInt64(processingDelay * 1_000_000_000))
        
        return mockSuggestions[text] ?? createMockSuggestions(for: text)
    }
    
    // Helper methods for testing
    public func setMockResult(_ result: ParseResult, for text: String) {
        mockResults[text] = result
    }
    
    public func setMockSuggestions(_ suggestions: [ProcessingSuggestion], for text: String) {
        mockSuggestions[text] = suggestions
    }
    
    private func createMockSuccessResult(text: String) -> ParseResult {
        let metric = ExtractedMetric(
            metricName: "Mock Metric",
            metricType: .numeric,
            value: 5.0,
            confidence: 0.8,
            matchedText: text,
            textRange: NSRange(location: 0, length: text.count)
        )
        
        return ParseResult(
            originalText: text,
            processedText: text.lowercased(),
            confidence: 0.8,
            isSuccessful: true,
            extractedMetrics: [metric],
            processingDuration: processingDelay
        )
    }
    
    private func createMockErrorResult(text: String, error: NLPProcessingError) -> ParseResult {
        return ParseResult(
            originalText: text,
            processedText: text,
            confidence: 0.0,
            isSuccessful: false,
            extractedMetrics: [],
            errors: [ParseError(message: error.localizedDescription, type: .noPatternMatch, severity: .high)],
            processingDuration: processingDelay
        )
    }
    
    private func createMockSuggestions(for text: String) -> [ProcessingSuggestion] {
        let pattern = VoicePattern(
            name: "Mock Pattern",
            regex: ".*",
            metricType: .numeric,
            examples: [text]
        )
        
        let suggestion = ProcessingSuggestion(
            metricType: .numeric,
            confidence: 0.7,
            description: "Mock suggestion for numeric value",
            pattern: pattern
        )
        
        return [suggestion]
    }
}