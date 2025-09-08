//
//  GuestRepository.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright by 2024 mLog. All rights reserved.
//

import Foundation
import Combine
import SQLite

/// Concrete implementation of GuestRepositoryProtocol using SQLite
@MainActor
public final class GuestRepository: ObservableObject, GuestRepositoryProtocol {
    
    // MARK: - Dependencies
    
    private let databaseManager: SQLiteManager
    
    private let logger: Logger
    
    // MARK: - Published Properties for Reactive UI
    
    @Published private var _currentSession: GuestSession?
    @Published private var _metrics: [GuestMetric] = []
    @Published private var _entries: [GuestEntry] = []
    @Published private var _sessionStatus: SessionStatus = .none
    
    // MARK: - Combine Publishers
    
    public var currentSession: AnyPublisher<GuestSession?, Never> {
        $_currentSession.eraseToAnyPublisher()
    }
    
    public var metrics: AnyPublisher<[GuestMetric], Never> {
        $_metrics.eraseToAnyPublisher()
    }
    
    public var entries: AnyPublisher<[GuestEntry], Never> {
        $_entries.eraseToAnyPublisher()
    }
    
    public var sessionStatus: AnyPublisher<SessionStatus, Never> {
        $_sessionStatus.eraseToAnyPublisher()
    }
    
    // MARK: - Private Properties
    
    private var cancellables = Set<AnyCancellable>()
    private let sessionCheckTimer: Timer.TimerPublisher
    private var sessionCheckCancellable: AnyCancellable?
    
    // Note: Now using raw SQL queries instead of SQLite.swift ORM
    
    // MARK: - Initialization
    
    public init(
        databaseManager: SQLiteManager,
        logger: Logger = Logger.shared
    ) {
        self.databaseManager = databaseManager
        self.logger = logger
        
        // Create timer for periodic session status checks
        self.sessionCheckTimer = Timer.publish(every: 300, on: .main, in: .common) // Check every 5 minutes
        
        setupReactiveBindings()
        startPeriodicSessionCheck()
        
        // Perform initial data load and cleanup
        Task {
            await performInitialSetup()
        }
    }
    
    deinit {
        sessionCheckCancellable?.cancel()
        cancellables.removeAll()
    }
    
    // MARK: - Setup Methods
    
    private func setupReactiveBindings() {
        // Update session status when current session changes
        $_currentSession
            .map { session in
                guard let session = session else { return SessionStatus.none }
                
                if session.isExpired {
                    return .expired(session)
                } else if session.isExpiringSoon {
                    return .expiring(session, daysLeft: session.daysUntilExpiration)
                } else {
                    return .active(session)
                }
            }
            .assign(to: &$_sessionStatus)
    }
    
    private func startPeriodicSessionCheck() {
        sessionCheckCancellable = sessionCheckTimer
            .autoconnect()
            .sink { [weak self] _ in
                Task { @MainActor in
                    await self?.checkSessionStatus()
                }
            }
    }
    
    private func performInitialSetup() async {
        do {
            // Clean up any expired data
            let cleanedSessions = try await cleanupExpiredData()
            if cleanedSessions > 0 {
                logger.info("Cleaned up \(cleanedSessions) expired sessions")
            }
            
            // Load current session if exists
            let session = try await getCurrentSession()
            _currentSession = session
            
            // Load data for current session
            if session != nil {
                await refreshData()
            }
            
            logger.info("GuestRepository initialized successfully")
            
        } catch {
            logger.error("Failed to initialize GuestRepository: \(error)")
        }
    }
    
    private func checkSessionStatus() async {
        guard let session = _currentSession else { return }
        
        // Check if session status changed
        let newStatus: SessionStatus
        if session.isExpired {
            newStatus = .expired(session)
        } else if session.isExpiringSoon {
            newStatus = .expiring(session, daysLeft: session.daysUntilExpiration)
        } else {
            newStatus = .active(session)
        }
        
        if _sessionStatus != newStatus {
            _sessionStatus = newStatus
            logger.info("Session status changed: \(newStatus)")
        }
    }
    
    private func refreshData() async {
        guard let session = _currentSession else {
            _metrics = []
            _entries = []
            return
        }
        
        do {
            // Load metrics and entries for current session
            let metrics = try await getMetrics(includeInactive: false)
            let entries = try await getEntries(limit: nil, offset: 0)
            
            _metrics = metrics
            _entries = entries
            
        } catch {
            logger.error("Failed to refresh data: \(error)")
        }
    }
    
    // MARK: - Session Management
    
    public func initializeSession() async throws -> GuestSession {
        // Check if we already have an active session
        if let existingSession = try await getCurrentSession() {
            if !existingSession.isExpired {
                _currentSession = existingSession
                await refreshData()
                return existingSession
            } else {
                // Clean up expired session
                try await endCurrentSession()
            }
        }
        
        // Create new session
        let newSession = GuestSession()
        
        let db = try databaseManager.getConnection()
        do {
            let values = newSession.toDatabaseValues()
            let statement = "INSERT OR REPLACE INTO guest_sessions (id, created_at, last_accessed_at, retention_days) VALUES (?, ?, ?, ?)"
            let _: Any = try (db as SQLite.Connection).run(statement, values["id"] as! String, Int64(values["created_at"] as! Double), Int64(values["last_accessed_at"] as! Double), values["retention_days"] as! Int)
        }
        
        // Create default metrics for new session
        let defaultMetrics = createDefaultMetrics(for: newSession)
        _ = try await createMetrics(defaultMetrics)
        
        _currentSession = newSession
        await refreshData()
        
        logger.info("Initialized new guest session: \(newSession.id)")
        return newSession
    }
    
    public func getCurrentSession() async throws -> GuestSession? {
        return try databaseManager.execute { db in
            let statement = "SELECT * FROM guest_sessions ORDER BY created_at DESC LIMIT 1"
            
            for row in try db.prepare(statement) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "created_at": row[1] as! Double,
                    "last_accessed_at": row[2] as! Double,
                    "retention_days": row[3] as! Int
                ]
                let session = try GuestSession.fromDatabaseValues(values)
                
                // Only return non-expired sessions
                return session.isExpired ? nil : session
            }
            
            return nil
        }
    }
    
    public func extendSession(_ session: GuestSession) async throws -> GuestSession {
        let extendedSession = GuestSession(
            id: session.id,
            createdAt: Date(), // Reset creation date to extend expiration
            lastAccessedAt: Date(),
            retentionDays: session.retentionDays
        )
        
        let db = try databaseManager.getConnection()
        do {
            let values = extendedSession.toDatabaseValues()
            let statement = "UPDATE guest_sessions SET created_at = ?, last_accessed_at = ?, retention_days = ? WHERE id = ?"
            let _: Any = try (db as SQLite.Connection).run(statement, Int64(values["created_at"] as! Double), Int64(values["last_accessed_at"] as! Double), values["retention_days"] as! Int, values["id"] as! String)
        }
        
        _currentSession = extendedSession
        logger.info("Extended session: \(session.id)")
        
        return extendedSession
    }
    
    public func endCurrentSession() async throws {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        let db = try databaseManager.getConnection()
        do {
            // Delete session and all associated data
            // First delete entries for all metrics in this session
            try db.run("DELETE FROM guest_entries WHERE metric_id IN (SELECT id FROM guest_metrics WHERE session_id = ?)", session.id)
            try db.run("DELETE FROM guest_metrics WHERE session_id = ?", session.id)
            try db.run("DELETE FROM guest_sessions WHERE id = ?", session.id)
        }
        
        _currentSession = nil
        _metrics = []
        _entries = []
        
        logger.info("Ended session: \(session.id)")
    }
    
    // MARK: - Default Metrics Creation
    
    private func createDefaultMetrics(for session: GuestSession) -> [GuestMetric] {
        return [
            GuestMetric(
                name: "Mood",
                description: "How are you feeling today?",
                type: .scale,
                configuration: ScaleConfiguration(
                    minimumValue: 1,
                    maximumValue: 10,
                    labels: ["Terrible", "Very Bad", "Bad", "Poor", "OK", "Good", "Pretty Good", "Great", "Excellent", "Perfect"]
                ),
                displayOrder: 0,
                colorHex: "#FF6B6B",
                iconName: "face.smiling"
            ),
            GuestMetric(
                name: "Energy Level",
                description: "Your energy level throughout the day",
                type: .scale,
                configuration: ScaleConfiguration(
                    minimumValue: 1,
                    maximumValue: 5,
                    labels: ["Exhausted", "Low", "Moderate", "High", "Energized"]
                ),
                displayOrder: 1,
                colorHex: "#4ECDC4",
                iconName: "bolt"
            ),
            GuestMetric(
                name: "Water Intake",
                description: "Glasses of water consumed",
                type: .numeric,
                configuration: NumericConfiguration(
                    unit: "glasses",
                    minimumValue: 0,
                    maximumValue: 20,
                    allowsDecimals: false
                ),
                displayOrder: 2,
                colorHex: "#45B7D1",
                iconName: "drop"
            ),
            GuestMetric(
                name: "Exercise",
                description: "Did you exercise today?",
                type: .boolean,
                configuration: BooleanConfiguration(
                    trueLabel: "Exercised",
                    falseLabel: "No Exercise"
                ),
                displayOrder: 3,
                colorHex: "#96CEB4",
                iconName: "figure.run"
            ),
            GuestMetric(
                name: "Sleep Duration",
                description: "How long did you sleep?",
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
        ]
    }
    
    // MARK: - Metric Management
    
    public func createMetric(_ metric: GuestMetric) async throws -> GuestMetric {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        if session.isExpired {
            throw GuestRepositoryError.sessionExpired(session)
        }
        
        try metric.validate()
        
        // Check for duplicate name
        let existingMetrics = try await getMetrics(includeInactive: true)
        if existingMetrics.contains(where: { $0.name == metric.name }) {
            throw GuestRepositoryError.duplicateMetric(metric.name)
        }
        
        let createdMetric = try databaseManager.transaction { db in
            var values = metric.toDatabaseValues()
            values["session_id"] = session.id
            
            let statement = """
                INSERT OR REPLACE INTO guest_metrics 
                (id, session_id, name, description, type, configuration, display_order, is_active, created_at) 
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """
            
            let description = values["description"] as? String
            let configData = (values["configuration"] as! Data).datatypeValue
            let _: Any = try (db as SQLite.Connection).run(statement, 
                      values["id"] as! String,
                      values["session_id"] as! String,
                      values["name"] as! String,
                      description,
                      values["type"] as! String,
                      configData,
                      values["display_order"] as! Int,
                      values["is_active"] as! Bool ? 1 : 0,
                      Int64(values["created_at"] as! Double)
            )
            
            return metric
        }
        
        // Update local cache
        _metrics.append(createdMetric)
        _metrics.sort { $0.displayOrder < $1.displayOrder }
        
        logger.info("Created metric: \(metric.name)")
        return createdMetric
    }
    
    public func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        try metric.validate()
        
        let updatedMetric = metric.touching()
        
        let db = try databaseManager.getConnection() as SQLite.Connection
        do {
            let values = updatedMetric.toDatabaseValues()
            
            let statement = """
                UPDATE guest_metrics 
                SET name = ?, description = ?, type = ?, configuration = ?, display_order = ?, is_active = ?, created_at = ?
                WHERE id = ?
            """
            
            let description = values["description"] as? String
            try db.run(statement,
                      values["name"] as! String,
                      description,
                      values["type"] as! String,
                      (values["configuration"] as! Data).datatypeValue,
                      values["display_order"] as! Int,
                      values["is_active"] as! Bool,
                      Int64(values["created_at"] as! Double),
                      values["id"] as! String)
            let changes = (db as SQLite.Connection).changes
            
            if changes == 0 {
                throw GuestRepositoryError.metricNotFound(metric.id)
            }
        }
        
        // Update local cache
        if let index = _metrics.firstIndex(where: { $0.id == metric.id }) {
            _metrics[index] = updatedMetric
            _metrics.sort { $0.displayOrder < $1.displayOrder }
        }
        
        logger.info("Updated metric: \(metric.name)")
        return updatedMetric
    }
    
    public func deleteMetric(_ metricId: String) async throws {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        let db = try databaseManager.getConnection()
        do {
            // Delete all entries for this metric first
            try db.run("DELETE FROM guest_entries WHERE metric_id = ?", metricId)
            
            // Delete the metric
            try db.run("DELETE FROM guest_metrics WHERE id = ?", metricId)
            
            if db.changes == 0 {
                throw GuestRepositoryError.metricNotFound(metricId)
            }
        }
        
        // Update local cache
        _metrics.removeAll { $0.id == metricId }
        _entries.removeAll { $0.metricId == metricId }
        
        logger.info("Deleted metric: \(metricId)")
    }
    
    public func getMetric(id: String) async throws -> GuestMetric? {
        return try databaseManager.execute { db in
            let statement = "SELECT * FROM guest_metrics WHERE id = ?"
            
            for row in try db.prepare(statement, id) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "session_id": row[1] as! String,
                    "name": row[2] as! String,
                    "description": row[3] is NSNull ? nil : row[3] as? String,
                    "type": row[4] as! String,
                    "configuration": Data((row[5] as! Blob).bytes),
                    "display_order": row[6] as! Int,
                    "is_active": (row[7] as! Int) == 1,
                    "created_at": row[8] as! Double
                ]
                return try GuestMetric.fromDatabaseValues(values)
            }
            
            return nil
        }
    }
    
    public func getMetrics(includeInactive: Bool = false) async throws -> [GuestMetric] {
        guard let session = _currentSession else {
            return []
        }
        
        return try databaseManager.execute { db in
            var metrics: [GuestMetric] = []
            if !includeInactive {
                let statement = "SELECT * FROM guest_metrics WHERE session_id = ? AND is_active = ? ORDER BY display_order ASC"
                for row in try db.prepare(statement, session.id, true) {
                    let values: [String: Any] = [
                        "id": row[0] as! String,
                        "session_id": row[1] as! String,
                        "name": row[2] as! String,
                        "description": row[3] is NSNull ? nil : row[3] as? String,
                        "type": row[4] as! String,
                        "configuration": Data((row[5] as! Blob).bytes),
                        "display_order": row[6] as! Int,
                        "is_active": (row[7] as! Int) == 1,
                        "created_at": row[8] as! Double
                    ]
                    let metric = try GuestMetric.fromDatabaseValues(values)
                    metrics.append(metric)
                }
            } else {
                let statement = "SELECT * FROM guest_metrics WHERE session_id = ? ORDER BY display_order ASC"
                for row in try db.prepare(statement, session.id) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "session_id": row[1] as! String,
                    "name": row[2] as! String,
                    "description": row[3] is NSNull ? nil : row[3] as? String,
                    "type": row[4] as! String,
                    "configuration": Data((row[5] as! Blob).bytes),
                    "display_order": row[6] as! Int,
                    "is_active": (row[7] as! Int) == 1,
                    "created_at": row[8] as! Double
                ]
                let metric = try GuestMetric.fromDatabaseValues(values)
                metrics.append(metric)
                }
            }
            
            return metrics
        }
    }
    
    public func getMetrics(ofType type: MetricType, includeInactive: Bool = false) async throws -> [GuestMetric] {
        let allMetrics = try await getMetrics(includeInactive: includeInactive)
        return allMetrics.filter { $0.type == type }
    }
    
    public func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        if session.isExpired {
            throw GuestRepositoryError.sessionExpired(session)
        }
        
        // Validate all metrics first
        for metric in metrics {
            try metric.validate()
        }
        
        let db = try databaseManager.getConnection()
        var createdMetrics: [GuestMetric] = []
        do {
            
            for metric in metrics {
                let values = metric.toDatabaseValues()
                
                let statement = """
                    INSERT OR REPLACE INTO guest_metrics 
                    (id, session_id, name, description, type, configuration, display_order, is_active, created_at) 
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """
                
                let description = values["description"] as? String
                let _: Any = try (db as SQLite.Connection).run(statement, 
                          values["id"] as! String,
                          session.id,
                          values["name"] as! String,
                          description,
                          values["type"] as! String,
                          (values["configuration"] as! Data).datatypeValue,
                          values["display_order"] as! Int,
                          values["is_active"] as! Bool,
                          Int64(values["created_at"] as! Double)
                )
                
                createdMetrics.append(metric)
            }
        }
        
        // Update local cache
        _metrics.append(contentsOf: createdMetrics)
        _metrics.sort { $0.displayOrder < $1.displayOrder }
        
        logger.info("Created \(metrics.count) metrics")
        return createdMetrics
    }
    
    // MARK: - Entry Management
    
    public func logEntry(_ entry: GuestEntry, validateValue: Bool = true) async throws -> GuestEntry {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        if session.isExpired {
            throw GuestRepositoryError.sessionExpired(session)
        }
        
        // Validate entry
        try entry.validate()
        
        // Validate value against metric configuration if requested
        if validateValue {
            guard let metric = try await getMetric(id: entry.metricId) else {
                throw GuestRepositoryError.metricNotFound(entry.metricId)
            }
            
            try metric.validateValue(entry.value.rawValue)
        }
        
        let db = try databaseManager.getConnection()
        let values = entry.toDatabaseValues()
        
        let statement = """
            INSERT OR REPLACE INTO guest_entries 
            (id, metric_id, value, notes, logged_at, created_at) 
            VALUES (?, ?, ?, ?, ?, ?)
        """
        
        let notes = values["notes"] as? String
        let _: Any = try (db as SQLite.Connection).run(statement,
                  values["id"] as! String,
                  values["metric_id"] as! String,
                  (values["value"] as! Data).datatypeValue,
                  notes,
                  Int64(values["logged_at"] as! Double),
                  Int64(values["created_at"] as! Double)
        )
        
        let createdEntry = entry
        
        // Update local cache
        _entries.append(createdEntry)
        _entries.sort { $0.recordedAt > $1.recordedAt } // Newest first
        
        // Update session last access time
        if let currentSession = _currentSession {
            let updatedSession = currentSession.updatingLastAccess()
            try await updateSessionLastAccess(updatedSession)
        }
        
        logger.info("Logged entry for metric: \(entry.metricId)")
        return createdEntry
    }
    
    public func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        try entry.validate()
        
        let db = try databaseManager.getConnection()
        do {
            let values = entry.toDatabaseValues()
            
            let statement = """
                UPDATE guest_entries 
                SET metric_id = ?, value = ?, notes = ?, logged_at = ?, created_at = ?
                WHERE id = ?
            """
            
            let notes = values["notes"] as? String
            let _: Any = try (db as SQLite.Connection).run(statement,
                                   values["metric_id"] as! String,
                                   (values["value"] as! Data).datatypeValue,
                                   notes,
                                   Int64(values["logged_at"] as! Double),
                                   Int64(values["created_at"] as! Double),
                                   values["id"] as! String)
            let changes = (db as SQLite.Connection).changes
            
            if changes == 0 {
                throw GuestRepositoryError.entryNotFound(entry.id)
            }
        }
        
        // Update local cache
        if let index = _entries.firstIndex(where: { $0.id == entry.id }) {
            _entries[index] = entry
            _entries.sort { $0.recordedAt > $1.recordedAt }
        }
        
        logger.info("Updated entry: \(entry.id)")
        return entry
    }
    
    public func deleteEntry(_ entryId: String) async throws {
        let db = try databaseManager.getConnection()
        do {
            try db.run("DELETE FROM guest_entries WHERE id = ?", entryId)
            
            if db.changes == 0 {
                throw GuestRepositoryError.entryNotFound(entryId)
            }
        }
        
        // Update local cache
        _entries.removeAll { $0.id == entryId }
        
        logger.info("Deleted entry: \(entryId)")
    }
    
    public func getEntry(id: String) async throws -> GuestEntry? {
        return try databaseManager.execute { db in
            let statement = "SELECT * FROM guest_entries WHERE id = ?"
            
            for row in try db.prepare(statement, id) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "metric_id": row[1] as! String,
                    "value": Data((row[2] as! Blob).bytes),
                    "notes": row[3] is NSNull ? nil : row[3] as? String,
                    "logged_at": row[4] as! Double,
                    "created_at": row[5] as! Double
                ]
                return try GuestEntry.fromDatabaseValues(values)
            }
            
            return nil
        }
    }
    
    public func getEntries(limit: Int? = nil, offset: Int = 0) async throws -> [GuestEntry] {
        guard let session = _currentSession else {
            return []
        }
        
        return try databaseManager.execute { db in
            var statement = "SELECT * FROM guest_entries WHERE metric_id IN (SELECT id FROM guest_metrics WHERE session_id = ?) ORDER BY logged_at DESC"
            var params: [Any] = [session.id]
            
            if let limit = limit {
                statement += " LIMIT ?"
                params.append(limit)
                if offset > 0 {
                    statement += " OFFSET ?"
                    params.append(offset)
                }
            }
            
            var entries: [GuestEntry] = []
            let bindingParams = params.map { param -> Binding? in
                return param as? Binding
            }
            for row in try db.prepare(statement, bindingParams) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "metric_id": row[1] as! String,
                    "value": Data((row[2] as! Blob).bytes),
                    "notes": row[3] is NSNull ? nil : row[3] as? String,
                    "logged_at": row[4] as! Double,
                    "created_at": row[5] as! Double
                ]
                let entry = try GuestEntry.fromDatabaseValues(values)
                entries.append(entry)
            }
            
            return entries
        }
    }
    
    public func getEntries(forMetric metricId: String, limit: Int? = nil, offset: Int = 0) async throws -> [GuestEntry] {
        return try databaseManager.execute { db in
            var statement = "SELECT * FROM guest_entries WHERE metric_id = ? ORDER BY logged_at DESC"
            var params: [Any] = [metricId]
            
            if let limit = limit {
                statement += " LIMIT ?"
                params.append(limit)
                if offset > 0 {
                    statement += " OFFSET ?"
                    params.append(offset)
                }
            }
            
            var entries: [GuestEntry] = []
            let bindingParams = params.map { param -> Binding? in
                return param as? Binding
            }
            for row in try db.prepare(statement, bindingParams) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "metric_id": row[1] as! String,
                    "value": Data((row[2] as! Blob).bytes),
                    "notes": row[3] is NSNull ? nil : row[3] as? String,
                    "logged_at": row[4] as! Double,
                    "created_at": row[5] as! Double
                ]
                let entry = try GuestEntry.fromDatabaseValues(values)
                entries.append(entry)
            }
            
            return entries
        }
    }
    
    public func getEntries(from startDate: Date, to endDate: Date, metricId: String? = nil) async throws -> [GuestEntry] {
        guard let session = _currentSession else {
            return []
        }
        
        return try databaseManager.execute { db in
            var statement = "SELECT * FROM guest_entries WHERE metric_id IN (SELECT id FROM guest_metrics WHERE session_id = ?) AND logged_at >= ? AND logged_at <= ?"
            var params: [Any] = [session.id, startDate.timeIntervalSince1970, endDate.timeIntervalSince1970]
            
            if let metricId = metricId {
                statement += " AND metric_id = ?"
                params.append(metricId)
            }
            
            statement += " ORDER BY logged_at DESC"
            
            var entries: [GuestEntry] = []
            let bindingParams = params.map { param -> Binding? in
                return param as? Binding
            }
            for row in try db.prepare(statement, bindingParams) {
                let values: [String: Any] = [
                    "id": row[0] as! String,
                    "metric_id": row[1] as! String,
                    "value": Data((row[2] as! Blob).bytes),
                    "notes": row[3] is NSNull ? nil : row[3] as? String,
                    "logged_at": row[4] as! Double,
                    "created_at": row[5] as! Double
                ]
                let entry = try GuestEntry.fromDatabaseValues(values)
                entries.append(entry)
            }
            
            return entries
        }
    }
    
    public func logEntries(_ entries: [GuestEntry], validateValues: Bool = true) async throws -> [GuestEntry] {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        if session.isExpired {
            throw GuestRepositoryError.sessionExpired(session)
        }
        
        // Validate all entries first
        for entry in entries {
            try entry.validate()
            
            if validateValues {
                guard let metric = try await getMetric(id: entry.metricId) else {
                    throw GuestRepositoryError.metricNotFound(entry.metricId)
                }
                try metric.validateValue(entry.value.rawValue)
            }
        }
        
        let db = try databaseManager.getConnection()
        var createdEntries: [GuestEntry] = []
        do {
            
            let statement = """
                INSERT OR REPLACE INTO guest_entries 
                (id, metric_id, value, notes, logged_at, created_at) 
                VALUES (?, ?, ?, ?, ?, ?)
            """
            
            for entry in entries {
                let values = entry.toDatabaseValues()
                
                let notes = values["notes"] as? String
                let _: Any = try (db as SQLite.Connection).run(statement,
                          values["id"] as! String,
                          values["metric_id"] as! String,
                          (values["value"] as! Data).datatypeValue,
                          notes,
                          Int64(values["logged_at"] as! Double),
                          Int64(values["created_at"] as! Double)
                )
                createdEntries.append(entry)
            }
        }
        
        // Update local cache
        _entries.append(contentsOf: createdEntries)
        _entries.sort { $0.recordedAt > $1.recordedAt }
        
        // Update session last access time
        if let currentSession = _currentSession {
            let updatedSession = currentSession.updatingLastAccess()
            try await updateSessionLastAccess(updatedSession)
        }
        
        logger.info("Logged \(entries.count) entries")
        return createdEntries
    }
    
    public func deleteEntries(_ entryIds: [String]) async throws {
        let db = try databaseManager.getConnection()
        do {
            for entryId in entryIds {
                try db.run("DELETE FROM guest_entries WHERE id = ?", entryId)
            }
        }
        
        // Update local cache
        _entries.removeAll { entryIds.contains($0.id) }
        
        logger.info("Deleted \(entryIds.count) entries")
    }
    
    // MARK: - Data Export
    
    public func exportGuestData() async throws -> GuestDataExport {
        guard let session = _currentSession else {
            throw GuestRepositoryError.noActiveSession
        }
        
        let metrics = try await getMetrics(includeInactive: true)
        let entries = try await getEntries(limit: nil, offset: 0)
        
        let export = GuestDataExport(
            session: session,
            metrics: metrics,
            entries: entries
        )
        
        logger.info("Exported guest data: \(export.totalDataPoints) entries, \(metrics.count) metrics")
        return export
    }
    
    public func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool = false) async throws {
        if overwriteExisting && _currentSession != nil {
            try await endCurrentSession()
        } else if _currentSession != nil {
            throw GuestRepositoryError.importFailed("Active session exists. Set overwriteExisting=true to replace.")
        }
        
        let db = try databaseManager.getConnection()
        do {
            // Import session
            let sessionValues = export.session.toDatabaseValues()
            let sessionStatement = "INSERT OR REPLACE INTO guest_sessions (id, created_at, last_accessed_at, retention_days) VALUES (?, ?, ?, ?)"
            try db.run(sessionStatement, 
                      sessionValues["id"] as! String, 
                      Int64(sessionValues["created_at"] as! Double), 
                      Int64(sessionValues["last_accessed_at"] as! Double), 
                      sessionValues["retention_days"] as! Int)
            
            // Import metrics
            let metricStatement = """
                INSERT OR REPLACE INTO guest_metrics 
                (id, session_id, name, description, type, configuration, display_order, is_active, created_at) 
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """
            
            for metric in export.metrics {
                let values = metric.toDatabaseValues()
                
                let description = values["description"] as? String
                let _: Any = try (db as SQLite.Connection).run(metricStatement,
                          values["id"] as! String,
                          export.session.id,
                          values["name"] as! String,
                          description,
                          values["type"] as! String,
                          (values["configuration"] as! Data).datatypeValue,
                          values["display_order"] as! Int,
                          values["is_active"] as! Bool,
                          Int64(values["created_at"] as! Double)
                )
            }
            
            // Import entries
            let entryStatement = """
                INSERT OR REPLACE INTO guest_entries 
                (id, metric_id, value, notes, logged_at, created_at) 
                VALUES (?, ?, ?, ?, ?, ?)
            """
            
            for entry in export.entries {
                let values = entry.toDatabaseValues()
                
                let notes = values["notes"] as? String
                let _: Any = try (db as SQLite.Connection).run(entryStatement,
                          values["id"] as! String,
                          values["metric_id"] as! String,
                          (values["value"] as! Data).datatypeValue,
                          notes,
                          Int64(values["logged_at"] as! Double),
                          Int64(values["created_at"] as! Double)
                )
            }
        }
        
        _currentSession = export.session
        await refreshData()
        
        logger.info("Imported guest data: \(export.totalDataPoints) entries, \(export.metrics.count) metrics")
    }
    
    // MARK: - Analytics and Insights
    
    public func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int {
        return try databaseManager.execute { db in
            let statement = "SELECT COUNT(*) FROM guest_entries WHERE metric_id = ? AND logged_at >= ? AND logged_at <= ?"
            
            return try db.scalar(statement, metricId, startDate.timeIntervalSince1970, endDate.timeIntervalSince1970) as! Int
        }
    }
    
    public func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? {
        let entries = try await getEntries(from: startDate, to: endDate, metricId: metricId)
        let numericValues = entries.compactMap { $0.value.numericValue }
        
        guard !numericValues.isEmpty else { return nil }
        
        let sum = numericValues.reduce(0, +)
        return sum / Double(numericValues.count)
    }
    
    public func getLatestEntries() async throws -> [String: GuestEntry] {
        let metrics = try await getMetrics(includeInactive: false)
        var latestEntries: [String: GuestEntry] = [:]
        
        for metric in metrics {
            let entries = try await getEntries(forMetric: metric.id, limit: 1, offset: 0)
            if let latestEntry = entries.first {
                latestEntries[metric.id] = latestEntry
            }
        }
        
        return latestEntries
    }
    
    // MARK: - Data Retention and Cleanup
    
    public func cleanupExpiredData() async throws -> Int {
        return try databaseManager.transaction { db in
            let currentTime = Date().timeIntervalSince1970
            
            // Find expired sessions
            let expiredSessionsStatement = "SELECT id FROM guest_sessions WHERE (created_at + (retention_days * 86400)) < ?"
            
            var expiredSessionIds: [String] = []
            for row in try db.prepare(expiredSessionsStatement, currentTime) {
                expiredSessionIds.append(row[0] as! String)
            }
            
            // Delete entries for expired sessions
            for sessionId in expiredSessionIds {
                try db.run("DELETE FROM guest_entries WHERE metric_id IN (SELECT id FROM guest_metrics WHERE session_id = ?)", sessionId)
                try db.run("DELETE FROM guest_metrics WHERE session_id = ?", sessionId)
            }
            
            // Delete expired sessions
            try db.run("DELETE FROM guest_sessions WHERE (created_at + (retention_days * 86400)) < ?", currentTime)
            
            return db.changes
        }
    }
    
    public func getStorageUsage() async throws -> StorageUsage {
        return try databaseManager.execute { db in
            let sessionCount = try db.scalar("SELECT COUNT(*) FROM guest_sessions") as! Int
            let metricsCount = try db.scalar("SELECT COUNT(*) FROM guest_metrics") as! Int
            let entriesCount = try db.scalar("SELECT COUNT(*) FROM guest_entries") as! Int
            
            // Get database file size
            let databaseFileSize = self.databaseManager.getDatabaseSize()
            
            // Estimate sizes (these are approximations)
            let sessionSize = Int64(sessionCount * 200) // ~200 bytes per session
            let metricsSize = Int64(metricsCount * 500) // ~500 bytes per metric
            let entriesSize = Int64(entriesCount * 300) // ~300 bytes per entry
            let totalSize = sessionSize + metricsSize + entriesSize
            
            return StorageUsage(
                totalSize: totalSize,
                sessionSize: sessionSize,
                metricsSize: metricsSize,
                entriesSize: entriesSize,
                sessionCount: sessionCount,
                metricsCount: metricsCount,
                entriesCount: entriesCount,
                databaseFileSize: databaseFileSize
            )
        }
    }
    
    public func optimizeStorage() async throws {
        let db = try databaseManager.getConnection()
        do {
            // Run VACUUM to reclaim space
            try db.run("VACUUM")
            
            // Reindex for better performance
            try db.run("REINDEX")
        }
        
        logger.info("Storage optimization completed")
    }
    
    // MARK: - Private Helper Methods
    
    private func updateSessionLastAccess(_ session: GuestSession) async throws {
        let db = try databaseManager.getConnection()
        do {
            let statement = "UPDATE guest_sessions SET last_accessed_at = ? WHERE id = ?"
            let _: Any = try (db as SQLite.Connection).run(statement, Int64(session.lastAccessedAt.timeIntervalSince1970), session.id)
        }
        
        _currentSession = session
    }
}
