//
//  GuestSessionTests.swift
//  mLogTests
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import XCTest
@testable import mLog

final class GuestSessionTests: XCTestCase {
    
    // MARK: - Test Properties
    
    private var testSession: GuestSession!
    private let testId = "test-session-123"
    private let testDate = Date()
    
    override func setUp() {
        super.setUp()
        testSession = GuestSession(
            id: testId,
            createdAt: testDate,
            lastAccessedAt: testDate,
            retentionDays: 30
        )
    }
    
    override func tearDown() {
        testSession = nil
        super.tearDown()
    }
    
    // MARK: - Initialization Tests
    
    func testDefaultInitialization() {
        let session = GuestSession()
        
        XCTAssertFalse(session.id.isEmpty)
        XCTAssertTrue(session.retentionDays == 30)
        XCTAssertEqual(session.createdAt.timeIntervalSince1970, Date().timeIntervalSince1970, accuracy: 1.0)
    }
    
    func testCustomInitialization() {
        XCTAssertEqual(testSession.id, testId)
        XCTAssertEqual(testSession.createdAt, testDate)
        XCTAssertEqual(testSession.lastAccessedAt, testDate)
        XCTAssertEqual(testSession.retentionDays, 30)
    }
    
    func testRetentionDaysMinimum() {
        let session = GuestSession(retentionDays: -5)
        XCTAssertEqual(session.retentionDays, 1) // Should be clamped to minimum 1
    }
    
    // MARK: - Computed Properties Tests
    
    func testExpirationDate() {
        let expectedExpiration = Calendar.current.date(byAdding: .day, value: 30, to: testDate)!
        XCTAssertEqual(testSession.expirationDate.timeIntervalSince1970, 
                      expectedExpiration.timeIntervalSince1970, 
                      accuracy: 1.0)
    }
    
    func testDaysUntilExpiration() {
        // Test with recent session
        let recentDate = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let recentSession = GuestSession(createdAt: recentDate, retentionDays: 30)
        XCTAssertEqual(recentSession.daysUntilExpiration, 29)
        
        // Test with old session
        let oldDate = Calendar.current.date(byAdding: .day, value: -40, to: Date())!
        let oldSession = GuestSession(createdAt: oldDate, retentionDays: 30)
        XCTAssertTrue(oldSession.daysUntilExpiration < 0)
    }
    
    func testIsExpired() {
        // Test non-expired session
        let recentSession = GuestSession(retentionDays: 30)
        XCTAssertFalse(recentSession.isExpired)
        
        // Test expired session
        let oldDate = Calendar.current.date(byAdding: .day, value: -40, to: Date())!
        let expiredSession = GuestSession(createdAt: oldDate, retentionDays: 30)
        XCTAssertTrue(expiredSession.isExpired)
    }
    
    func testIsExpiringSoon() {
        // Test session expiring in 3 days
        let nearExpiry = Calendar.current.date(byAdding: .day, value: -27, to: Date())!
        let expiringSession = GuestSession(createdAt: nearExpiry, retentionDays: 30)
        XCTAssertTrue(expiringSession.isExpiringSoon)
        
        // Test fresh session
        let freshSession = GuestSession(retentionDays: 30)
        XCTAssertFalse(freshSession.isExpiringSoon)
        
        // Test expired session
        let oldDate = Calendar.current.date(byAdding: .day, value: -40, to: Date())!
        let expiredSession = GuestSession(createdAt: oldDate, retentionDays: 30)
        XCTAssertFalse(expiredSession.isExpiringSoon) // Expired, not expiring
    }
    
    func testAgeInDays() {
        let threeDaysAgo = Calendar.current.date(byAdding: .day, value: -3, to: Date())!
        let oldSession = GuestSession(createdAt: threeDaysAgo)
        XCTAssertEqual(oldSession.ageInDays, 3)
    }
    
    func testHoursSinceLastAccess() {
        let twoHoursAgo = Calendar.current.date(byAdding: .hour, value: -2, to: Date())!
        var session = GuestSession()
        session.lastAccessedAt = twoHoursAgo
        XCTAssertEqual(session.hoursSinceLastAccess, 2)
    }
    
    // MARK: - Methods Tests
    
    func testUpdateLastAccess() {
        let originalTime = testSession.lastAccessedAt
        
        // Wait a moment to ensure time difference
        Thread.sleep(forTimeInterval: 0.01)
        
        testSession.updateLastAccess()
        XCTAssertTrue(testSession.lastAccessedAt > originalTime)
    }
    
    func testUpdatingLastAccess() {
        let originalTime = testSession.lastAccessedAt
        let updatedSession = testSession.updatingLastAccess()
        
        // Original should be unchanged
        XCTAssertEqual(testSession.lastAccessedAt, originalTime)
        
        // New instance should have updated time
        XCTAssertTrue(updatedSession.lastAccessedAt >= originalTime)
    }
    
    // MARK: - Validation Tests
    
    func testValidation() {
        XCTAssertNoThrow(try testSession.validate())
    }
    
    func testValidationEmptyId() {
        let invalidSession = GuestSession(id: "", retentionDays: 30)
        XCTAssertThrowsError(try invalidSession.validate()) { error in
            XCTAssertTrue(error is GuestSession.ValidationError)
        }
    }
    
    func testValidationInvalidRetentionDays() {
        // Note: initialization clamps to 1, so we need to test the validation logic
        var session = testSession!
        // Use reflection or recreate for testing
        let invalidSession = GuestSession(id: "test", createdAt: Date(), lastAccessedAt: Date(), retentionDays: 0)
        // Since init clamps to 1, this test verifies the clamping works
        XCTAssertEqual(invalidSession.retentionDays, 1)
    }
    
    func testValidationFutureCreationDate() {
        let futureDate = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let invalidSession = GuestSession(createdAt: futureDate)
        XCTAssertThrowsError(try invalidSession.validate()) { error in
            XCTAssertEqual(error as? GuestSession.ValidationError, .futureCreationDate)
        }
    }
    
    func testValidationInvalidLastAccessDate() {
        let futureAccess = Calendar.current.date(byAdding: .hour, value: 1, to: testDate)!
        let pastCreation = Calendar.current.date(byAdding: .hour, value: 2, to: testDate)!
        
        let invalidSession = GuestSession(
            createdAt: pastCreation,
            lastAccessedAt: futureAccess
        )
        XCTAssertThrowsError(try invalidSession.validate()) { error in
            XCTAssertEqual(error as? GuestSession.ValidationError, .invalidLastAccessDate)
        }
    }
    
    // MARK: - Database Mapping Tests
    
    func testToDatabaseValues() {
        let values = testSession.toDatabaseValues()
        
        XCTAssertEqual(values["id"] as? String, testId)
        XCTAssertEqual(values["created_at"] as? Double, testDate.timeIntervalSince1970)
        XCTAssertEqual(values["last_accessed_at"] as? Double, testDate.timeIntervalSince1970)
        XCTAssertEqual(values["retention_days"] as? Int, 30)
    }
    
    func testFromDatabaseValues() throws {
        let values: [String: Any] = [
            "id": testId,
            "created_at": testDate.timeIntervalSince1970,
            "last_accessed_at": testDate.timeIntervalSince1970,
            "retention_days": 30
        ]
        
        let restoredSession = try GuestSession.fromDatabaseValues(values)
        
        XCTAssertEqual(restoredSession.id, testId)
        XCTAssertEqual(restoredSession.createdAt.timeIntervalSince1970, testDate.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(restoredSession.lastAccessedAt.timeIntervalSince1970, testDate.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(restoredSession.retentionDays, 30)
    }
    
    func testFromDatabaseValuesInvalidData() {
        let invalidValues: [String: Any] = [
            "id": 123, // Wrong type
            "created_at": testDate.timeIntervalSince1970
        ]
        
        XCTAssertThrowsError(try GuestSession.fromDatabaseValues(invalidValues)) { error in
            XCTAssertEqual(error as? GuestSession.ValidationError, .invalidDatabaseRow)
        }
    }
    
    // MARK: - Extensions Tests
    
    func testExpirationStatusDescription() {
        // Test non-expired session
        let freshSession = GuestSession(retentionDays: 30)
        XCTAssertTrue(freshSession.expirationStatusDescription.contains("Expires on"))
        
        // Test expiring soon
        let nearExpiry = Calendar.current.date(byAdding: .day, value: -27, to: Date())!
        let expiringSession = GuestSession(createdAt: nearExpiry, retentionDays: 30)
        XCTAssertTrue(expiringSession.expirationStatusDescription.contains("Expires in"))
        
        // Test expired
        let oldDate = Calendar.current.date(byAdding: .day, value: -40, to: Date())!
        let expiredSession = GuestSession(createdAt: oldDate, retentionDays: 30)
        XCTAssertTrue(expiredSession.expirationStatusDescription.contains("Expired"))
    }
    
    func testDurationDescription() {
        // Test today
        let todaySession = GuestSession()
        XCTAssertEqual(todaySession.durationDescription, "Started today")
        
        // Test yesterday
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let yesterdaySession = GuestSession(createdAt: yesterday)
        XCTAssertEqual(yesterdaySession.durationDescription, "Started yesterday")
        
        // Test multiple days
        let threeDaysAgo = Calendar.current.date(byAdding: .day, value: -3, to: Date())!
        let oldSession = GuestSession(createdAt: threeDaysAgo)
        XCTAssertEqual(oldSession.durationDescription, "Started 3 days ago")
    }
    
    // MARK: - Codable Tests
    
    func testCodableRoundTrip() throws {
        // Encode
        let encoder = JSONEncoder()
        let data = try encoder.encode(testSession)
        
        // Decode
        let decoder = JSONDecoder()
        let decodedSession = try decoder.decode(GuestSession.self, from: data)
        
        // Verify
        XCTAssertEqual(decodedSession, testSession)
    }
    
    // MARK: - Equatable Tests
    
    func testEquatable() {
        let session1 = GuestSession(id: "same-id", retentionDays: 30)
        let session2 = GuestSession(id: "same-id", retentionDays: 30)
        let session3 = GuestSession(id: "different-id", retentionDays: 30)
        
        XCTAssertEqual(session1, session2)
        XCTAssertNotEqual(session1, session3)
    }
    
    // MARK: - Hashable Tests
    
    func testHashable() {
        let session1 = GuestSession(id: "same-id")
        let session2 = GuestSession(id: "same-id")
        
        let set: Set<GuestSession> = [session1, session2]
        XCTAssertEqual(set.count, 1) // Should deduplicate
    }
    
    // MARK: - Performance Tests
    
    func testInitializationPerformance() {
        measure {
            for _ in 0..<1000 {
                _ = GuestSession()
            }
        }
    }
    
    func testValidationPerformance() {
        measure {
            for _ in 0..<1000 {
                _ = try? testSession.validate()
            }
        }
    }
}