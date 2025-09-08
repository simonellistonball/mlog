//
//  GuestRepositoryProtocol.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import Combine

/// Protocol defining the interface for guest mode data operations
public protocol GuestRepositoryProtocol {
    
    // MARK: - Publishers for Reactive UI
    
    /// Current guest session (nil if no active session)
    var currentSession: AnyPublisher<GuestSession?, Never> { get }
    
    /// All available metrics for the current session
    var metrics: AnyPublisher<[GuestMetric], Never> { get }
    
    /// All entries for the current session
    var entries: AnyPublisher<[GuestEntry], Never> { get }
    
    /// Session status updates (active, expiring, expired)
    var sessionStatus: AnyPublisher<SessionStatus, Never> { get }
    
    // MARK: - Session Management
    
    /// Initialize a new guest session or restore existing active session
    /// - Returns: The active guest session
    func initializeSession() async throws -> GuestSession
    
    /// Get the current active session (if any)
    /// - Returns: Current session or nil if no active session
    func getCurrentSession() async throws -> GuestSession?
    
    /// Extend session expiration by resetting the creation date
    /// - Parameter session: Session to extend
    /// - Returns: Updated session with extended expiration
    func extendSession(_ session: GuestSession) async throws -> GuestSession
    
    /// End the current session and clean up data
    func endCurrentSession() async throws
    
    // MARK: - Metric Management
    
    /// Create a new metric for the current session
    /// - Parameter metric: Metric to create
    /// - Returns: Created metric with assigned ID
    func createMetric(_ metric: GuestMetric) async throws -> GuestMetric
    
    /// Update an existing metric
    /// - Parameter metric: Updated metric data
    /// - Returns: Updated metric
    func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric
    
    /// Delete a metric and all associated entries
    /// - Parameter metricId: ID of metric to delete
    func deleteMetric(_ metricId: String) async throws
    
    /// Get a specific metric by ID
    /// - Parameter id: Metric ID
    /// - Returns: Metric if found
    func getMetric(id: String) async throws -> GuestMetric?
    
    /// Get all metrics for the current session
    /// - Parameter includeInactive: Whether to include inactive metrics
    /// - Returns: Array of metrics
    func getMetrics(includeInactive: Bool) async throws -> [GuestMetric]
    
    /// Get metrics by type
    /// - Parameters:
    ///   - type: Metric type to filter by
    ///   - includeInactive: Whether to include inactive metrics
    /// - Returns: Array of metrics of specified type
    func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric]
    
    // MARK: - Entry Management
    
    /// Log a new entry for a metric
    /// - Parameters:
    ///   - entry: Entry to log
    ///   - validateValue: Whether to validate the entry value against metric configuration
    /// - Returns: Created entry with assigned ID
    func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry
    
    /// Update an existing entry
    /// - Parameter entry: Updated entry data
    /// - Returns: Updated entry
    func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry
    
    /// Delete an entry
    /// - Parameter entryId: ID of entry to delete
    func deleteEntry(_ entryId: String) async throws
    
    /// Get a specific entry by ID
    /// - Parameter id: Entry ID
    /// - Returns: Entry if found
    func getEntry(id: String) async throws -> GuestEntry?
    
    /// Get all entries for the current session
    /// - Parameters:
    ///   - limit: Maximum number of entries to return (nil for no limit)
    ///   - offset: Number of entries to skip
    /// - Returns: Array of entries sorted by recorded date (newest first)
    func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry]
    
    /// Get entries for a specific metric
    /// - Parameters:
    ///   - metricId: ID of metric to get entries for
    ///   - limit: Maximum number of entries to return
    ///   - offset: Number of entries to skip
    /// - Returns: Array of entries for the metric
    func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry]
    
    /// Get entries within a date range
    /// - Parameters:
    ///   - startDate: Start of date range
    ///   - endDate: End of date range
    ///   - metricId: Optional metric ID to filter by
    /// - Returns: Array of entries within date range
    func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry]
    
    // MARK: - Batch Operations
    
    /// Create multiple metrics in a single transaction
    /// - Parameter metrics: Array of metrics to create
    /// - Returns: Array of created metrics with assigned IDs
    func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric]
    
    /// Log multiple entries in a single transaction
    /// - Parameters:
    ///   - entries: Array of entries to log
    ///   - validateValues: Whether to validate entry values
    /// - Returns: Array of created entries with assigned IDs
    func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry]
    
    /// Delete multiple entries in a single transaction
    /// - Parameter entryIds: Array of entry IDs to delete
    func deleteEntries(_ entryIds: [String]) async throws
    
    // MARK: - Data Export
    
    /// Export all guest data for migration to user account
    /// - Returns: Complete guest data export
    func exportGuestData() async throws -> GuestDataExport
    
    /// Import guest data from export (for testing or data recovery)
    /// - Parameter export: Guest data export to import
    /// - Parameter overwriteExisting: Whether to overwrite existing data
    func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws
    
    // MARK: - Analytics and Insights
    
    /// Get entry count for a metric within date range
    /// - Parameters:
    ///   - metricId: ID of metric
    ///   - startDate: Start date
    ///   - endDate: End date
    /// - Returns: Number of entries
    func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int
    
    /// Get average value for numeric metrics within date range
    /// - Parameters:
    ///   - metricId: ID of numeric metric
    ///   - startDate: Start date
    ///   - endDate: End date
    /// - Returns: Average value or nil if no entries
    func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double?
    
    /// Get the latest entry for each active metric
    /// - Returns: Dictionary mapping metric ID to latest entry
    func getLatestEntries() async throws -> [String: GuestEntry]
    
    // MARK: - Data Retention and Cleanup
    
    /// Clean up expired sessions and associated data
    /// - Returns: Number of sessions cleaned up
    func cleanupExpiredData() async throws -> Int
    
    /// Get storage usage statistics
    /// - Returns: Storage usage information
    func getStorageUsage() async throws -> StorageUsage
    
    /// Optimize database (vacuum, reindex, etc.)
    func optimizeStorage() async throws
}

// MARK: - Supporting Types

/// Session status for reactive updates
public enum SessionStatus: Equatable {
    case none           // No active session
    case active(GuestSession)    // Active session
    case expiring(GuestSession, daysLeft: Int)  // Session expiring soon
    case expired(GuestSession)   // Session has expired
    
    public var session: GuestSession? {
        switch self {
        case .none:
            return nil
        case .active(let session), .expiring(let session, _), .expired(let session):
            return session
        }
    }
    
    public var isActive: Bool {
        switch self {
        case .active:
            return true
        default:
            return false
        }
    }
    
    public var isExpiring: Bool {
        if case .expiring = self {
            return true
        }
        return false
    }
    
    public var isExpired: Bool {
        if case .expired = self {
            return true
        }
        return false
    }
}

/// Complete guest data export for migration
public struct GuestDataExport: Codable, Equatable {
    /// Session information
    public let session: GuestSession
    
    /// All metrics
    public let metrics: [GuestMetric]
    
    /// All entries
    public let entries: [GuestEntry]
    
    /// Export metadata
    public let exportedAt: Date
    
    /// Export version for compatibility
    public let version: String
    
    /// Optional user notes about the export
    public let notes: String?
    
    public init(
        session: GuestSession,
        metrics: [GuestMetric],
        entries: [GuestEntry],
        exportedAt: Date = Date(),
        version: String = "1.0",
        notes: String? = nil
    ) {
        self.session = session
        self.metrics = metrics
        self.entries = entries
        self.exportedAt = exportedAt
        self.version = version
        self.notes = notes
    }
    
    /// Total number of data points
    public var totalDataPoints: Int {
        return entries.count
    }
    
    /// Date range covered by the data
    public var dateRange: (start: Date, end: Date)? {
        guard !entries.isEmpty else { return nil }
        let sortedEntries = entries.sorted { $0.recordedAt < $1.recordedAt }
        return (start: sortedEntries.first!.recordedAt, end: sortedEntries.last!.recordedAt)
    }
    
    /// Summary of metrics by type
    public var metricsSummary: [MetricType: Int] {
        return Dictionary(
            grouping: metrics,
            by: { $0.type }
        ).mapValues { $0.count }
    }
}

/// Storage usage information
public struct StorageUsage: Codable, Equatable {
    /// Total size in bytes
    public let totalSize: Int64
    
    /// Size breakdown by data type
    public let sessionSize: Int64
    public let metricsSize: Int64
    public let entriesSize: Int64
    
    /// Number of records
    public let sessionCount: Int
    public let metricsCount: Int
    public let entriesCount: Int
    
    /// Database file size
    public let databaseFileSize: Int64
    
    public init(
        totalSize: Int64,
        sessionSize: Int64,
        metricsSize: Int64,
        entriesSize: Int64,
        sessionCount: Int,
        metricsCount: Int,
        entriesCount: Int,
        databaseFileSize: Int64
    ) {
        self.totalSize = totalSize
        self.sessionSize = sessionSize
        self.metricsSize = metricsSize
        self.entriesSize = entriesSize
        self.sessionCount = sessionCount
        self.metricsCount = metricsCount
        self.entriesCount = entriesCount
        self.databaseFileSize = databaseFileSize
    }
    
    /// Human-readable total size string
    public var formattedTotalSize: String {
        return ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
    
    /// Human-readable database file size string
    public var formattedDatabaseSize: String {
        return ByteCountFormatter.string(fromByteCount: databaseFileSize, countStyle: .file)
    }
}

// MARK: - Repository Errors

/// Errors that can occur during repository operations
public enum GuestRepositoryError: LocalizedError, Equatable {
    case noActiveSession
    case sessionExpired(GuestSession)
    case metricNotFound(String)
    case entryNotFound(String)
    case validationFailed(String)
    case duplicateMetric(String)
    case databaseError(String)
    case exportFailed(String)
    case importFailed(String)
    case storageOptimizationFailed(String)
    
    public var errorDescription: String? {
        switch self {
        case .noActiveSession:
            return "No active guest session found"
        case .sessionExpired(let session):
            return "Guest session expired on \(DateFormatter.mediumDate.string(from: session.expirationDate))"
        case .metricNotFound(let id):
            return "Metric with ID '\(id)' not found"
        case .entryNotFound(let id):
            return "Entry with ID '\(id)' not found"
        case .validationFailed(let message):
            return "Validation failed: \(message)"
        case .duplicateMetric(let name):
            return "A metric named '\(name)' already exists"
        case .databaseError(let message):
            return "Database error: \(message)"
        case .exportFailed(let message):
            return "Export failed: \(message)"
        case .importFailed(let message):
            return "Import failed: \(message)"
        case .storageOptimizationFailed(let message):
            return "Storage optimization failed: \(message)"
        }
    }
    
    public var recoverySuggestion: String? {
        switch self {
        case .noActiveSession:
            return "Initialize a new guest session to continue"
        case .sessionExpired:
            return "Start a new session or migrate data to a user account"
        case .metricNotFound, .entryNotFound:
            return "Check that the ID is correct and the item exists"
        case .validationFailed:
            return "Verify the data meets all requirements and try again"
        case .duplicateMetric:
            return "Choose a different name or update the existing metric"
        case .databaseError, .exportFailed, .importFailed, .storageOptimizationFailed:
            return "Try the operation again or restart the app"
        }
    }
}

// MARK: - Date Formatter Extension

private extension DateFormatter {
    static let mediumDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}