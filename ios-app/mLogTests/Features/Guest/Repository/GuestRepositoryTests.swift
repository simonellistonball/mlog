//
//  GuestRepositoryTests.swift
//  mLogTests
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import XCTest
import Combine
@testable import mLog

@MainActor
final class GuestRepositoryTests: XCTestCase {
    
    // MARK: - Test Properties
    
    private var repository: GuestRepository!
    private var mockDatabaseManager: MockSQLiteManager!
    private var mockLogger: MockLogger!
    private var cancellables: Set<AnyCancellable>!
    
    // Test data
    private let testSessionId = "test-session-123"
    private let testMetricId = "test-metric-456"
    private let testEntryId = "test-entry-789"
    
    override func setUp() async throws {
        try await super.setUp()
        
        mockDatabaseManager = MockSQLiteManager()
        mockLogger = MockLogger()
        cancellables = Set<AnyCancellable>()
        
        repository = GuestRepository(
            databaseManager: mockDatabaseManager,
            logger: mockLogger
        )
        
        // Wait a moment for async initialization
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
    }
    
    override func tearDown() async throws {
        cancellables?.removeAll()
        repository = nil
        mockDatabaseManager = nil
        mockLogger = nil
        try await super.tearDown()
    }
    
    // MARK: - Session Management Tests
    
    func testInitializeSession() async throws {
        // Test creating new session
        let session = try await repository.initializeSession()
        
        XCTAssertFalse(session.id.isEmpty)
        XCTAssertFalse(session.isExpired)
        XCTAssertEqual(session.retentionDays, 30)
        
        // Verify database operations were called
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Initialized new guest session") })
    }
    
    func testInitializeSessionWithExistingActive() async throws {
        // Setup: Create an existing session
        let existingSession = GuestSession(id: testSessionId)
        mockDatabaseManager.mockSessionData = [existingSession.toDatabaseValues()]
        
        let session = try await repository.initializeSession()
        
        XCTAssertEqual(session.id, testSessionId)
        XCTAssertFalse(mockLogger.loggedMessages.contains { $0.contains("Initialized new guest session") })
    }
    
    func testGetCurrentSession() async throws {
        // Test with no session
        let noSession = try await repository.getCurrentSession()
        XCTAssertNil(noSession)
        
        // Test with active session
        let testSession = GuestSession(id: testSessionId)
        mockDatabaseManager.mockSessionData = [testSession.toDatabaseValues()]
        
        let session = try await repository.getCurrentSession()
        XCTAssertNotNil(session)
        XCTAssertEqual(session?.id, testSessionId)
    }
    
    func testExtendSession() async throws {
        let originalSession = GuestSession(
            id: testSessionId,
            createdAt: Calendar.current.date(byAdding: .day, value: -20, to: Date())!
        )
        
        let extendedSession = try await repository.extendSession(originalSession)
        
        XCTAssertEqual(extendedSession.id, testSessionId)
        XCTAssertTrue(extendedSession.createdAt > originalSession.createdAt)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testEndCurrentSession() async throws {
        // Setup: Initialize session first
        _ = try await repository.initializeSession()
        
        // End the session
        try await repository.endCurrentSession()
        
        // Verify database deletions were called
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Ended session") })
    }
    
    func testEndCurrentSessionWithNoActiveSession() async throws {
        do {
            try await repository.endCurrentSession()
            XCTFail("Should throw noActiveSession error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .noActiveSession)
        }
    }
    
    // MARK: - Metric Management Tests
    
    func testCreateMetric() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let metric = GuestMetric(
            id: testMetricId,
            name: "Test Metric",
            type: .numeric
        )
        
        let createdMetric = try await repository.createMetric(metric)
        
        XCTAssertEqual(createdMetric.id, testMetricId)
        XCTAssertEqual(createdMetric.name, "Test Metric")
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testCreateMetricWithNoActiveSession() async throws {
        let metric = GuestMetric(name: "Test", type: .numeric)
        
        do {
            _ = try await repository.createMetric(metric)
            XCTFail("Should throw noActiveSession error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .noActiveSession)
        }
    }
    
    func testCreateMetricWithExpiredSession() async throws {
        // Setup: Create expired session
        let expiredSession = GuestSession(
            id: testSessionId,
            createdAt: Calendar.current.date(byAdding: .day, value: -35, to: Date())!
        )
        mockDatabaseManager.mockSessionData = [expiredSession.toDatabaseValues()]
        _ = try await repository.getCurrentSession() // This should return nil for expired
        
        let metric = GuestMetric(name: "Test", type: .numeric)
        
        do {
            _ = try await repository.createMetric(metric)
            XCTFail("Should throw noActiveSession error for expired session")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .noActiveSession)
        }
    }
    
    func testCreateDuplicateMetric() async throws {
        // Setup: Initialize session and create first metric
        _ = try await repository.initializeSession()
        
        let existingMetric = GuestMetric(name: "Duplicate", type: .numeric)
        mockDatabaseManager.mockMetricData = [existingMetric.toDatabaseValues()]
        
        let duplicateMetric = GuestMetric(name: "Duplicate", type: .boolean)
        
        do {
            _ = try await repository.createMetric(duplicateMetric)
            XCTFail("Should throw duplicateMetric error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .duplicateMetric("Duplicate"))
        }
    }
    
    func testUpdateMetric() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let metric = GuestMetric(
            id: testMetricId,
            name: "Updated Metric",
            type: .scale
        )
        
        let updatedMetric = try await repository.updateMetric(metric)
        
        XCTAssertEqual(updatedMetric.name, "Updated Metric")
        XCTAssertTrue(updatedMetric.updatedAt >= metric.updatedAt)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testUpdateNonExistentMetric() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        // Mock database to return 0 changes (metric not found)
        mockDatabaseManager.mockUpdateChanges = 0
        
        let metric = GuestMetric(id: "non-existent", name: "Test", type: .numeric)
        
        do {
            _ = try await repository.updateMetric(metric)
            XCTFail("Should throw metricNotFound error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .metricNotFound("non-existent"))
        }
    }
    
    func testDeleteMetric() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        try await repository.deleteMetric(testMetricId)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Deleted metric") })
    }
    
    func testDeleteNonExistentMetric() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        // Mock database to return 0 changes (metric not found)
        mockDatabaseManager.mockUpdateChanges = 0
        
        do {
            try await repository.deleteMetric("non-existent")
            XCTFail("Should throw metricNotFound error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .metricNotFound("non-existent"))
        }
    }
    
    func testGetMetric() async throws {
        let testMetric = GuestMetric(id: testMetricId, name: "Test", type: .numeric)
        mockDatabaseManager.mockMetricData = [testMetric.toDatabaseValues()]
        
        let metric = try await repository.getMetric(id: testMetricId)
        
        XCTAssertNotNil(metric)
        XCTAssertEqual(metric?.id, testMetricId)
        XCTAssertEqual(metric?.name, "Test")
    }
    
    func testGetMetricNotFound() async throws {
        let metric = try await repository.getMetric(id: "non-existent")
        XCTAssertNil(metric)
    }
    
    func testGetMetrics() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let testMetrics = [
            GuestMetric(name: "Active", type: .numeric, isActive: true),
            GuestMetric(name: "Inactive", type: .boolean, isActive: false)
        ]
        mockDatabaseManager.mockMetricData = testMetrics.map { $0.toDatabaseValues() }
        
        let activeMetrics = try await repository.getMetrics(includeInactive: false)
        let allMetrics = try await repository.getMetrics(includeInactive: true)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        // Note: Mock implementation doesn't filter, so we can't test the exact count
        // but we can verify the method was called
    }
    
    func testGetMetricsByType() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let testMetrics = [
            GuestMetric(name: "Numeric1", type: .numeric),
            GuestMetric(name: "Boolean1", type: .boolean),
            GuestMetric(name: "Numeric2", type: .numeric)
        ]
        mockDatabaseManager.mockMetricData = testMetrics.map { $0.toDatabaseValues() }
        
        let numericMetrics = try await repository.getMetrics(ofType: .numeric)
        
        // The filtering happens in the repository, so we can verify the method was called
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testCreateMultipleMetrics() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let metrics = [
            GuestMetric(name: "Metric1", type: .numeric),
            GuestMetric(name: "Metric2", type: .boolean),
            GuestMetric(name: "Metric3", type: .scale)
        ]
        
        let createdMetrics = try await repository.createMetrics(metrics)
        
        XCTAssertEqual(createdMetrics.count, 3)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Created 3 metrics") })
    }
    
    // MARK: - Entry Management Tests
    
    func testLogEntry() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let entry = GuestEntry(
            id: testEntryId,
            metricId: testMetricId,
            value: .numeric(42.0),
            sessionId: testSessionId
        )
        
        let loggedEntry = try await repository.logEntry(entry, validateValue: false)
        
        XCTAssertEqual(loggedEntry.id, testEntryId)
        XCTAssertEqual(loggedEntry.value, .numeric(42.0))
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testLogEntryWithValidation() async throws {
        // Setup: Initialize session and metric
        _ = try await repository.initializeSession()
        
        let metric = GuestMetric(
            id: testMetricId,
            name: "Test",
            type: .numeric,
            configuration: NumericConfiguration(minimumValue: 0, maximumValue: 100)
        )
        mockDatabaseManager.mockMetricData = [metric.toDatabaseValues()]
        
        let validEntry = GuestEntry(
            metricId: testMetricId,
            value: .numeric(50.0),
            sessionId: testSessionId
        )
        
        let invalidEntry = GuestEntry(
            metricId: testMetricId,
            value: .numeric(150.0), // Exceeds maximum
            sessionId: testSessionId
        )
        
        // Valid entry should succeed
        _ = try await repository.logEntry(validEntry, validateValue: true)
        
        // Invalid entry should fail
        do {
            _ = try await repository.logEntry(invalidEntry, validateValue: true)
            XCTFail("Should throw validation error")
        } catch {
            XCTAssertTrue(error is ValidationError)
        }
    }
    
    func testLogEntryWithNoActiveSession() async throws {
        let entry = GuestEntry(
            metricId: testMetricId,
            value: .numeric(42.0),
            sessionId: testSessionId
        )
        
        do {
            _ = try await repository.logEntry(entry)
            XCTFail("Should throw noActiveSession error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .noActiveSession)
        }
    }
    
    func testUpdateEntry() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let entry = GuestEntry(
            id: testEntryId,
            metricId: testMetricId,
            value: .numeric(100.0),
            sessionId: testSessionId
        )
        
        let updatedEntry = try await repository.updateEntry(entry)
        
        XCTAssertEqual(updatedEntry.value, .numeric(100.0))
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testUpdateNonExistentEntry() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        // Mock database to return 0 changes (entry not found)
        mockDatabaseManager.mockUpdateChanges = 0
        
        let entry = GuestEntry(
            id: "non-existent",
            metricId: testMetricId,
            value: .numeric(42.0),
            sessionId: testSessionId
        )
        
        do {
            _ = try await repository.updateEntry(entry)
            XCTFail("Should throw entryNotFound error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .entryNotFound("non-existent"))
        }
    }
    
    func testDeleteEntry() async throws {
        try await repository.deleteEntry(testEntryId)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Deleted entry") })
    }
    
    func testDeleteNonExistentEntry() async throws {
        // Mock database to return 0 changes (entry not found)
        mockDatabaseManager.mockUpdateChanges = 0
        
        do {
            try await repository.deleteEntry("non-existent")
            XCTFail("Should throw entryNotFound error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .entryNotFound("non-existent"))
        }
    }
    
    func testGetEntry() async throws {
        let testEntry = GuestEntry(
            id: testEntryId,
            metricId: testMetricId,
            value: .text("test"),
            sessionId: testSessionId
        )
        mockDatabaseManager.mockEntryData = [testEntry.toDatabaseValues()]
        
        let entry = try await repository.getEntry(id: testEntryId)
        
        XCTAssertNotNil(entry)
        XCTAssertEqual(entry?.id, testEntryId)
    }
    
    func testGetEntries() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let testEntries = [
            GuestEntry(metricId: testMetricId, value: .numeric(1), sessionId: testSessionId),
            GuestEntry(metricId: testMetricId, value: .numeric(2), sessionId: testSessionId)
        ]
        mockDatabaseManager.mockEntryData = testEntries.map { $0.toDatabaseValues() }
        
        let entries = try await repository.getEntries()
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testGetEntriesForMetric() async throws {
        let testEntries = [
            GuestEntry(metricId: testMetricId, value: .numeric(1), sessionId: testSessionId),
            GuestEntry(metricId: "other-metric", value: .numeric(2), sessionId: testSessionId)
        ]
        mockDatabaseManager.mockEntryData = testEntries.map { $0.toDatabaseValues() }
        
        let entries = try await repository.getEntries(forMetric: testMetricId)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testGetEntriesInDateRange() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let startDate = Date()
        let endDate = Calendar.current.date(byAdding: .day, value: 1, to: startDate)!
        
        let entries = try await repository.getEntries(from: startDate, to: endDate)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testLogMultipleEntries() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let entries = [
            GuestEntry(metricId: testMetricId, value: .numeric(1), sessionId: testSessionId),
            GuestEntry(metricId: testMetricId, value: .numeric(2), sessionId: testSessionId)
        ]
        
        let loggedEntries = try await repository.logEntries(entries, validateValues: false)
        
        XCTAssertEqual(loggedEntries.count, 2)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testDeleteMultipleEntries() async throws {
        let entryIds = ["entry1", "entry2", "entry3"]
        
        try await repository.deleteEntries(entryIds)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Deleted 3 entries") })
    }
    
    // MARK: - Data Export Tests
    
    func testExportGuestData() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let testMetrics = [GuestMetric(name: "Test", type: .numeric)]
        let testEntries = [GuestEntry(metricId: testMetricId, value: .numeric(42), sessionId: testSessionId)]
        
        mockDatabaseManager.mockMetricData = testMetrics.map { $0.toDatabaseValues() }
        mockDatabaseManager.mockEntryData = testEntries.map { $0.toDatabaseValues() }
        
        let export = try await repository.exportGuestData()
        
        XCTAssertNotNil(export.session)
        XCTAssertEqual(export.version, "1.0")
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Exported guest data") })
    }
    
    func testExportGuestDataWithNoActiveSession() async throws {
        do {
            _ = try await repository.exportGuestData()
            XCTFail("Should throw noActiveSession error")
        } catch let error as GuestRepositoryError {
            XCTAssertEqual(error, .noActiveSession)
        }
    }
    
    func testImportGuestData() async throws {
        let session = GuestSession(id: testSessionId)
        let metrics = [GuestMetric(name: "Imported", type: .numeric)]
        let entries = [GuestEntry(metricId: testMetricId, value: .numeric(1), sessionId: testSessionId)]
        
        let export = GuestDataExport(
            session: session,
            metrics: metrics,
            entries: entries
        )
        
        try await repository.importGuestData(export)
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Imported guest data") })
    }
    
    func testImportGuestDataWithExistingSession() async throws {
        // Setup: Initialize session first
        _ = try await repository.initializeSession()
        
        let export = GuestDataExport(
            session: GuestSession(),
            metrics: [],
            entries: []
        )
        
        do {
            try await repository.importGuestData(export, overwriteExisting: false)
            XCTFail("Should throw importFailed error")
        } catch let error as GuestRepositoryError {
            if case .importFailed = error {
                // Expected
            } else {
                XCTFail("Unexpected error type")
            }
        }
    }
    
    // MARK: - Analytics Tests
    
    func testGetEntryCount() async throws {
        mockDatabaseManager.mockScalarResult = 42
        
        let startDate = Date()
        let endDate = Calendar.current.date(byAdding: .day, value: 1, to: startDate)!
        
        let count = try await repository.getEntryCount(forMetric: testMetricId, from: startDate, to: endDate)
        
        XCTAssertEqual(count, 42)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testGetAverageValue() async throws {
        let entries = [
            GuestEntry(metricId: testMetricId, value: .numeric(10), sessionId: testSessionId),
            GuestEntry(metricId: testMetricId, value: .numeric(20), sessionId: testSessionId),
            GuestEntry(metricId: testMetricId, value: .numeric(30), sessionId: testSessionId)
        ]
        mockDatabaseManager.mockEntryData = entries.map { $0.toDatabaseValues() }
        
        let startDate = Date()
        let endDate = Calendar.current.date(byAdding: .day, value: 1, to: startDate)!
        
        let average = try await repository.getAverageValue(forMetric: testMetricId, from: startDate, to: endDate)
        
        XCTAssertEqual(average, 20.0) // (10 + 20 + 30) / 3
    }
    
    func testGetAverageValueWithNoEntries() async throws {
        mockDatabaseManager.mockEntryData = []
        
        let startDate = Date()
        let endDate = Calendar.current.date(byAdding: .day, value: 1, to: startDate)!
        
        let average = try await repository.getAverageValue(forMetric: testMetricId, from: startDate, to: endDate)
        
        XCTAssertNil(average)
    }
    
    func testGetLatestEntries() async throws {
        let metrics = [
            GuestMetric(id: "metric1", name: "Metric1", type: .numeric),
            GuestMetric(id: "metric2", name: "Metric2", type: .boolean)
        ]
        let entries = [
            GuestEntry(metricId: "metric1", value: .numeric(1), sessionId: testSessionId),
            GuestEntry(metricId: "metric2", value: .boolean(true), sessionId: testSessionId)
        ]
        
        mockDatabaseManager.mockMetricData = metrics.map { $0.toDatabaseValues() }
        mockDatabaseManager.mockEntryData = entries.map { $0.toDatabaseValues() }
        
        let latestEntries = try await repository.getLatestEntries()
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    // MARK: - Data Retention Tests
    
    func testCleanupExpiredData() async throws {
        mockDatabaseManager.mockUpdateChanges = 2 // 2 sessions cleaned up
        
        let cleanedCount = try await repository.cleanupExpiredData()
        
        XCTAssertEqual(cleanedCount, 2)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testGetStorageUsage() async throws {
        mockDatabaseManager.mockScalarResult = 10 // Mock counts
        mockDatabaseManager.mockDatabaseFileSize = 1024 * 1024 // 1MB
        
        let usage = try await repository.getStorageUsage()
        
        XCTAssertEqual(usage.sessionCount, 10)
        XCTAssertEqual(usage.metricsCount, 10)
        XCTAssertEqual(usage.entriesCount, 10)
        XCTAssertEqual(usage.databaseFileSize, 1024 * 1024)
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
    }
    
    func testOptimizeStorage() async throws {
        try await repository.optimizeStorage()
        
        XCTAssertTrue(mockDatabaseManager.executeInTransactionCalled)
        XCTAssertTrue(mockLogger.loggedMessages.contains { $0.contains("Storage optimization completed") })
    }
    
    // MARK: - Reactive Updates Tests
    
    func testSessionStatusPublisher() async throws {
        var receivedStatuses: [SessionStatus] = []
        
        repository.sessionStatus
            .sink { status in
                receivedStatuses.append(status)
            }
            .store(in: &cancellables)
        
        // Initialize session
        _ = try await repository.initializeSession()
        
        // Wait for async updates
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
        
        // Should have received status updates
        XCTAssertTrue(receivedStatuses.contains { $0.isActive })
    }
    
    func testCurrentSessionPublisher() async throws {
        var receivedSessions: [GuestSession?] = []
        
        repository.currentSession
            .sink { session in
                receivedSessions.append(session)
            }
            .store(in: &cancellables)
        
        // Initialize session
        _ = try await repository.initializeSession()
        
        // Wait for async updates
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
        
        // Should have received session updates
        XCTAssertTrue(receivedSessions.contains { $0 != nil })
    }
    
    // MARK: - Error Handling Tests
    
    func testDatabaseError() async throws {
        mockDatabaseManager.shouldThrowError = true
        mockDatabaseManager.errorToThrow = NSError(domain: "TestError", code: 1, userInfo: nil)
        
        do {
            _ = try await repository.initializeSession()
            XCTFail("Should have thrown database error")
        } catch {
            // Expected to throw
        }
    }
    
    // MARK: - Performance Tests
    
    func testInitializationPerformance() async throws {
        measure {
            let expectation = XCTestExpectation(description: "Repository initialization")
            
            Task {
                _ = GuestRepository(
                    databaseManager: MockSQLiteManager(),
                    logger: MockLogger()
                )
                expectation.fulfill()
            }
            
            wait(for: [expectation], timeout: 1.0)
        }
    }
    
    func testBatchOperationsPerformance() async throws {
        // Setup: Initialize session
        _ = try await repository.initializeSession()
        
        let metrics = (0..<100).map { i in
            GuestMetric(name: "Metric \(i)", type: .numeric)
        }
        
        measure {
            let expectation = XCTestExpectation(description: "Batch create metrics")
            
            Task {
                _ = try await repository.createMetrics(metrics)
                expectation.fulfill()
            }
            
            wait(for: [expectation], timeout: 5.0)
        }
    }
}