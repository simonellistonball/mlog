//
//  NLPProcessor.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine

/// Main engine for natural language processing of voice input
/// Orchestrates text preprocessing, pattern matching, and value parsing
@MainActor
public final class NLPProcessor: ObservableObject {
    
    // MARK: - Configuration
    
    /// Configuration for the NLP processor
    public struct Configuration {
        /// Text preprocessing configuration
        public let preprocessingConfig: TextPreprocessor.Configuration
        
        /// Pattern matching configuration
        public let patternMatchingConfig: PatternMatcher.Configuration
        
        /// Numeric value parsing configuration
        public let numericParsingConfig: NumericValueParser.Configuration
        
        /// Scale value parsing configuration
        public let scaleParsingConfig: ScaleValueParser.Configuration
        
        /// Boolean parsing configuration
        public let booleanParsingConfig: BooleanParser.Configuration
        
        /// Time expression parsing configuration
        public let timeExpressionConfig: TimeExpressionParser.Configuration
        
        /// Duration parsing configuration
        public let durationParsingConfig: DurationParser.Configuration
        
        /// Maximum processing time per input (seconds)
        public let maxProcessingTime: TimeInterval
        
        /// Minimum confidence threshold for accepting results
        public let minimumConfidenceThreshold: Float
        
        /// Whether to enable performance metrics collection
        public let enablePerformanceMetrics: Bool
        
        /// Whether to enable adaptive learning from user corrections
        public let enableAdaptiveLearning: Bool
        
        /// Default metric types to consider
        public let defaultMetricTypes: [MetricType]
        
        public init(
            preprocessingConfig: TextPreprocessor.Configuration = .default,
            patternMatchingConfig: PatternMatcher.Configuration = .default,
            numericParsingConfig: NumericValueParser.Configuration = .default,
            scaleParsingConfig: ScaleValueParser.Configuration = .default,
            booleanParsingConfig: BooleanParser.Configuration = .default,
            timeExpressionConfig: TimeExpressionParser.Configuration = .default,
            durationParsingConfig: DurationParser.Configuration = .default,
            maxProcessingTime: TimeInterval = 5.0,
            minimumConfidenceThreshold: Float = 0.3,
            enablePerformanceMetrics: Bool = true,
            enableAdaptiveLearning: Bool = true,
            defaultMetricTypes: [MetricType] = MetricType.allCases
        ) {
            self.preprocessingConfig = preprocessingConfig
            self.patternMatchingConfig = patternMatchingConfig
            self.numericParsingConfig = numericParsingConfig
            self.scaleParsingConfig = scaleParsingConfig
            self.booleanParsingConfig = booleanParsingConfig
            self.timeExpressionConfig = timeExpressionConfig
            self.durationParsingConfig = durationParsingConfig
            self.maxProcessingTime = maxProcessingTime
            self.minimumConfidenceThreshold = minimumConfidenceThreshold
            self.enablePerformanceMetrics = enablePerformanceMetrics
            self.enableAdaptiveLearning = enableAdaptiveLearning
            self.defaultMetricTypes = defaultMetricTypes
        }
        
        public static let `default` = Configuration()
        
        public static let fast = Configuration(
            patternMatchingConfig: .fast,
            maxProcessingTime: 2.0,
            minimumConfidenceThreshold: 0.5
        )
        
        public static let thorough = Configuration(
            patternMatchingConfig: .thorough,
            maxProcessingTime: 10.0,
            minimumConfidenceThreshold: 0.1
        )
    }
    
    // MARK: - Published Properties
    
    /// Whether the processor is currently processing input
    @Published public private(set) var isProcessing: Bool = false
    
    /// Current processing progress (0.0 to 1.0)
    @Published public private(set) var processingProgress: Double = 0.0
    
    /// Last processing result
    @Published public private(set) var lastResult: ParseResult?
    
    /// Performance metrics
    @Published public private(set) var performanceMetrics: ProcessingMetrics = ProcessingMetrics()
    
    /// Processing errors
    @Published public private(set) var lastError: NLPProcessingError?
    
    // MARK: - Private Properties
    
    private let configuration: Configuration
    private let logger: Logger
    
    // Processing components
    private let textPreprocessor: TextPreprocessor
    private let patternMatcher: PatternMatcher
    private let numericParser: NumericValueParser
    private let scaleParser: ScaleValueParser
    private let booleanParser: BooleanParser
    private let timeExpressionParser: TimeExpressionParser
    private let durationParser: DurationParser
    
    // Available patterns
    private var availablePatterns: [VoicePattern] = []
    
    // User feedback and learning
    private var userCorrections: [UserCorrection] = []
    private var adaptivePatterns: [VoicePattern] = []
    
    // Processing queue
    private let processingQueue = DispatchQueue(label: "com.mlog.nlp.processing", qos: .userInitiated)
    
    // MARK: - Initialization
    
    public init(
        configuration: Configuration = .default,
        logger: Logger = Logger.shared
    ) {
        self.configuration = configuration
        self.logger = logger
        
        // Initialize processing components
        self.textPreprocessor = TextPreprocessor(configuration: configuration.preprocessingConfig)
        self.patternMatcher = PatternMatcher(configuration: configuration.patternMatchingConfig, logger: logger)
        self.numericParser = NumericValueParser(configuration: configuration.numericParsingConfig)
        self.scaleParser = ScaleValueParser(configuration: configuration.scaleParsingConfig)
        self.booleanParser = BooleanParser(configuration: configuration.booleanParsingConfig)
        self.timeExpressionParser = TimeExpressionParser(configuration: configuration.timeExpressionConfig)
        self.durationParser = DurationParser(configuration: configuration.durationParsingConfig)
        
        // Load default patterns
        loadDefaultPatterns()
        
        logger.info("NLP Processor initialized with \(availablePatterns.count) patterns")
    }
    
    // MARK: - Public Methods
    
    /// Process natural language input and extract structured data
    public func processInput(
        _ text: String,
        context: ProcessingContext? = nil
    ) async -> ParseResult {
        let startTime = CFAbsoluteTimeGetCurrent()
        
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return createEmptyResult(
                originalText: text,
                error: .emptyInput,
                processingTime: CFAbsoluteTimeGetCurrent() - startTime
            )
        }
        
        await MainActor.run {
            isProcessing = true
            processingProgress = 0.0
            lastError = nil
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
                processingProgress = 1.0
            }
        }
        
        do {
            let result = try await performProcessing(text, context: context, startTime: startTime)
            
            await MainActor.run {
                lastResult = result
                updatePerformanceMetrics(result)
            }
            
            return result
        } catch {
            let processingError = error as? NLPProcessingError ?? .unknownError(error.localizedDescription)
            
            await MainActor.run {
                lastError = processingError
            }
            
            return createErrorResult(
                originalText: text,
                error: processingError,
                processingTime: CFAbsoluteTimeGetCurrent() - startTime
            )
        }
    }
    
    /// Process multiple inputs in batch
    public func processBatch(
        _ inputs: [String],
        context: ProcessingContext? = nil
    ) async -> [ParseResult] {
        var results: [ParseResult] = []
        
        for (index, input) in inputs.enumerated() {
            let result = await processInput(input, context: context)
            results.append(result)
            
            await MainActor.run {
                processingProgress = Double(index + 1) / Double(inputs.count)
            }
        }
        
        return results
    }
    
    /// Add user correction to improve future processing
    public func addUserCorrection(
        originalText: String,
        correctExtraction: ExtractedMetric,
        incorrectResult: ParseResult?
    ) {
        guard configuration.enableAdaptiveLearning else { return }
        
        let correction = UserCorrection(
            id: UUID(),
            originalText: originalText,
            correctExtraction: correctExtraction,
            incorrectResult: incorrectResult,
            timestamp: Date()
        )
        
        userCorrections.append(correction)
        
        // Learn from correction
        learnFromCorrection(correction)
        
        logger.info("Added user correction for text: '\(originalText)'")
    }
    
    /// Get processing suggestions for text
    public func getSuggestions(for text: String) async -> [ProcessingSuggestion] {
        let preprocessed = textPreprocessor.process(text)
        var suggestions: [ProcessingSuggestion] = []
        
        // Quick pattern matching to identify potential metrics
        let matchingResult = await patternMatcher.matchPatterns(
            in: preprocessed.processedText,
            using: availablePatterns
        )
        
        for match in matchingResult.matches.prefix(5) { // Top 5 suggestions
            let suggestion = ProcessingSuggestion(
                metricType: match.pattern.metricType,
                confidence: match.confidence,
                description: "Detected \(match.pattern.metricType.displayName): \(match.matchedText)",
                pattern: match.pattern
            )
            suggestions.append(suggestion)
        }
        
        return suggestions.sorted { $0.confidence > $1.confidence }
    }
    
    /// Reload patterns and configurations
    public func reloadConfiguration() async {
        await patternMatcher.clearPatternCache()
        loadDefaultPatterns()
        
        if configuration.enableAdaptiveLearning {
            loadAdaptivePatterns()
        }
        
        logger.info("NLP Processor configuration reloaded with \(availablePatterns.count) patterns")
    }
    
    /// Clear performance metrics
    public func clearMetrics() {
        performanceMetrics = ProcessingMetrics()
        logger.debug("Performance metrics cleared")
    }
    
    // MARK: - Private Processing Methods
    
    private func performProcessing(
        _ text: String,
        context: ProcessingContext?,
        startTime: CFAbsoluteTime
    ) async throws -> ParseResult {
        
        // Step 1: Preprocessing (10% progress)
        await updateProgress(0.1)
        let preprocessingResult = textPreprocessor.process(text)
        
        // Step 2: Pattern Matching (30% progress)
        await updateProgress(0.3)
        let patterns = selectPatterns(for: context)
        let matchingContext = createMatchingContext(from: context)
        let matchingResult = await patternMatcher.matchPatterns(
            in: preprocessingResult.processedText,
            using: patterns,
            context: matchingContext
        )
        
        // Step 3: Value Extraction (70% progress)
        await updateProgress(0.7)
        let extractedMetrics = await extractMetrics(from: matchingResult, originalText: text)
        
        // Step 4: Time Expression Processing (85% progress)
        await updateProgress(0.85)
        let timeExpressions = await extractTimeExpressions(from: preprocessingResult.processedText)
        
        // Step 5: Result Assembly (95% progress)
        await updateProgress(0.95)
        let result = assembleResult(
            originalText: text,
            preprocessingResult: preprocessingResult,
            matchingResult: matchingResult,
            extractedMetrics: extractedMetrics,
            timeExpressions: timeExpressions,
            processingTime: CFAbsoluteTimeGetCurrent() - startTime
        )
        
        return result
    }
    
    private func extractMetrics(from matchingResult: PatternMatchingResult, originalText: String) async -> [ExtractedMetric] {
        var metrics: [ExtractedMetric] = []
        
        for match in matchingResult.matches {
            do {
                let metric = try await extractMetricFromMatch(match, originalText: originalText)
                if metric.confidence >= configuration.minimumConfidenceThreshold {
                    metrics.append(metric)
                }
            } catch {
                logger.warning("Failed to extract metric from match: \(error)")
            }
        }
        
        return metrics
    }
    
    private func extractMetricFromMatch(_ match: PatternMatch, originalText: String) async throws -> ExtractedMetric {
        let metricType = match.pattern.metricType
        var extractedValue: Any
        var confidence = match.confidence
        var unit: String?
        
        switch metricType {
        case .numeric:
            let numericResult = extractNumericValue(from: match)
            extractedValue = numericResult.value
            confidence *= numericResult.confidence
            unit = numericResult.unit
            
        case .scale:
            let scaleResult = extractScaleValue(from: match)
            extractedValue = scaleResult.value
            confidence *= scaleResult.confidence
            
        case .boolean:
            let booleanResult = extractBooleanValue(from: match)
            extractedValue = booleanResult.value
            confidence *= booleanResult.confidence
            
        case .duration:
            let durationResult = extractDurationValue(from: match)
            extractedValue = durationResult.value
            confidence *= durationResult.confidence
            unit = durationResult.unit
            
        case .text:
            extractedValue = match.matchedText
            
        case .photo:
            // Photo extraction would be handled differently
            extractedValue = match.matchedText
        }
        
        return ExtractedMetric(
            metricName: inferMetricName(from: match),
            metricType: metricType,
            value: extractedValue,
            confidence: confidence,
            matchedPattern: match.pattern,
            matchedText: match.matchedText,
            textRange: match.matchRange,
            unit: unit,
            qualifiers: extractQualifiers(from: match)
        )
    }
    
    private func extractNumericValue(from match: PatternMatch) -> (value: Double, confidence: Float, unit: String?) {
        // Extract numeric value from captured groups
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .numericValue, let capturedText = match.capturedGroups[groupNumber] {
                let result = numericParser.parseValue(from: capturedText)
                if let value = result.parsedValue {
                    return (value, result.confidence, extractUnit(from: match))
                }
            }
        }
        
        // Fallback: parse the entire matched text
        let result = numericParser.parseValue(from: match.matchedText)
        return (result.parsedValue ?? 0.0, result.confidence, extractUnit(from: match))
    }
    
    private func extractScaleValue(from match: PatternMatch) -> (value: Int, confidence: Float) {
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .scaleValue, let capturedText = match.capturedGroups[groupNumber] {
                let result = scaleParser.parseValue(from: capturedText)
                if let value = result.parsedValue {
                    return (value, result.confidence)
                }
            }
        }
        
        let result = scaleParser.parseValue(from: match.matchedText)
        return (result.parsedValue ?? 1, result.confidence)
    }
    
    private func extractBooleanValue(from match: PatternMatch) -> (value: Bool, confidence: Float) {
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .booleanValue, let capturedText = match.capturedGroups[groupNumber] {
                let result = booleanParser.parseValue(from: capturedText)
                if let value = result.parsedValue {
                    return (value, result.confidence)
                }
            }
        }
        
        let result = booleanParser.parseValue(from: match.matchedText)
        return (result.parsedValue ?? false, result.confidence)
    }
    
    private func extractDurationValue(from match: PatternMatch) -> (value: TimeInterval, confidence: Float, unit: String?) {
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .duration, let capturedText = match.capturedGroups[groupNumber] {
                let result = durationParser.parseDuration(from: capturedText)
                if let value = result.parsedDuration {
                    return (value, result.confidence, result.durationUnit.displayName)
                }
            }
        }
        
        let result = durationParser.parseDuration(from: match.matchedText)
        return (result.parsedDuration ?? 0.0, result.confidence, result.durationUnit.displayName)
    }
    
    private func extractTimeExpressions(from text: String) async -> [TimeExpression] {
        let results = timeExpressionParser.parseExpressions(from: text)
        return results.compactMap { $0.timeExpression }
    }
    
    private func inferMetricName(from match: PatternMatch) -> String {
        // Try to extract metric name from captured groups
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .metricName, let capturedText = match.capturedGroups[groupNumber] {
                return capturedText.capitalized
            }
        }
        
        // Fallback to pattern name
        return match.pattern.name
    }
    
    private func extractUnit(from match: PatternMatch) -> String? {
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .unit, let capturedText = match.capturedGroups[groupNumber] {
                return capturedText
            }
        }
        return nil
    }
    
    private func extractQualifiers(from match: PatternMatch) -> [String] {
        var qualifiers: [String] = []
        
        for (groupNumber, groupType) in match.pattern.captureGroups {
            if groupType == .qualifier, let capturedText = match.capturedGroups[groupNumber] {
                qualifiers.append(capturedText)
            }
        }
        
        return qualifiers
    }
    
    // MARK: - Pattern Management
    
    private func loadDefaultPatterns() {
        availablePatterns = VoicePattern.defaultPatterns
        
        // Precompile patterns for better performance
        Task {
            await patternMatcher.precompilePatterns(availablePatterns)
        }
    }
    
    private func loadAdaptivePatterns() {
        // Load patterns learned from user corrections
        // This would typically load from persistent storage
        availablePatterns.append(contentsOf: adaptivePatterns)
    }
    
    private func selectPatterns(for context: ProcessingContext?) -> [VoicePattern] {
        guard let context = context else {
            return availablePatterns
        }
        
        // Filter patterns based on context
        var patterns = availablePatterns
        
        if !context.expectedMetricTypes.isEmpty {
            patterns = patterns.filter { context.expectedMetricTypes.contains($0.metricType) }
        }
        
        if let preferredPatterns = context.userPreferredPatterns {
            // Prioritize user-preferred patterns
            let preferred = patterns.filter { preferredPatterns.contains($0.id) }
            let others = patterns.filter { !preferredPatterns.contains($0.id) }
            patterns = preferred + others
        }
        
        return patterns
    }
    
    private func createMatchingContext(from context: ProcessingContext?) -> MatchingContext? {
        guard let context = context else { return nil }
        
        return MatchingContext(
            expectedMetricTypes: context.expectedMetricTypes,
            preferredLocale: context.locale,
            preferredMetricNames: context.preferredMetricNames,
            userPreferredPatterns: context.userPreferredPatterns,
            timeContext: TimeOfDay.current
        )
    }
    
    // MARK: - Learning and Adaptation
    
    private func learnFromCorrection(_ correction: UserCorrection) {
        // This is a simplified learning mechanism
        // A full implementation would use more sophisticated ML techniques
        
        let adaptivePattern = createAdaptivePattern(from: correction)
        adaptivePatterns.append(adaptivePattern)
        
        // Limit the number of adaptive patterns
        if adaptivePatterns.count > 100 {
            adaptivePatterns.removeFirst(10) // Remove oldest patterns
        }
        
        logger.debug("Created adaptive pattern from user correction")
    }
    
    private func createAdaptivePattern(from correction: UserCorrection) -> VoicePattern {
        // Create a simple pattern based on the correction
        let escapedText = NSRegularExpression.escapedPattern(for: correction.originalText.lowercased())
        
        return VoicePattern(
            name: "User Adaptive Pattern",
            regex: escapedText,
            metricType: correction.correctExtraction.metricType,
            priority: 60, // Medium priority
            captureGroups: [:],
            examples: [correction.originalText],
            isCustomizable: true
        )
    }
    
    // MARK: - Result Assembly
    
    private func assembleResult(
        originalText: String,
        preprocessingResult: ProcessingResult,
        matchingResult: PatternMatchingResult,
        extractedMetrics: [ExtractedMetric],
        timeExpressions: [TimeExpression],
        processingTime: TimeInterval
    ) -> ParseResult {
        
        let confidence = calculateOverallConfidence(extractedMetrics)
        let isSuccessful = !extractedMetrics.isEmpty && confidence >= configuration.minimumConfidenceThreshold
        
        let ambiguities = detectAmbiguities(in: extractedMetrics, matchingResult: matchingResult)
        let errors = collectErrors(from: matchingResult, preprocessingResult: preprocessingResult)
        
        let metadata = ParseMetadata(
            processorVersion: "1.0.0",
            patternsEvaluated: matchingResult.patternsEvaluated,
            preprocessingSteps: preprocessingResult.appliedSteps,
            performanceMetrics: [
                "processing_time": processingTime,
                "patterns_evaluated": Double(matchingResult.patternsEvaluated),
                "matches_found": Double(matchingResult.matches.count)
            ],
            locale: configuration.preprocessingConfig.locale,
            usedFallback: false
        )
        
        return ParseResult(
            originalText: originalText,
            processedText: preprocessingResult.processedText,
            confidence: confidence,
            isSuccessful: isSuccessful,
            extractedMetrics: extractedMetrics,
            timeExpressions: timeExpressions,
            ambiguities: ambiguities,
            errors: errors,
            processingDuration: processingTime,
            metadata: metadata
        )
    }
    
    private func calculateOverallConfidence(_ metrics: [ExtractedMetric]) -> Float {
        guard !metrics.isEmpty else { return 0.0 }
        
        let totalConfidence = metrics.reduce(0.0) { $0 + $1.confidence }
        return totalConfidence / Float(metrics.count)
    }
    
    private func detectAmbiguities(in metrics: [ExtractedMetric], matchingResult: PatternMatchingResult) -> [ParseAmbiguity] {
        var ambiguities: [ParseAmbiguity] = []
        
        // Check for overlapping matches with different interpretations
        let overlappingMetrics = findOverlappingMetrics(metrics)
        for group in overlappingMetrics {
            if group.count > 1 {
                let interpretations = group.map { "\($0.metricType.displayName): \($0.displayValue)" }
                let ambiguity = ParseAmbiguity(
                    description: "Multiple interpretations for same text region",
                    type: .multipleMetrics,
                    possibleInterpretations: interpretations,
                    resolutionConfidence: group.first?.confidence ?? 0.5,
                    chosenInterpretation: interpretations.first
                )
                ambiguities.append(ambiguity)
            }
        }
        
        return ambiguities
    }
    
    private func collectErrors(from matchingResult: PatternMatchingResult, preprocessingResult: ProcessingResult) -> [ParseError] {
        var errors: [ParseError] = []
        
        // Add preprocessing warnings as low-severity errors
        for warning in preprocessingResult.warnings {
            let error = ParseError(
                message: warning,
                type: .preprocessing,
                severity: .low
            )
            errors.append(error)
        }
        
        return errors
    }
    
    // MARK: - Helper Methods
    
    private func findOverlappingMetrics(_ metrics: [ExtractedMetric]) -> [[ExtractedMetric]] {
        var groups: [[ExtractedMetric]] = []
        
        for metric in metrics {
            let overlapping = metrics.filter { other in
                other.id != metric.id &&
                NSIntersectionRange(metric.textRange, other.textRange).length > 0
            }
            
            if !overlapping.isEmpty {
                groups.append([metric] + overlapping)
            }
        }
        
        return groups
    }
    
    private func updateProgress(_ progress: Double) async {
        await MainActor.run {
            processingProgress = progress
        }
    }
    
    private func updatePerformanceMetrics(_ result: ParseResult) {
        guard configuration.enablePerformanceMetrics else { return }
        
        performanceMetrics.totalProcessingTime += result.processingDuration
        performanceMetrics.totalProcessedInputs += 1
        performanceMetrics.totalExtractedMetrics += result.extractedMetrics.count
        performanceMetrics.averageProcessingTime = performanceMetrics.totalProcessingTime / Double(performanceMetrics.totalProcessedInputs)
        performanceMetrics.averageConfidence = (performanceMetrics.averageConfidence + result.confidence) / 2.0
        
        if result.isSuccessful {
            performanceMetrics.successfulExtractions += 1
        }
        
        performanceMetrics.successRate = Double(performanceMetrics.successfulExtractions) / Double(performanceMetrics.totalProcessedInputs)
    }
    
    private func createEmptyResult(originalText: String, error: NLPProcessingError, processingTime: TimeInterval) -> ParseResult {
        return ParseResult(
            originalText: originalText,
            processedText: "",
            confidence: 0.0,
            isSuccessful: false,
            extractedMetrics: [],
            timeExpressions: [],
            ambiguities: [],
            errors: [ParseError(message: error.localizedDescription, type: .noPatternMatch, severity: .high)],
            processingDuration: processingTime,
            metadata: ParseMetadata()
        )
    }
    
    private func createErrorResult(originalText: String, error: NLPProcessingError, processingTime: TimeInterval) -> ParseResult {
        return ParseResult(
            originalText: originalText,
            processedText: "",
            confidence: 0.0,
            isSuccessful: false,
            extractedMetrics: [],
            timeExpressions: [],
            ambiguities: [],
            errors: [ParseError(message: error.localizedDescription, type: .noPatternMatch, severity: .critical)],
            processingDuration: processingTime,
            metadata: ParseMetadata()
        )
    }
}

// MARK: - Supporting Types

/// Context for processing natural language input
public struct ProcessingContext {
    /// Expected metric types to prioritize
    public let expectedMetricTypes: [MetricType]
    
    /// Locale for processing
    public let locale: Locale?
    
    /// Preferred metric names from user's active metrics
    public let preferredMetricNames: [String]?
    
    /// User's historically preferred patterns
    public let userPreferredPatterns: [UUID]?
    
    /// Current session context
    public let sessionContext: SessionContext?
    
    public init(
        expectedMetricTypes: [MetricType] = MetricType.allCases,
        locale: Locale? = nil,
        preferredMetricNames: [String]? = nil,
        userPreferredPatterns: [UUID]? = nil,
        sessionContext: SessionContext? = nil
    ) {
        self.expectedMetricTypes = expectedMetricTypes
        self.locale = locale
        self.preferredMetricNames = preferredMetricNames
        self.userPreferredPatterns = userPreferredPatterns
        self.sessionContext = sessionContext
    }
}

/// Session context information
public struct SessionContext {
    public let timeOfDay: TimeOfDay
    public let recentMetrics: [String]
    public let userLocation: String?
    
    public init(
        timeOfDay: TimeOfDay = TimeOfDay.current,
        recentMetrics: [String] = [],
        userLocation: String? = nil
    ) {
        self.timeOfDay = timeOfDay
        self.recentMetrics = recentMetrics
        self.userLocation = userLocation
    }
}

/// User correction for learning
public struct UserCorrection {
    public let id: UUID
    public let originalText: String
    public let correctExtraction: ExtractedMetric
    public let incorrectResult: ParseResult?
    public let timestamp: Date
}

/// Processing suggestion
public struct ProcessingSuggestion {
    public let metricType: MetricType
    public let confidence: Float
    public let description: String
    public let pattern: VoicePattern
}

/// Performance metrics for the NLP processor
public struct ProcessingMetrics {
    public var totalProcessingTime: TimeInterval = 0.0
    public var totalProcessedInputs: Int = 0
    public var totalExtractedMetrics: Int = 0
    public var successfulExtractions: Int = 0
    public var averageProcessingTime: TimeInterval = 0.0
    public var averageConfidence: Float = 0.0
    public var successRate: Double = 0.0
    
    /// Reset all metrics
    public mutating func reset() {
        totalProcessingTime = 0.0
        totalProcessedInputs = 0
        totalExtractedMetrics = 0
        successfulExtractions = 0
        averageProcessingTime = 0.0
        averageConfidence = 0.0
        successRate = 0.0
    }
}

/// NLP processing errors
public enum NLPProcessingError: LocalizedError {
    case emptyInput
    case processingTimeout
    case patternMatchingFailed(String)
    case valueExtractionFailed(String)
    case unknownError(String)
    
    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            return "Input text is empty"
        case .processingTimeout:
            return "Processing timed out"
        case .patternMatchingFailed(let message):
            return "Pattern matching failed: \(message)"
        case .valueExtractionFailed(let message):
            return "Value extraction failed: \(message)"
        case .unknownError(let message):
            return "Unknown error: \(message)"
        }
    }
}