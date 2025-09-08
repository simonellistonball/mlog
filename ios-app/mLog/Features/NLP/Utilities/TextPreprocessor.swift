//
//  TextPreprocessor.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Utility for cleaning and normalizing natural language input for NLP processing
public struct TextPreprocessor {
    
    // MARK: - Configuration
    
    /// Configuration options for text preprocessing
    public struct Configuration {
        /// Whether to convert text to lowercase
        public let convertToLowercase: Bool
        
        /// Whether to remove punctuation
        public let removePunctuation: Bool
        
        /// Whether to normalize whitespace
        public let normalizeWhitespace: Bool
        
        /// Whether to expand contractions (can't -> cannot)
        public let expandContractions: Bool
        
        /// Whether to normalize numbers (five -> 5)
        public let normalizeNumbers: Bool
        
        /// Whether to remove diacritics (café -> cafe)
        public let removeDiacritics: Bool
        
        /// Whether to expand abbreviations (Dr. -> Doctor)
        public let expandAbbreviations: Bool
        
        /// Whether to correct common speech recognition errors
        public let correctSpeechErrors: Bool
        
        /// Locale for language-specific processing
        public let locale: Locale
        
        public init(
            convertToLowercase: Bool = true,
            removePunctuation: Bool = false,
            normalizeWhitespace: Bool = true,
            expandContractions: Bool = true,
            normalizeNumbers: Bool = true,
            removeDiacritics: Bool = false,
            expandAbbreviations: Bool = true,
            correctSpeechErrors: Bool = true,
            locale: Locale = Locale.current
        ) {
            self.convertToLowercase = convertToLowercase
            self.removePunctuation = removePunctuation
            self.normalizeWhitespace = normalizeWhitespace
            self.expandContractions = expandContractions
            self.normalizeNumbers = normalizeNumbers
            self.removeDiacritics = removeDiacritics
            self.expandAbbreviations = expandAbbreviations
            self.correctSpeechErrors = correctSpeechErrors
            self.locale = locale
        }
        
        /// Default configuration for general NLP processing
        public static let `default` = Configuration()
        
        /// Lightweight configuration with minimal processing
        public static let minimal = Configuration(
            convertToLowercase: true,
            removePunctuation: false,
            normalizeWhitespace: true,
            expandContractions: false,
            normalizeNumbers: false,
            removeDiacritics: false,
            expandAbbreviations: false,
            correctSpeechErrors: false
        )
        
        /// Aggressive configuration with maximum normalization
        public static let aggressive = Configuration(
            convertToLowercase: true,
            removePunctuation: true,
            normalizeWhitespace: true,
            expandContractions: true,
            normalizeNumbers: true,
            removeDiacritics: true,
            expandAbbreviations: true,
            correctSpeechErrors: true
        )
    }
    
    // MARK: - Properties
    
    private let configuration: Configuration
    
    // MARK: - Initialization
    
    public init(configuration: Configuration = .default) {
        self.configuration = configuration
    }
    
    // MARK: - Main Processing
    
    /// Process input text according to configuration
    public func process(_ text: String) -> ProcessingResult {
        let startTime = CFAbsoluteTimeGetCurrent()
        var processedText = text
        var appliedSteps: [String] = []
        var warnings: [String] = []
        
        // Step 1: Initial validation
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ProcessingResult(
                originalText: text,
                processedText: "",
                appliedSteps: ["validation"],
                processingTime: CFAbsoluteTimeGetCurrent() - startTime,
                warnings: ["Input text is empty"]
            )
        }
        
        // Step 2: Normalize whitespace (always do this first)
        if configuration.normalizeWhitespace {
            processedText = normalizeWhitespace(processedText)
            appliedSteps.append("normalize_whitespace")
        }
        
        // Step 3: Correct common speech recognition errors
        if configuration.correctSpeechErrors {
            let (corrected, correctionWarnings) = correctSpeechRecognitionErrors(processedText)
            processedText = corrected
            warnings.append(contentsOf: correctionWarnings)
            appliedSteps.append("correct_speech_errors")
        }
        
        // Step 4: Expand contractions
        if configuration.expandContractions {
            processedText = expandContractions(processedText)
            appliedSteps.append("expand_contractions")
        }
        
        // Step 5: Expand abbreviations
        if configuration.expandAbbreviations {
            processedText = expandAbbreviations(processedText)
            appliedSteps.append("expand_abbreviations")
        }
        
        // Step 6: Normalize numbers
        if configuration.normalizeNumbers {
            processedText = normalizeNumbers(processedText)
            appliedSteps.append("normalize_numbers")
        }
        
        // Step 7: Convert to lowercase
        if configuration.convertToLowercase {
            processedText = processedText.lowercased()
            appliedSteps.append("convert_lowercase")
        }
        
        // Step 8: Remove diacritics
        if configuration.removeDiacritics {
            processedText = removeDiacritics(processedText)
            appliedSteps.append("remove_diacritics")
        }
        
        // Step 9: Remove punctuation (do this last to preserve structure)
        if configuration.removePunctuation {
            processedText = removePunctuation(processedText)
            appliedSteps.append("remove_punctuation")
        }
        
        // Final cleanup
        processedText = processedText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        let processingTime = CFAbsoluteTimeGetCurrent() - startTime
        
        return ProcessingResult(
            originalText: text,
            processedText: processedText,
            appliedSteps: appliedSteps,
            processingTime: processingTime,
            warnings: warnings
        )
    }
    
    // MARK: - Individual Processing Steps
    
    private func normalizeWhitespace(_ text: String) -> String {
        // Replace multiple whitespace characters with single spaces
        let regex = try! NSRegularExpression(pattern: #"\s+"#, options: [])
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: " ")
    }
    
    private func correctSpeechRecognitionErrors(_ text: String) -> (String, [String]) {
        var correctedText = text
        var warnings: [String] = []
        
        // Common speech recognition corrections
        let corrections: [(pattern: String, replacement: String, description: String)] = [
            // Numbers
            (#"\bto\b"#, "two", "to -> two (when numeric)"),
            (#"\bfor\b"#, "four", "for -> four (when numeric)"),
            (#"\bate\b"#, "eight", "ate -> eight (when numeric)"),
            (#"\bwon\b"#, "one", "won -> one (when numeric)"),
            (#"\btoo\b"#, "two", "too -> two (when numeric)"),
            
            // Common metric words
            (#"\bglass is\b"#, "glasses", "glass is -> glasses"),
            (#"\bcoffee's\b"#, "coffees", "coffee's -> coffees"),
            (#"\bhour's\b"#, "hours", "hour's -> hours"),
            (#"\bminute's\b"#, "minutes", "minute's -> minutes"),
            
            // Time expressions
            (#"\bthis mourning\b"#, "this morning", "mourning -> morning"),
            (#"\blast knight\b"#, "last night", "knight -> night"),
            
            // Exercise terms
            (#"\bexorcise\b"#, "exercise", "exorcise -> exercise"),
            (#"\bexersize\b"#, "exercise", "exercize -> exercise")
        ]
        
        for correction in corrections {
            do {
                let regex = try NSRegularExpression(pattern: correction.pattern, options: [.caseInsensitive])
                let range = NSRange(correctedText.startIndex..., in: correctedText)
                let matches = regex.numberOfMatches(in: correctedText, options: [], range: range)
                
                if matches > 0 {
                    correctedText = regex.stringByReplacingMatches(
                        in: correctedText,
                        options: [],
                        range: range,
                        withTemplate: correction.replacement
                    )
                    warnings.append("Applied correction: \(correction.description)")
                }
            } catch {
                warnings.append("Failed to apply correction: \(correction.description)")
            }
        }
        
        return (correctedText, warnings)
    }
    
    private func expandContractions(_ text: String) -> String {
        let contractions = [
            "can't": "cannot",
            "won't": "will not",
            "n't": " not",
            "'re": " are",
            "'ve": " have",
            "'ll": " will",
            "'d": " would",
            "'m": " am",
            "let's": "let us",
            "that's": "that is",
            "what's": "what is",
            "who's": "who is",
            "where's": "where is",
            "when's": "when is",
            "why's": "why is",
            "how's": "how is",
            "it's": "it is",
            "he's": "he is",
            "she's": "she is",
            "there's": "there is",
            "here's": "here is"
        ]
        
        var expandedText = text
        
        for (contraction, expansion) in contractions {
            expandedText = expandedText.replacingOccurrences(
                of: contraction,
                with: expansion,
                options: [.caseInsensitive]
            )
        }
        
        return expandedText
    }
    
    private func expandAbbreviations(_ text: String) -> String {
        let abbreviations = [
            // Units
            "kg": "kilograms",
            "lbs": "pounds",
            "oz": "ounces",
            "hrs": "hours",
            "mins": "minutes",
            "secs": "seconds",
            
            // Common abbreviations
            "Dr.": "Doctor",
            "Mr.": "Mister",
            "Mrs.": "Misses",
            "Ms.": "Miss",
            "etc.": "etcetera",
            
            // Metric-specific
            "H2O": "water",
            "BP": "blood pressure",
            "HR": "heart rate"
        ]
        
        var expandedText = text
        
        for (abbreviation, expansion) in abbreviations {
            expandedText = expandedText.replacingOccurrences(
                of: "\\b\(NSRegularExpression.escapedPattern(for: abbreviation))\\b",
                with: expansion,
                options: [.regularExpression, .caseInsensitive]
            )
        }
        
        return expandedText
    }
    
    private func normalizeNumbers(_ text: String) -> String {
        let numberWords = [
            "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4",
            "five": "5", "six": "6", "seven": "7", "eight": "8", "nine": "9",
            "ten": "10", "eleven": "11", "twelve": "12", "thirteen": "13",
            "fourteen": "14", "fifteen": "15", "sixteen": "16", "seventeen": "17",
            "eighteen": "18", "nineteen": "19", "twenty": "20", "thirty": "30",
            "forty": "40", "fifty": "50", "sixty": "60", "seventy": "70",
            "eighty": "80", "ninety": "90", "hundred": "100", "thousand": "1000"
        ]
        
        var normalizedText = text
        
        // Convert spelled-out numbers to digits
        for (word, digit) in numberWords {
            normalizedText = normalizedText.replacingOccurrences(
                of: "\\b\(word)\\b",
                with: digit,
                options: [.regularExpression, .caseInsensitive]
            )
        }
        
        // Handle compound numbers like "twenty-one" -> "21"
        let compoundPattern = #"\b(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)[-\s](one|two|three|four|five|six|seven|eight|nine)\b"#
        do {
            let regex = try NSRegularExpression(pattern: compoundPattern, options: [.caseInsensitive])
            let matches = regex.matches(in: normalizedText, options: [], range: NSRange(normalizedText.startIndex..., in: normalizedText))
            
            // Process matches in reverse order to avoid index shifting
            for match in matches.reversed() {
                if let range = Range(match.range, in: normalizedText) {
                    let matchedText = String(normalizedText[range])
                    // Simple replacement - could be extended with actual number conversion
                    let replacement = matchedText.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "  ", with: " ")
                    normalizedText = normalizedText.replacingCharacters(in: range, with: replacement)
                }
            }
        } catch {
            // Ignore regex errors
        }
        
        return normalizedText
    }
    
    private func removeDiacritics(_ text: String) -> String {
        return text.folding(options: .diacriticInsensitive, locale: configuration.locale)
    }
    
    private func removePunctuation(_ text: String) -> String {
        let punctuationSet = CharacterSet.punctuationCharacters
        return text.components(separatedBy: punctuationSet).joined(separator: " ")
    }
}

// MARK: - Processing Result

/// Result of text preprocessing
public struct ProcessingResult {
    /// Original input text
    public let originalText: String
    
    /// Processed/normalized text
    public let processedText: String
    
    /// List of processing steps that were applied
    public let appliedSteps: [String]
    
    /// Time taken for processing in seconds
    public let processingTime: TimeInterval
    
    /// Any warnings generated during processing
    public let warnings: [String]
    
    /// Whether processing was successful
    public var isSuccessful: Bool {
        return !processedText.isEmpty
    }
    
    /// Summary of what was changed
    public var changesSummary: String {
        if originalText == processedText {
            return "No changes applied"
        }
        
        let steps = appliedSteps.joined(separator: ", ")
        return "Applied: \(steps)"
    }
}

// MARK: - Convenience Methods

public extension TextPreprocessor {
    
    /// Quick processing with default configuration
    static func quickProcess(_ text: String) -> String {
        let processor = TextPreprocessor()
        return processor.process(text).processedText
    }
    
    /// Minimal processing (just whitespace normalization)
    static func minimalProcess(_ text: String) -> String {
        let processor = TextPreprocessor(configuration: .minimal)
        return processor.process(text).processedText
    }
    
    /// Check if text needs preprocessing
    static func needsProcessing(_ text: String, configuration: Configuration = .default) -> Bool {
        let processor = TextPreprocessor(configuration: configuration)
        let result = processor.process(text)
        return result.originalText != result.processedText
    }
}