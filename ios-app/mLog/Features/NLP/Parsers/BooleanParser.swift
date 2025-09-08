//
//  BooleanParser.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Parser for extracting boolean values from natural language text
public struct BooleanParser {
    
    // MARK: - Configuration
    
    /// Configuration for boolean parsing
    public struct Configuration {
        /// Whether to parse negation contexts (e.g., "didn't exercise")
        public let parseNegationContexts: Bool
        
        /// Whether to parse implicit boolean values (e.g., "I exercised" = true)
        public let parseImplicitValues: Bool
        
        /// Whether to parse conditional expressions (e.g., "if I exercise")
        public let parseConditionalExpressions: Bool
        
        /// Whether to parse comparative boolean expressions (e.g., "more than yesterday")
        public let parseComparativeExpressions: Bool
        
        /// Custom mappings for terms to boolean values
        public let customTrueMappings: Set<String>
        public let customFalseMappings: Set<String>
        
        /// Locale for parsing
        public let locale: Locale
        
        /// Default value when ambiguous
        public let defaultValueForAmbiguous: Bool?
        
        public init(
            parseNegationContexts: Bool = true,
            parseImplicitValues: Bool = true,
            parseConditionalExpressions: Bool = false,
            parseComparativeExpressions: Bool = false,
            customTrueMappings: Set<String> = [],
            customFalseMappings: Set<String> = [],
            locale: Locale = Locale.current,
            defaultValueForAmbiguous: Bool? = nil
        ) {
            self.parseNegationContexts = parseNegationContexts
            self.parseImplicitValues = parseImplicitValues
            self.parseConditionalExpressions = parseConditionalExpressions
            self.parseComparativeExpressions = parseComparativeExpressions
            self.customTrueMappings = customTrueMappings
            self.customFalseMappings = customFalseMappings
            self.locale = locale
            self.defaultValueForAmbiguous = defaultValueForAmbiguous
        }
        
        public static let `default` = Configuration()
        
        public static let strict = Configuration(
            parseNegationContexts: true,
            parseImplicitValues: false,
            parseConditionalExpressions: false,
            parseComparativeExpressions: false
        )
        
        public static let lenient = Configuration(
            parseNegationContexts: true,
            parseImplicitValues: true,
            parseConditionalExpressions: true,
            parseComparativeExpressions: true,
            defaultValueForAmbiguous: true
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    
    // Predefined boolean mappings
    private let explicitTrueTerms: Set<String> = [
        "yes", "yep", "yeah", "yup", "sure", "ok", "okay", "right", "correct",
        "true", "positive", "affirmative", "indeed", "absolutely", "certainly",
        "definitely", "of course", "for sure", "you bet", "agreed", "confirmed",
        "done", "completed", "accomplished", "achieved", "successful", "succeeded"
    ]
    
    private let explicitFalseTerms: Set<String> = [
        "no", "nope", "nah", "negative", "false", "incorrect", "wrong", "never",
        "not", "none", "neither", "unsuccessful", "failed", "incomplete", "missed",
        "skipped", "avoided", "refused", "declined", "denied", "rejected"
    ]
    
    private let negationWords: Set<String> = [
        "not", "no", "never", "nothing", "none", "neither", "nobody", "nowhere",
        "didn't", "don't", "doesn't", "won't", "wouldn't", "can't", "cannot",
        "couldn't", "shouldn't", "mustn't", "needn't", "hadn't", "hasn't", "haven't",
        "isn't", "aren't", "wasn't", "weren't", "ain't"
    ]
    
    private let implicitTrueVerbs: Set<String> = [
        "did", "done", "completed", "finished", "accomplished", "achieved",
        "performed", "executed", "went", "attended", "participated", "engaged",
        "took", "had", "consumed", "ate", "drank", "exercised", "worked",
        "studied", "read", "meditated", "practiced", "played", "visited"
    ]
    
    private let implicitFalseVerbs: Set<String> = [
        "skipped", "missed", "avoided", "ignored", "forgot", "failed",
        "quit", "stopped", "cancelled", "postponed", "delayed"
    ]
    
    // MARK: - Initialization
    
    public init(configuration: Configuration = .default) {
        self.configuration = configuration
    }
    
    // MARK: - Public Methods
    
    /// Parse boolean value from text with confidence score
    public func parseValue(from text: String) -> BooleanParseResult {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        guard !cleanedText.isEmpty else {
            return BooleanParseResult(
                originalText: text,
                parsedValue: nil,
                confidence: 0.0,
                parseMethod: .none,
                negationDetected: false,
                warnings: ["Empty input text"]
            )
        }
        
        var warnings: [String] = []
        var bestResult: (value: Bool, confidence: Float, method: BooleanParseMethod, negation: Bool)?
        
        // Try different parsing methods in order of confidence
        let parseMethods: [(method: BooleanParseMethod, parser: (String) -> (Bool?, Float, Bool))] = [
            (.explicitTerms, parseExplicitTerms),
            (.negationContext, parseNegationContext),
            (.implicitVerbs, parseImplicitVerbs),
            (.customMappings, parseCustomMappings),
            (.conditionalExpressions, parseConditionalExpressions),
            (.comparativeExpressions, parseComparativeExpressions)
        ]
        
        for (method, parser) in parseMethods {
            let (value, confidence, negation) = parser(cleanedText)
            
            if let value = value, confidence > 0 {
                if bestResult == nil || confidence > bestResult!.confidence {
                    bestResult = (value, confidence, method, negation)
                }
            }
        }
        
        // Use result or default for ambiguous cases
        if let result = bestResult {
            return BooleanParseResult(
                originalText: text,
                parsedValue: result.value,
                confidence: result.confidence,
                parseMethod: result.method,
                negationDetected: result.negation,
                warnings: warnings
            )
        } else if let defaultValue = configuration.defaultValueForAmbiguous {
            warnings.append("Using default value for ambiguous input")
            return BooleanParseResult(
                originalText: text,
                parsedValue: defaultValue,
                confidence: 0.3,
                parseMethod: .defaultValue,
                negationDetected: false,
                warnings: warnings
            )
        }
        
        return BooleanParseResult(
            originalText: text,
            parsedValue: nil,
            confidence: 0.0,
            parseMethod: .none,
            negationDetected: false,
            warnings: warnings + ["No boolean value found in text"]
        )
    }
    
    /// Parse multiple boolean values from text (for compound statements)
    public func parseValues(from text: String) -> [BooleanParseResult] {
        let segments = splitIntoBooleanSegments(text)
        
        return segments.compactMap { segment in
            let result = parseValue(from: segment)
            return result.parsedValue != nil ? result : nil
        }
    }
    
    /// Check if text likely contains a boolean value
    public func containsBooleanValue(_ text: String) -> Bool {
        let result = parseValue(from: text)
        return result.parsedValue != nil && result.confidence > 0.3
    }
    
    /// Detect negation in text
    public func detectNegation(in text: String) -> (hasNegation: Bool, confidence: Float) {
        let cleanedText = text.lowercased()
        let tokens = cleanedText.components(separatedBy: .whitespacesAndNewlines.union(.punctuationCharacters))
        
        var negationStrength: Float = 0.0
        var negationCount = 0
        
        // Check for explicit negation words
        for token in tokens {
            if negationWords.contains(token) {
                negationCount += 1
                negationStrength += 0.9
            }
        }
        
        // Check for negation patterns
        let negationPatterns = [
            (#"(?:did\s+not|didn't|don't|doesn't|won't|can't|couldn't)"#, 0.95),
            (#"no\s+(?:way|chance|dice)"#, 0.9),
            (#"not\s+(?:at\s+all|really|exactly)"#, 0.85),
            (#"never\s+(?:again|before|mind)"#, 0.9)
        ]
        
        for (pattern, strength) in negationPatterns {
            if let _ = try? NSRegularExpression(pattern: pattern).firstMatch(in: cleanedText, range: NSRange(cleanedText.startIndex..., in: cleanedText)) {
                negationStrength = max(negationStrength, Float(strength))
                negationCount += 1
            }
        }
        
        // Handle double negatives (reduce negation strength)
        if negationCount > 1 {
            negationStrength *= 0.7 // Reduce confidence for double negatives
        }
        
        let hasNegation = negationStrength > 0.5
        let confidence = min(negationStrength, 1.0)
        
        return (hasNegation, confidence)
    }
    
    // MARK: - Private Parsing Methods
    
    private func parseExplicitTerms(_ text: String) -> (Bool?, Float, Bool) {
        let tokens = text.components(separatedBy: .whitespacesAndNewlines.union(.punctuationCharacters))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }
            .filter { !$0.isEmpty }
        
        var trueScore: Float = 0.0
        var falseScore: Float = 0.0
        var negationDetected = false
        
        // Check for explicit true terms
        for token in tokens {
            if explicitTrueTerms.contains(token) || configuration.customTrueMappings.contains(token) {
                trueScore += 0.9
            }
            if explicitFalseTerms.contains(token) || configuration.customFalseMappings.contains(token) {
                falseScore += 0.9
            }
        }
        
        // Check for negation
        if configuration.parseNegationContexts {
            let (hasNegation, _) = detectNegation(in: text)
            if hasNegation {
                negationDetected = true
                // Flip the scores if negation is detected
                let tempScore = trueScore
                trueScore = falseScore
                falseScore = tempScore
            }
        }
        
        if trueScore > falseScore && trueScore > 0 {
            return (true, trueScore, negationDetected)
        } else if falseScore > 0 {
            return (false, falseScore, negationDetected)
        }
        
        return (nil, 0.0, negationDetected)
    }
    
    private func parseNegationContext(_ text: String) -> (Bool?, Float, Bool) {
        guard configuration.parseNegationContexts else { return (nil, 0.0, false) }
        
        let (hasNegation, negationConfidence) = detectNegation(in: text)
        
        if hasNegation {
            // Look for what's being negated
            let baseText = removeNegationWords(from: text)
            let (implicitValue, implicitConfidence, _) = parseImplicitVerbs(baseText)
            
            if let implicitValue = implicitValue, implicitConfidence > 0.5 {
                // Flip the implicit value due to negation
                return (!implicitValue, min(negationConfidence, implicitConfidence), true)
            } else {
                // Simple negation without clear context, assume false
                return (false, negationConfidence * 0.8, true)
            }
        }
        
        return (nil, 0.0, false)
    }
    
    private func parseImplicitVerbs(_ text: String) -> (Bool?, Float, Bool) {
        guard configuration.parseImplicitValues else { return (nil, 0.0, false) }
        
        let tokens = text.components(separatedBy: .whitespacesAndNewlines.union(.punctuationCharacters))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }
            .filter { !$0.isEmpty }
        
        var trueScore: Float = 0.0
        var falseScore: Float = 0.0
        
        for token in tokens {
            if implicitTrueVerbs.contains(token) {
                trueScore += 0.7
            }
            if implicitFalseVerbs.contains(token) {
                falseScore += 0.7
            }
        }
        
        // Look for action patterns
        let actionPatterns = [
            (#"I\s+(did|went|had|took|completed|finished)"#, true, 0.75),
            (#"I\s+(skipped|missed|avoided|forgot)"#, false, 0.75),
            (#"(?:successfully|actually)\s+\w+"#, true, 0.6),
            (#"(?:failed\s+to|couldn't)\s+\w+"#, false, 0.8)
        ]
        
        for (pattern, value, confidence) in actionPatterns {
            if let _ = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                if value {
                    trueScore = max(trueScore, Float(confidence))
                } else {
                    falseScore = max(falseScore, Float(confidence))
                }
            }
        }
        
        if trueScore > falseScore && trueScore > 0 {
            return (true, trueScore, false)
        } else if falseScore > 0 {
            return (false, falseScore, false)
        }
        
        return (nil, 0.0, false)
    }
    
    private func parseCustomMappings(_ text: String) -> (Bool?, Float, Bool) {
        let tokens = text.components(separatedBy: .whitespacesAndNewlines.union(.punctuationCharacters))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased() }
            .filter { !$0.isEmpty }
        
        for token in tokens {
            if configuration.customTrueMappings.contains(token) {
                return (true, 0.8, false)
            }
            if configuration.customFalseMappings.contains(token) {
                return (false, 0.8, false)
            }
        }
        
        // Check for multi-word custom mappings
        for mapping in configuration.customTrueMappings {
            if text.contains(mapping.lowercased()) {
                return (true, 0.8, false)
            }
        }
        
        for mapping in configuration.customFalseMappings {
            if text.contains(mapping.lowercased()) {
                return (false, 0.8, false)
            }
        }
        
        return (nil, 0.0, false)
    }
    
    private func parseConditionalExpressions(_ text: String) -> (Bool?, Float, Bool) {
        guard configuration.parseConditionalExpressions else { return (nil, 0.0, false) }
        
        let conditionalPatterns = [
            #"if\s+I\s+\w+"#,           // "if I exercise"
            #"when\s+I\s+\w+"#,         // "when I exercise"
            #"whether\s+I\s+\w+"#,      // "whether I exercise"
            #"should\s+I\s+\w+"#        // "should I exercise"
        ]
        
        for pattern in conditionalPatterns {
            if let _ = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                // Conditional expressions are ambiguous by nature
                return (configuration.defaultValueForAmbiguous ?? false, 0.3, false)
            }
        }
        
        return (nil, 0.0, false)
    }
    
    private func parseComparativeExpressions(_ text: String) -> (Bool?, Float, Bool) {
        guard configuration.parseComparativeExpressions else { return (nil, 0.0, false) }
        
        let comparativePatterns = [
            (#"(?:more|better)\s+than\s+(?:yesterday|last\s+time|before)"#, true, 0.6),
            (#"(?:less|worse)\s+than\s+(?:yesterday|last\s+time|before)"#, false, 0.6),
            (#"same\s+as\s+(?:yesterday|last\s+time|before)"#, true, 0.5) // Assume continuation
        ]
        
        for (pattern, value, confidence) in comparativePatterns {
            if let _ = try? NSRegularExpression(pattern: pattern).firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
                return (value, Float(confidence), false)
            }
        }
        
        return (nil, 0.0, false)
    }
    
    // MARK: - Helper Methods
    
    private func removeNegationWords(from text: String) -> String {
        var cleanedText = text
        
        // Remove common negation words and contractions
        let negationReplacements = [
            (#"\bdidn't\s+"#, ""),
            (#"\bdon't\s+"#, ""),
            (#"\bdoesn't\s+"#, ""),
            (#"\bwon't\s+"#, ""),
            (#"\bcan't\s+"#, ""),
            (#"\bcouldn't\s+"#, ""),
            (#"\bnot\s+"#, ""),
            (#"\bnever\s+"#, ""),
            (#"\bno\s+"#, "")
        ]
        
        for (pattern, replacement) in negationReplacements {
            cleanedText = cleanedText.replacingOccurrences(
                of: pattern,
                with: replacement,
                options: [.regularExpression, .caseInsensitive]
            )
        }
        
        return cleanedText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func splitIntoBooleanSegments(_ text: String) -> [String] {
        // Split on conjunctions that might separate boolean statements
        let conjunctionPattern = #"\s+(?:and|but|however|although|though|while)\s+"#
        
        do {
            let regex = try NSRegularExpression(pattern: conjunctionPattern, options: [.caseInsensitive])
            let components = regex.stringByReplacingMatches(
                in: text,
                options: [],
                range: NSRange(text.startIndex..., in: text),
                withTemplate: "|"
            ).components(separatedBy: "|")
            
            return components
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        } catch {
            // Fallback to simple comma separation
            return text.components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
    }
}

// MARK: - Supporting Types

/// Result of boolean parsing
public struct BooleanParseResult {
    /// Original input text
    public let originalText: String
    
    /// Successfully parsed boolean value
    public let parsedValue: Bool?
    
    /// Confidence score of the parsing (0.0 to 1.0)
    public let confidence: Float
    
    /// Method used for parsing
    public let parseMethod: BooleanParseMethod
    
    /// Whether negation was detected in the input
    public let negationDetected: Bool
    
    /// Warnings generated during parsing
    public let warnings: [String]
    
    /// Whether parsing was successful
    public var isSuccessful: Bool {
        return parsedValue != nil && confidence > 0.0
    }
    
    /// Formatted value for display
    public var displayValue: String {
        guard let value = parsedValue else { return "N/A" }
        return value ? "Yes" : "No"
    }
    
    /// Formatted value with custom labels
    public func displayValue(trueLabel: String = "Yes", falseLabel: String = "No") -> String {
        guard let value = parsedValue else { return "N/A" }
        return value ? trueLabel : falseLabel
    }
}

/// Methods used for parsing boolean values
public enum BooleanParseMethod: String, CaseIterable {
    case none = "none"
    case explicitTerms = "explicit_terms"
    case negationContext = "negation_context"
    case implicitVerbs = "implicit_verbs"
    case customMappings = "custom_mappings"
    case conditionalExpressions = "conditional_expressions"
    case comparativeExpressions = "comparative_expressions"
    case defaultValue = "default_value"
    
    public var description: String {
        switch self {
        case .none:
            return "No parsing method"
        case .explicitTerms:
            return "Explicit terms (yes, no, true, false)"
        case .negationContext:
            return "Negation context analysis"
        case .implicitVerbs:
            return "Implicit action verbs"
        case .customMappings:
            return "Custom term mappings"
        case .conditionalExpressions:
            return "Conditional expressions"
        case .comparativeExpressions:
            return "Comparative expressions"
        case .defaultValue:
            return "Default value for ambiguous input"
        }
    }
}

// MARK: - Convenience Methods

public extension BooleanParser {
    
    /// Quick parsing with default configuration
    static func parseValue(from text: String) -> Bool? {
        let parser = BooleanParser()
        return parser.parseValue(from: text).parsedValue
    }
    
    /// Parse with confidence threshold
    static func parseValue(from text: String, minimumConfidence: Float) -> Bool? {
        let parser = BooleanParser()
        let result = parser.parseValue(from: text)
        return result.confidence >= minimumConfidence ? result.parsedValue : nil
    }
    
    /// Check if text contains a boolean value
    static func containsBooleanValue(_ text: String) -> Bool {
        let parser = BooleanParser()
        return parser.containsBooleanValue(text)
    }
    
    /// Detect negation in text
    static func hasNegation(in text: String) -> Bool {
        let parser = BooleanParser()
        return parser.detectNegation(in: text).hasNegation
    }
}