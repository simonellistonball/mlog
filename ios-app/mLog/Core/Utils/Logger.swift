//
//  Logger.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import os.log

// MARK: - Log Level

/// Enumeration of log levels
public enum LogLevel: String, CaseIterable, Comparable {
    case debug = "DEBUG"
    case info = "INFO"
    case warning = "WARNING"
    case error = "ERROR"
    case critical = "CRITICAL"
    
    public static func < (lhs: LogLevel, rhs: LogLevel) -> Bool {
        let order: [LogLevel] = [.debug, .info, .warning, .error, .critical]
        guard let lhsIndex = order.firstIndex(of: lhs),
              let rhsIndex = order.firstIndex(of: rhs) else {
            return false
        }
        return lhsIndex < rhsIndex
    }
    
    public var osLogType: OSLogType {
        switch self {
        case .debug:
            return .debug
        case .info:
            return .info
        case .warning:
            return .default
        case .error:
            return .error
        case .critical:
            return .fault
        }
    }
    
    public var emoji: String {
        switch self {
        case .debug:
            return "🔍"
        case .info:
            return "ℹ️"
        case .warning:
            return "⚠️"
        case .error:
            return "❌"
        case .critical:
            return "🚨"
        }
    }
}

// MARK: - Log Category

/// Categories for organizing logs
public enum LogCategory: String, CaseIterable {
    case general = "General"
    case database = "Database"
    case networking = "Networking"
    case ui = "UI"
    case analytics = "Analytics"
    case security = "Security"
    case performance = "Performance"
    
    public var subsystem: String {
        return "com.mlog.ios"
    }
    
    public var category: String {
        return rawValue
    }
}

// MARK: - Logger

/// Centralized logging system for the mLog application
public final class Logger {
    
    // MARK: - Singleton
    
    public static let shared = Logger()
    
    // MARK: - Properties
    
    /// Current minimum log level (configurable based on build)
    public var minimumLogLevel: LogLevel = {
        #if DEBUG
        return .debug
        #else
        return .warning
        #endif
    }()
    
    /// Whether to write logs to file (for debugging/support)
    public var writeToFile: Bool = {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }()
    
    // MARK: - Private Properties
    
    private let dateFormatter: DateFormatter
    private let logFileURL: URL?
    private let logQueue = DispatchQueue(label: "com.mlog.logger", qos: .utility)
    private var loggers: [LogCategory: OSLog] = [:]
    
    // MARK: - Initialization
    
    private init() {
        // Setup date formatter
        dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        
        // Setup file logging
        if writeToFile {
            let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            logFileURL = documentsPath?.appendingPathComponent("mlog_debug.log")
        } else {
            logFileURL = nil
        }
        
        // Setup OS loggers
        for category in LogCategory.allCases {
            loggers[category] = OSLog(subsystem: category.subsystem, category: category.category)
        }
        
        info("Logger initialized with minimum level: \(minimumLogLevel.rawValue)")
    }
    
    // MARK: - Logging Methods
    
    /// Log a debug message
    public func debug(_ message: String, category: LogCategory = .general, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .debug, category: category, file: file, function: function, line: line)
    }
    
    /// Log an info message
    public func info(_ message: String, category: LogCategory = .general, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .info, category: category, file: file, function: function, line: line)
    }
    
    /// Log a warning message
    public func warning(_ message: String, category: LogCategory = .general, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .warning, category: category, file: file, function: function, line: line)
    }
    
    /// Log an error message
    public func error(_ message: String, category: LogCategory = .general, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .error, category: category, file: file, function: function, line: line)
    }
    
    /// Log a critical message
    public func critical(_ message: String, category: LogCategory = .general, file: String = #file, function: String = #function, line: Int = #line) {
        log(message, level: .critical, category: category, file: file, function: function, line: line)
    }
    
    /// Log an error object
    public func error(_ error: Error, category: LogCategory = .general, file: String = #file, function: String = #function, line: Int = #line) {
        log("Error: \(error.localizedDescription)", level: .error, category: category, file: file, function: function, line: line)
    }
    
    // MARK: - Performance Logging
    
    /// Measure and log execution time of a closure
    public func measure<T>(_ description: String, category: LogCategory = .performance, _ closure: () throws -> T) rethrows -> T {
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try closure()
        let timeElapsed = CFAbsoluteTimeGetCurrent() - startTime
        
        debug("⏱️ \(description): \(String(format: "%.3f", timeElapsed * 1000))ms", category: category)
        
        return result
    }
    
    /// Measure and log execution time of an async closure
    public func measureAsync<T>(_ description: String, category: LogCategory = .performance, _ closure: () async throws -> T) async rethrows -> T {
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try await closure()
        let timeElapsed = CFAbsoluteTimeGetCurrent() - startTime
        
        debug("⏱️ \(description): \(String(format: "%.3f", timeElapsed * 1000))ms", category: category)
        
        return result
    }
    
    // MARK: - Core Logging Method
    
    private func log(_ message: String, level: LogLevel, category: LogCategory, file: String, function: String, line: Int) {
        // Check if we should log this level
        guard level >= minimumLogLevel else { return }
        
        logQueue.async { [weak self] in
            guard let self = self else { return }
            
            let timestamp = self.dateFormatter.string(from: Date())
            let filename = URL(fileURLWithPath: file).lastPathComponent
            let logMessage = "\(timestamp) [\(level.rawValue)] \(filename):\(line) \(function) - \(message)"
            
            // Log to OS logger
            if let osLogger = self.loggers[category] {
                os_log("%@", log: osLogger, type: level.osLogType, logMessage)
            }
            
            // Log to console in debug builds
            #if DEBUG
            print("\(level.emoji) \(logMessage)")
            #endif
            
            // Write to file if enabled
            if self.writeToFile, let logFileURL = self.logFileURL {
                self.writeToLogFile(logMessage, to: logFileURL)
            }
        }
    }
    
    // MARK: - File Logging
    
    private func writeToLogFile(_ message: String, to url: URL) {
        do {
            let logEntry = message + "\n"
            
            if FileManager.default.fileExists(atPath: url.path) {
                let fileHandle = try FileHandle(forWritingTo: url)
                fileHandle.seekToEndOfFile()
                fileHandle.write(logEntry.data(using: .utf8) ?? Data())
                fileHandle.closeFile()
            } else {
                try logEntry.write(to: url, atomically: true, encoding: .utf8)
            }
        } catch {
            // Avoid recursive logging if file write fails
            print("Failed to write to log file: \(error)")
        }
    }
    
    // MARK: - Log Management
    
    /// Get the current log file contents (for debugging/support)
    public func getLogFileContents() -> String? {
        guard let logFileURL = logFileURL else { return nil }
        
        return try? String(contentsOf: logFileURL, encoding: .utf8)
    }
    
    /// Clear the log file
    public func clearLogFile() {
        guard let logFileURL = logFileURL else { return }
        
        try? FileManager.default.removeItem(at: logFileURL)
        info("Log file cleared")
    }
    
    /// Get log file size in bytes
    public func getLogFileSize() -> Int64 {
        guard let logFileURL = logFileURL else { return 0 }
        
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: logFileURL.path)
            return attributes[.size] as? Int64 ?? 0
        } catch {
            return 0
        }
    }
}

// MARK: - SwiftUI Integration

import SwiftUI

public extension View {
    /// Log view appearance for debugging
    func logViewAppearance(_ message: String = "") -> some View {
        self.onAppear {
            let viewName = message.isEmpty ? String(describing: type(of: self)) : message
            Logger.shared.debug("View appeared: \(viewName)", category: .ui)
        }
        .onDisappear {
            let viewName = message.isEmpty ? String(describing: type(of: self)) : message
            Logger.shared.debug("View disappeared: \(viewName)", category: .ui)
        }
    }
}