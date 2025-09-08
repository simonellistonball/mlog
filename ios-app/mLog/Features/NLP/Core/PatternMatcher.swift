//
//  PatternMatcher.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine

/// Core component responsible for matching voice patterns against processed text
public final class PatternMatcher {
    
    // MARK: - Configuration
    
    /// Configuration for pattern matching behavior
    public struct Configuration {
        /// Maximum number of patterns to evaluate per input
        public let maxPatternsToEvaluate: Int
        
        /// Minimum confidence threshold for considering a match valid
        public let minimumConfidenceThreshold: Float
        
        /// Whether to sort patterns by priority before matching
        public let sortPatternsByPriority: Bool
        
        /// Whether to stop at the first high-confidence match
        public let stopAtFirstHighConfidenceMatch: Bool
        
        /// High confidence threshold for early stopping
        public let highConfidenceThreshold: Float
        
        /// Maximum processing time per input (seconds)
        public let maxProcessingTime: TimeInterval
        
        /// Whether to enable pattern caching for performance
        public let enablePatternCaching: Bool
        
        /// Locale for pattern matching
        public let locale: Locale
        
        public init(
            maxPatternsToEvaluate: Int = 100,
            minimumConfidenceThreshold: Float = 0.1,
            sortPatternsByPriority: Bool = true,
            stopAtFirstHighConfidenceMatch: Bool = false,
            highConfidenceThreshold: Float = 0.9,
            maxProcessingTime: TimeInterval = 2.0,
            enablePatternCaching: Bool = true,
            locale: Locale = Locale.current
        ) {
            self.maxPatternsToEvaluate = maxPatternsToEvaluate
            self.minimumConfidenceThreshold = minimumConfidenceThreshold
            self.sortPatternsByPriority = sortPatternsByPriority
            self.stopAtFirstHighConfidenceMatch = stopAtFirstHighConfidenceMatch
            self.highConfidenceThreshold = highConfidenceThreshold
            self.maxProcessingTime = maxProcessingTime
            self.enablePatternCaching = enablePatternCaching
            self.locale = locale
        }
        
        public static let `default` = Configuration()
        
        public static let fast = Configuration(
            maxPatternsToEvaluate: 50,
            minimumConfidenceThreshold: 0.3,
            stopAtFirstHighConfidenceMatch: true,
            maxProcessingTime: 1.0
        )
        
        public static let thorough = Configuration(
            maxPatternsToEvaluate: 200,
            minimumConfidenceThreshold: 0.05,
            stopAtFirstHighConfidenceMatch: false,
            maxProcessingTime: 5.0
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    private let logger: Logger
    
    // Pattern caching
    private var compiledPatterns: [UUID: NSRegularExpression] = [:]
    private let patternQueue = DispatchQueue(label: "com.mlog.nlp.pattern-matcher", qos: .userInitiated)
    
    // Performance tracking
    private var performanceMetrics: PatternMatchingMetrics = PatternMatchingMetrics()
    
    // MARK: - Initialization
    
    public init(
        configuration: Configuration = .default,
        logger: Logger = Logger.shared
    ) {
        self.configuration = configuration
        self.logger = logger
    }
    
    // MARK: - Public Methods
    
    /// Match patterns against input text
    public func matchPatterns(
        in text: String,
        using patterns: [VoicePattern],
        context: MatchingContext? = nil
    ) async -> PatternMatchingResult {
        let startTime = CFAbsoluteTimeGetCurrent()
        logger.debug("Starting pattern matching for text: '\(text.prefix(50))...'")
        
        // Validate input
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return PatternMatchingResult(
                originalText: text,
                matches: [],
                processingTime: CFAbsoluteTimeGetCurrent() - startTime,
                patternsEvaluated: 0,
                metadata: createMetadata(startTime: startTime)
            )
        }
        
        // Prepare patterns for matching
        let sortedPatterns = preparePatternsForMatching(patterns, context: context)
        let maxPatterns = min(sortedPatterns.count, configuration.maxPatternsToEvaluate)
        
        var allMatches: [PatternMatch] = []
        var patternsEvaluated = 0
        
        // Process patterns
        for pattern in sortedPatterns.prefix(maxPatterns) {
            // Check timeout
            let elapsed = CFAbsoluteTimeGetCurrent() - startTime
            if elapsed > configuration.maxProcessingTime {
                logger.warning("Pattern matching timed out after \(elapsed)s")
                break
            }
            
            // Attempt to match pattern
            do {
                let matches = try await matchPattern(pattern, against: text, context: context)
                allMatches.append(contentsOf: matches)
                patternsEvaluated += 1
                
                // Check for early stopping
                if configuration.stopAtFirstHighConfidenceMatch {
                    let highConfidenceMatch = matches.first { $0.confidence >= configuration.highConfidenceThreshold }
                    if highConfidenceMatch != nil {
                        logger.debug("Stopping early due to high confidence match")
                        break
                    }
                }
            } catch {
                logger.error("Failed to match pattern '\(pattern.name)': \(error)")
            }
        }
        
        // Filter and rank matches
        let filteredMatches = filterAndRankMatches(allMatches)
        
        let processingTime = CFAbsoluteTimeGetCurrent() - startTime
        
        // Update performance metrics
        updatePerformanceMetrics(
            processingTime: processingTime,
            patternsEvaluated: patternsEvaluated,
            matchesFound: filteredMatches.count
        )
        
        logger.info("Pattern matching completed: \(filteredMatches.count) matches found in \(String(format: "%.3f", processingTime))s")
        
        return PatternMatchingResult(
            originalText: text,
            matches: filteredMatches,
            processingTime: processingTime,
            patternsEvaluated: patternsEvaluated,
            metadata: createMetadata(startTime: startTime, patternsEvaluated: patternsEvaluated)
        )
    }
    
    /// Get the best match from a set of patterns
    public func getBestMatch(
        in text: String,
        using patterns: [VoicePattern],
        context: MatchingContext? = nil
    ) async -> PatternMatch? {
        let result = await matchPatterns(in: text, using: patterns, context: context)
        return result.bestMatch
    }
    
    /// Precompile patterns for better performance
    public func precompilePatterns(_ patterns: [VoicePattern]) async {
        await withTaskGroup(of: Void.self) { group in
            for pattern in patterns {
                group.addTask {
                    await self.compilePattern(pattern)
                }
            }
        }
        logger.info("Precompiled \(patterns.count) patterns")
    }
    
    /// Clear pattern cache
    public func clearPatternCache() {
        patternQueue.async(flags: .barrier) {
            self.compiledPatterns.removeAll()
        }
        logger.debug("Pattern cache cleared")
    }
    
    // MARK: - Private Methods
    
    private func preparePatternsForMatching(
        _ patterns: [VoicePattern],
        context: MatchingContext?
    ) -> [VoicePattern] {
        var filteredPatterns = patterns
        
        // Filter by locale if specified
        if let contextLocale = context?.preferredLocale {
            filteredPatterns = filteredPatterns.filter { $0.locale.identifier == contextLocale.identifier }
        }
        
        // Filter by metric type if specified
        if let contextMetricTypes = context?.expectedMetricTypes, !contextMetricTypes.isEmpty {
            filteredPatterns = filteredPatterns.filter { contextMetricTypes.contains($0.metricType) }
        }
        
        // Sort by priority if enabled
        if configuration.sortPatternsByPriority {
            filteredPatterns.sort { $0.priority > $1.priority }
        }
        
        return filteredPatterns
    }
    
    private func matchPattern(
        _ pattern: VoicePattern,
        against text: String,
        context: MatchingContext?
    ) async throws -> [PatternMatch] {
        
        // Get compiled regex
        let regex = try await getCompiledPattern(pattern)
        let nsText = text as NSString
        let searchRange = NSRange(location: 0, length: nsText.length)
        
        var matches: [PatternMatch] = []
        
        // Find all matches
        let regexMatches = regex.matches(in: text, options: [], range: searchRange)
        
        for regexMatch in regexMatches {
            // Extract captured groups
            let capturedGroups = extractCaptureGroups(from: regexMatch, in: text, pattern: pattern)
            
            // Calculate confidence
            let confidence = calculateMatchConfidence(
                match: regexMatch,
                pattern: pattern,
                text: text,
                capturedGroups: capturedGroups,
                context: context
            )
            
            // Skip low-confidence matches
            guard confidence >= configuration.minimumConfidenceThreshold else {
                continue
            }
            
            // Get matched text
            let matchedText = nsText.substring(with: regexMatch.range)
            
            let patternMatch = PatternMatch(
                pattern: pattern,
                confidence: confidence,
                capturedGroups: capturedGroups,
                matchedText: matchedText,
                matchRange: regexMatch.range
            )
            
            matches.append(patternMatch)
        }
        
        return matches
    }
    
    private func getCompiledPattern(_ pattern: VoicePattern) async throws -> NSRegularExpression {
        return try await withCheckedThrowingContinuation { continuation in
            patternQueue.async {
                if self.configuration.enablePatternCaching,
                   let cachedRegex = self.compiledPatterns[pattern.id] {
                    continuation.resume(returning: cachedRegex)
                    return
                }
                
                do {
                    let regex = try NSRegularExpression(
                        pattern: pattern.regex,
                        options: [.caseInsensitive, .anchorsMatchLines]
                    )
                    
                    if self.configuration.enablePatternCaching {
                        self.compiledPatterns[pattern.id] = regex
                    }
                    
                    continuation.resume(returning: regex)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    private func compilePattern(_ pattern: VoicePattern) async {
        do {
            _ = try await getCompiledPattern(pattern)
        } catch {
            logger.error("Failed to compile pattern '\(pattern.name)': \(error)")
        }
    }
    
    private func extractCaptureGroups(
        from match: NSTextCheckingResult,
        in text: String,
        pattern: VoicePattern
    ) -> [String: String] {
        var capturedGroups: [String: String] = [:]
        let nsText = text as NSString
        
        // Extract captured groups based on pattern configuration
        for (groupNumber, groupType) in pattern.captureGroups {
            guard let groupIndex = Int(groupNumber),
                  groupIndex < match.numberOfRanges else {
                continue
            }
            
            let groupRange = match.range(at: groupIndex)
            guard groupRange.location != NSNotFound else {
                continue
            }
            
            let groupText = nsText.substring(with: groupRange).trimmingCharacters(in: .whitespacesAndNewlines)
            if !groupText.isEmpty {
                capturedGroups[groupNumber] = groupText
            }
        }
        
        return capturedGroups
    }
    
    private func calculateMatchConfidence(
        match: NSTextCheckingResult,
        pattern: VoicePattern,
        text: String,
        capturedGroups: [String: String],
        context: MatchingContext?
    ) -> Float {
        var confidence: Float = 0.5 // Base confidence
        
        // Factor 1: Pattern priority (higher priority = higher confidence)
        let priorityBonus = Float(pattern.priority) / 100.0 * 0.2
        confidence += priorityBonus
        
        // Factor 2: Number of captured groups (more captures = higher confidence)
        let captureBonus = min(Float(capturedGroups.count) / 3.0, 1.0) * 0.2
        confidence += captureBonus
        
        // Factor 3: Match length relative to input (longer match = higher confidence)
        let matchLength = Float(match.range.length)
        let textLength = Float(text.count)
        let lengthRatio = min(matchLength / textLength, 1.0)
        let lengthBonus = lengthRatio * 0.15
        confidence += lengthBonus
        
        // Factor 4: Context relevance
        if let context = context {
            if context.expectedMetricTypes.contains(pattern.metricType) {
                confidence += 0.15
            }
            
            if let preferredNames = context.preferredMetricNames {
                let patternNameLower = pattern.name.lowercased()
                for preferredName in preferredNames {
                    if patternNameLower.contains(preferredName.lowercased()) {
                        confidence += 0.1
                        break
                    }
                }
            }
        }
        
        // Factor 5: Exact vs fuzzy match
        let fullMatch = match.range.length == text.count
        if fullMatch {
            confidence += 0.1
        }
        
        // Factor 6: Pattern complexity (more complex patterns are more specific)
        let patternComplexity = min(Float(pattern.regex.count) / 100.0, 1.0)
        confidence += patternComplexity * 0.05
        
        return min(confidence, 1.0)
    }
    
    private func filterAndRankMatches(_ matches: [PatternMatch]) -> [PatternMatch] {
        // Remove overlapping matches (keep highest confidence)
        let uniqueMatches = removeOverlappingMatches(matches)
        
        // Sort by confidence descending
        let sortedMatches = uniqueMatches.sorted { $0.confidence > $1.confidence }
        
        return sortedMatches
    }
    
    private func removeOverlappingMatches(_ matches: [PatternMatch]) -> [PatternMatch] {
        var uniqueMatches: [PatternMatch] = []
        
        for match in matches.sorted(by: { $0.confidence > $1.confidence }) {
            let hasOverlap = uniqueMatches.contains { existingMatch in
                NSIntersectionRange(match.matchRange, existingMatch.matchRange).length > 0
            }
            
            if !hasOverlap {
                uniqueMatches.append(match)
            }
        }
        
        return uniqueMatches
    }
    
    private func updatePerformanceMetrics(
        processingTime: TimeInterval,
        patternsEvaluated: Int,
        matchesFound: Int
    ) {
        performanceMetrics.totalProcessingTime += processingTime
        performanceMetrics.totalPatternsEvaluated += patternsEvaluated
        performanceMetrics.totalMatchesFound += matchesFound
        performanceMetrics.processCount += 1
        
        performanceMetrics.averageProcessingTime = performanceMetrics.totalProcessingTime / Double(performanceMetrics.processCount)
        performanceMetrics.averagePatternsPerProcess = Double(performanceMetrics.totalPatternsEvaluated) / Double(performanceMetrics.processCount)
        performanceMetrics.averageMatchesPerProcess = Double(performanceMetrics.totalMatchesFound) / Double(performanceMetrics.processCount)
    }
    
    private func createMetadata(startTime: CFAbsoluteTime, patternsEvaluated: Int = 0) -> MatchingMetadata {
        return MatchingMetadata(
            processingStartTime: Date(timeIntervalSinceReferenceDate: startTime),
            configuration: configuration,
            performanceMetrics: performanceMetrics,
            patternsEvaluated: patternsEvaluated
        )
    }
}

// MARK: - Supporting Types

/// Context information for pattern matching
public struct MatchingContext {
    /// Expected metric types (helps prioritize relevant patterns)
    public let expectedMetricTypes: [MetricType]
    
    /// Preferred locale for matching
    public let preferredLocale: Locale?
    
    /// Preferred metric names (helps with ambiguity resolution)
    public let preferredMetricNames: [String]?
    
    /// Historical patterns that have worked well for this user
    public let userPreferredPatterns: [UUID]?
    
    /// Time of day context (morning, afternoon, evening)
    public let timeContext: TimeOfDay?
    
    public init(
        expectedMetricTypes: [MetricType] = MetricType.allCases,
        preferredLocale: Locale? = nil,
        preferredMetricNames: [String]? = nil,
        userPreferredPatterns: [UUID]? = nil,
        timeContext: TimeOfDay? = nil
    ) {
        self.expectedMetricTypes = expectedMetricTypes
        self.preferredLocale = preferredLocale
        self.preferredMetricNames = preferredMetricNames
        self.userPreferredPatterns = userPreferredPatterns
        self.timeContext = timeContext
    }
}

/// Time of day context for pattern matching
public enum TimeOfDay: String, CaseIterable {
    case morning, afternoon, evening, night
    
    public static var current: TimeOfDay {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 6..<12: return .morning
        case 12..<18: return .afternoon
        case 18..<22: return .evening
        default: return .night
        }
    }
}

/// Result of pattern matching operation
public struct PatternMatchingResult {
    /// Original input text
    public let originalText: String
    
    /// All matches found
    public let matches: [PatternMatch]
    
    /// Time taken for processing
    public let processingTime: TimeInterval
    
    /// Number of patterns evaluated
    public let patternsEvaluated: Int
    
    /// Metadata about the matching process
    public let metadata: MatchingMetadata
    
    /// Best match (highest confidence)
    public var bestMatch: PatternMatch? {
        return matches.first
    }
    
    /// Whether any matches were found
    public var hasMatches: Bool {
        return !matches.isEmpty
    }
    
    /// Matches grouped by metric type
    public var matchesByType: [MetricType: [PatternMatch]] {
        return Dictionary(grouping: matches) { $0.pattern.metricType }
    }
}

/// Metadata about the pattern matching process
public struct MatchingMetadata {
    /// When processing started
    public let processingStartTime: Date
    
    /// Configuration used
    public let configuration: PatternMatcher.Configuration
    
    /// Performance metrics
    public let performanceMetrics: PatternMatchingMetrics
    
    /// Number of patterns evaluated
    public let patternsEvaluated: Int
}

/// Performance metrics for pattern matching
public struct PatternMatchingMetrics {
    public var totalProcessingTime: TimeInterval = 0
    public var totalPatternsEvaluated: Int = 0
    public var totalMatchesFound: Int = 0
    public var processCount: Int = 0
    
    public var averageProcessingTime: TimeInterval = 0
    public var averagePatternsPerProcess: Double = 0
    public var averageMatchesPerProcess: Double = 0
    
    /// Reset all metrics
    public mutating func reset() {
        totalProcessingTime = 0
        totalPatternsEvaluated = 0
        totalMatchesFound = 0
        processCount = 0
        averageProcessingTime = 0
        averagePatternsPerProcess = 0
        averageMatchesPerProcess = 0
    }
}

// MARK: - Extensions

public extension PatternMatcher {
    
    /// Get current performance metrics
    var currentPerformanceMetrics: PatternMatchingMetrics {
        return performanceMetrics
    }
    
    /// Reset performance tracking
    func resetPerformanceMetrics() {
        performanceMetrics.reset()
        logger.debug("Performance metrics reset")
    }
}