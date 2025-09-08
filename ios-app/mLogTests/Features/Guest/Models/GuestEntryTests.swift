//
//  GuestEntryTests.swift
//  mLogTests
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import XCTest
@testable import mLog

final class GuestEntryTests: XCTestCase {
    
    // MARK: - Test Properties
    
    private var testEntry: GuestEntry!
    private var testMetric: GuestMetric!
    private let testId = "test-entry-123"
    private let metricId = "test-metric-456"
    private let sessionId = "test-session-789"
    private let testDate = Date()
    
    override func setUp() {
        super.setUp()
        
        testMetric = GuestMetric(
            id: metricId,
            name: "Test Metric",
            type: .numeric,
            configuration: NumericConfiguration(unit: "units")
        )
        
        testEntry = GuestEntry(
            id: testId,
            metricId: metricId,
            value: .numeric(42.0),
            recordedAt: testDate,
            createdAt: testDate,
            notes: "Test notes",
            sessionId: sessionId
        )
    }
    
    override func tearDown() {
        testEntry = nil
        testMetric = nil
        super.tearDown()
    }
    
    // MARK: - Initialization Tests
    
    func testDefaultInitialization() {
        let entry = GuestEntry(
            metricId: metricId,
            value: .boolean(true),
            sessionId: sessionId
        )
        
        XCTAssertFalse(entry.id.isEmpty)
        XCTAssertEqual(entry.metricId, metricId)
        XCTAssertEqual(entry.sessionId, sessionId)
        XCTAssertEqual(entry.value, .boolean(true))
        XCTAssertNil(entry.notes)
        XCTAssertNil(entry.location)
        XCTAssertEqual(entry.recordedAt.timeIntervalSince1970, Date().timeIntervalSince1970, accuracy: 1.0)
    }
    
    func testCustomInitialization() {
        let location = EntryLocation(latitude: 37.7749, longitude: -122.4194, name: "San Francisco")
        let entry = GuestEntry(
            id: testId,
            metricId: metricId,
            value: .text("Custom text"),
            recordedAt: testDate,
            createdAt: testDate,
            notes: "Custom notes",
            location: location,
            sessionId: sessionId
        )
        
        XCTAssertEqual(entry.id, testId)
        XCTAssertEqual(entry.metricId, metricId)
        XCTAssertEqual(entry.value, .text("Custom text"))
        XCTAssertEqual(entry.recordedAt, testDate)
        XCTAssertEqual(entry.createdAt, testDate)
        XCTAssertEqual(entry.notes, "Custom notes")
        XCTAssertNotNil(entry.location)
        XCTAssertEqual(entry.sessionId, sessionId)
    }
    
    // MARK: - Computed Properties Tests
    
    func testAgeInHours() {
        let twoHoursAgo = Calendar.current.date(byAdding: .hour, value: -2, to: Date())!
        let oldEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            createdAt: twoHoursAgo,
            sessionId: sessionId
        )
        XCTAssertEqual(oldEntry.ageInHours, 2)
    }
    
    func testAgeInDays() {
        let threeDaysAgo = Calendar.current.date(byAdding: .day, value: -3, to: Date())!
        let oldEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            createdAt: threeDaysAgo,
            sessionId: sessionId
        )
        XCTAssertEqual(oldEntry.ageInDays, 3)
    }
    
    func testIsToday() {
        let todayEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            recordedAt: Date(),
            sessionId: sessionId
        )
        XCTAssertTrue(todayEntry.isToday)
        
        let yesterdayEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            recordedAt: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
            sessionId: sessionId
        )
        XCTAssertFalse(yesterdayEntry.isToday)
    }
    
    func testIsYesterday() {
        let yesterdayEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            recordedAt: Calendar.current.date(byAdding: .day, value: -1, to: Date())!,
            sessionId: sessionId
        )
        XCTAssertTrue(yesterdayEntry.isYesterday)
    }
    
    func testHasNotes() {
        XCTAssertTrue(testEntry.hasNotes)
        
        let entryNoNotes = GuestEntry(metricId: metricId, value: .numeric(10), sessionId: sessionId)
        XCTAssertFalse(entryNoNotes.hasNotes)
        
        let entryEmptyNotes = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            notes: "   ",
            sessionId: sessionId
        )
        XCTAssertFalse(entryEmptyNotes.hasNotes)
    }
    
    func testHasLocation() {
        XCTAssertFalse(testEntry.hasLocation)
        
        let location = EntryLocation(latitude: 0, longitude: 0)
        let entryWithLocation = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            location: location,
            sessionId: sessionId
        )
        XCTAssertTrue(entryWithLocation.hasLocation)
    }
    
    // MARK: - Methods Tests
    
    func testDisplayString() {
        let displayString = testEntry.displayString(using: testMetric)
        XCTAssertEqual(displayString, "42 units")
    }
    
    // MARK: - Validation Tests
    
    func testValidation() {
        XCTAssertNoThrow(try testEntry.validate())
    }
    
    func testValidationEmptyId() {
        let invalidEntry = GuestEntry(
            id: "",
            metricId: metricId,
            value: .numeric(10),
            sessionId: sessionId
        )
        XCTAssertThrowsError(try invalidEntry.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .emptyId)
        }
    }
    
    func testValidationEmptyMetricId() {
        let invalidEntry = GuestEntry(
            metricId: "",
            value: .numeric(10),
            sessionId: sessionId
        )
        XCTAssertThrowsError(try invalidEntry.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .emptyMetricId)
        }
    }
    
    func testValidationEmptySessionId() {
        let invalidEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            sessionId: ""
        )
        XCTAssertThrowsError(try invalidEntry.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .emptySessionId)
        }
    }
    
    func testValidationFutureCreationDate() {
        let futureDate = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let invalidEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            createdAt: futureDate,
            sessionId: sessionId
        )
        XCTAssertThrowsError(try invalidEntry.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .futureCreationDate)
        }
    }
    
    func testValidationFutureRecordedDate() {
        let futureDate = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let invalidEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            recordedAt: futureDate,
            sessionId: sessionId
        )
        XCTAssertThrowsError(try invalidEntry.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .futureRecordedDate)
        }
    }
    
    func testValidationNotesTooLong() {
        let longNotes = String(repeating: "a", count: 1001)
        let invalidEntry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            notes: longNotes,
            sessionId: sessionId
        )
        XCTAssertThrowsError(try invalidEntry.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .notesTooLong)
        }
    }
    
    // MARK: - EntryValue Tests
    
    func testEntryValueNumeric() {
        let value = EntryValue.numeric(42.5)
        XCTAssertEqual(value.compatibleType, .numeric)
        XCTAssertEqual(value.numericValue, 42.5)
        XCTAssertEqual(value.stringValue, "42.5")
        XCTAssertFalse(value.isNull)
    }
    
    func testEntryValueScale() {
        let value = EntryValue.scale(8)
        XCTAssertEqual(value.compatibleType, .scale)
        XCTAssertEqual(value.integerValue, 8)
        XCTAssertEqual(value.numericValue, 8.0)
        XCTAssertEqual(value.stringValue, "8")
    }
    
    func testEntryValueBoolean() {
        let valueTrue = EntryValue.boolean(true)
        let valueFalse = EntryValue.boolean(false)
        
        XCTAssertEqual(valueTrue.compatibleType, .boolean)
        XCTAssertEqual(valueTrue.integerValue, 1)
        XCTAssertEqual(valueTrue.stringValue, "true")
        
        XCTAssertEqual(valueFalse.integerValue, 0)
        XCTAssertEqual(valueFalse.stringValue, "false")
    }
    
    func testEntryValueText() {
        let value = EntryValue.text("Hello World")
        XCTAssertEqual(value.compatibleType, .text)
        XCTAssertEqual(value.stringValue, "Hello World")
        XCTAssertFalse(value.isNull)
        
        let emptyValue = EntryValue.text("")
        XCTAssertTrue(emptyValue.isNull)
    }
    
    func testEntryValueDuration() {
        let value = EntryValue.duration(3600) // 1 hour
        XCTAssertEqual(value.compatibleType, .duration)
        XCTAssertEqual(value.numericValue, 3600)
        XCTAssertEqual(value.stringValue, "3600.0")
    }
    
    func testEntryValuePhoto() {
        let value = EntryValue.photo("photo.jpg")
        XCTAssertEqual(value.compatibleType, .photo)
        XCTAssertEqual(value.stringValue, "photo.jpg")
        XCTAssertFalse(value.isNull)
        
        let emptyValue = EntryValue.photo("")
        XCTAssertTrue(emptyValue.isNull)
    }
    
    func testEntryValueNull() {
        let value = EntryValue.null
        XCTAssertNil(value.compatibleType)
        XCTAssertTrue(value.isNull)
        XCTAssertEqual(value.stringValue, "")
    }
    
    func testEntryValueInitFromAny() throws {
        // Test numeric
        let numericValue = try EntryValue(from: 42.0, type: .numeric)
        XCTAssertEqual(numericValue, .numeric(42.0))
        
        // Test scale
        let scaleValue = try EntryValue(from: 7, type: .scale)
        XCTAssertEqual(scaleValue, .scale(7))
        
        // Test boolean
        let boolValue = try EntryValue(from: true, type: .boolean)
        XCTAssertEqual(boolValue, .boolean(true))
        
        // Test text
        let textValue = try EntryValue(from: "Test", type: .text)
        XCTAssertEqual(textValue, .text("Test"))
        
        // Test duration
        let durationValue = try EntryValue(from: 1800.0, type: .duration)
        XCTAssertEqual(durationValue, .duration(1800.0))
        
        // Test photo
        let photoValue = try EntryValue(from: "image.png", type: .photo)
        XCTAssertEqual(photoValue, .photo("image.png"))
        
        // Test incompatible type
        XCTAssertThrowsError(try EntryValue(from: "not a number", type: .numeric)) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .incompatibleValue)
        }
    }
    
    func testEntryValueValidation() {
        // Test valid values
        XCTAssertNoThrow(try EntryValue.text("Normal text").validate())
        XCTAssertNoThrow(try EntryValue.photo("photo.jpg").validate())
        XCTAssertNoThrow(try EntryValue.duration(3600).validate())
        
        // Test invalid values
        let longText = String(repeating: "a", count: 10001)
        XCTAssertThrowsError(try EntryValue.text(longText).validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .textValueTooLong)
        }
        
        XCTAssertThrowsError(try EntryValue.photo("").validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .emptyPhotoPath)
        }
        
        XCTAssertThrowsError(try EntryValue.duration(-100).validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .negativeDuration)
        }
    }
    
    // MARK: - EntryLocation Tests
    
    func testEntryLocation() {
        let location = EntryLocation(
            latitude: 37.7749,
            longitude: -122.4194,
            accuracy: 10.0,
            altitude: 100.0,
            name: "San Francisco",
            address: "San Francisco, CA"
        )
        
        XCTAssertEqual(location.latitude, 37.7749)
        XCTAssertEqual(location.longitude, -122.4194)
        XCTAssertEqual(location.accuracy, 10.0)
        XCTAssertEqual(location.altitude, 100.0)
        XCTAssertEqual(location.name, "San Francisco")
        XCTAssertEqual(location.address, "San Francisco, CA")
    }
    
    func testEntryLocationValidation() throws {
        let validLocation = EntryLocation(latitude: 45.0, longitude: -90.0)
        XCTAssertNoThrow(try validLocation.validate())
        
        // Test invalid latitude
        let invalidLat = EntryLocation(latitude: 95.0, longitude: 0.0)
        XCTAssertThrowsError(try invalidLat.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .invalidLatitude)
        }
        
        // Test invalid longitude
        let invalidLng = EntryLocation(latitude: 0.0, longitude: 185.0)
        XCTAssertThrowsError(try invalidLng.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .invalidLongitude)
        }
        
        // Test invalid accuracy
        let invalidAccuracy = EntryLocation(latitude: 0.0, longitude: 0.0, accuracy: -5.0)
        XCTAssertThrowsError(try invalidAccuracy.validate()) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .invalidAccuracy)
        }
    }
    
    func testEntryLocationDisplayString() {
        let locationWithName = EntryLocation(
            latitude: 37.7749,
            longitude: -122.4194,
            name: "San Francisco"
        )
        XCTAssertEqual(locationWithName.displayString, "San Francisco")
        
        let locationWithAddress = EntryLocation(
            latitude: 37.7749,
            longitude: -122.4194,
            address: "Golden Gate Park"
        )
        XCTAssertEqual(locationWithAddress.displayString, "Golden Gate Park")
        
        let locationCoordinatesOnly = EntryLocation(latitude: 37.7749, longitude: -122.4194)
        XCTAssertEqual(locationCoordinatesOnly.displayString, "37.774900, -122.419400")
    }
    
    // MARK: - Database Mapping Tests
    
    func testToDatabaseValues() {
        let values = testEntry.toDatabaseValues()
        
        XCTAssertEqual(values["id"] as? String, testId)
        XCTAssertEqual(values["metric_id"] as? String, metricId)
        XCTAssertEqual(values["session_id"] as? String, sessionId)
        XCTAssertEqual(values["recorded_at"] as? Double, testDate.timeIntervalSince1970)
        XCTAssertEqual(values["created_at"] as? Double, testDate.timeIntervalSince1970)
        XCTAssertEqual(values["notes"] as? String, "Test notes")
        XCTAssertNotNil(values["value"]) // JSON encoded
    }
    
    func testFromDatabaseValues() throws {
        let valueData = try JSONEncoder().encode(EntryValue.numeric(42.0))
        let valueString = String(data: valueData, encoding: .utf8)!
        
        let values: [String: Any] = [
            "id": testId,
            "metric_id": metricId,
            "session_id": sessionId,
            "recorded_at": testDate.timeIntervalSince1970,
            "created_at": testDate.timeIntervalSince1970,
            "notes": "Test notes",
            "value": valueString
        ]
        
        let restoredEntry = try GuestEntry.fromDatabaseValues(values)
        
        XCTAssertEqual(restoredEntry.id, testId)
        XCTAssertEqual(restoredEntry.metricId, metricId)
        XCTAssertEqual(restoredEntry.sessionId, sessionId)
        XCTAssertEqual(restoredEntry.value, .numeric(42.0))
        XCTAssertEqual(restoredEntry.notes, "Test notes")
    }
    
    func testFromDatabaseValuesInvalidData() {
        let invalidValues: [String: Any] = [
            "id": 123, // Wrong type
            "metric_id": metricId
        ]
        
        XCTAssertThrowsError(try GuestEntry.fromDatabaseValues(invalidValues)) { error in
            XCTAssertEqual(error as? GuestEntry.ValidationError, .invalidDatabaseRow)
        }
    }
    
    // MARK: - Extensions Tests
    
    func testTimeDescriptions() {
        let entry = GuestEntry(
            metricId: metricId,
            value: .numeric(10),
            recordedAt: Calendar.current.date(byAdding: .hour, value: -2, to: Date())!,
            sessionId: sessionId
        )
        
        XCTAssertFalse(entry.timeDescription.isEmpty)
        XCTAssertFalse(entry.shortTimeDescription.isEmpty)
        XCTAssertFalse(entry.dateString.isEmpty)
        XCTAssertFalse(entry.timeString.isEmpty)
    }
    
    // MARK: - Collection Extensions Tests
    
    func testCollectionExtensions() {
        let today = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        let twoDaysAgo = Calendar.current.date(byAdding: .day, value: -2, to: today)!
        
        let entries = [
            GuestEntry(metricId: metricId, value: .numeric(1), recordedAt: today, sessionId: sessionId),
            GuestEntry(metricId: metricId, value: .numeric(2), recordedAt: yesterday, sessionId: sessionId),
            GuestEntry(metricId: "other", value: .numeric(3), recordedAt: twoDaysAgo, sessionId: sessionId),
            GuestEntry(metricId: metricId, value: .text("text"), recordedAt: today, sessionId: sessionId)
        ]
        
        // Test today filter
        let todayEntries = entries.today
        XCTAssertEqual(todayEntries.count, 2)
        
        // Test sorting by date
        let sortedEntries = entries.sortedByDate
        XCTAssertTrue(sortedEntries.first!.recordedAt >= sortedEntries.last!.recordedAt)
        
        // Test grouping by date
        let groupedEntries = entries.groupedByDate
        XCTAssertTrue(groupedEntries.count >= 2)
        
        // Test filtering by metric
        let metricEntries = entries.forMetric(metricId)
        XCTAssertEqual(metricEntries.count, 3)
        
        // Test numeric entries
        let numericEntries = entries.numericEntries
        XCTAssertEqual(numericEntries.count, 3) // Excludes text entry
    }
    
    // MARK: - Codable Tests
    
    func testCodableRoundTrip() throws {
        // Encode
        let encoder = JSONEncoder()
        let data = try encoder.encode(testEntry)
        
        // Decode
        let decoder = JSONDecoder()
        let decodedEntry = try decoder.decode(GuestEntry.self, from: data)
        
        // Verify
        XCTAssertEqual(decodedEntry.id, testEntry.id)
        XCTAssertEqual(decodedEntry.metricId, testEntry.metricId)
        XCTAssertEqual(decodedEntry.value, testEntry.value)
    }
    
    func testEntryValueCodable() throws {
        let values: [EntryValue] = [
            .numeric(42.5),
            .scale(7),
            .boolean(true),
            .text("Hello"),
            .duration(3600),
            .photo("image.jpg"),
            .null
        ]
        
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        
        for value in values {
            let data = try encoder.encode(value)
            let decodedValue = try decoder.decode(EntryValue.self, from: data)
            XCTAssertEqual(decodedValue, value)
        }
    }
    
    func testEntryLocationCodable() throws {
        let location = EntryLocation(
            latitude: 37.7749,
            longitude: -122.4194,
            accuracy: 10.0,
            name: "Test Location"
        )
        
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        
        let data = try encoder.encode(location)
        let decodedLocation = try decoder.decode(EntryLocation.self, from: data)
        
        XCTAssertEqual(decodedLocation.latitude, location.latitude)
        XCTAssertEqual(decodedLocation.longitude, location.longitude)
        XCTAssertEqual(decodedLocation.accuracy, location.accuracy)
        XCTAssertEqual(decodedLocation.name, location.name)
    }
    
    // MARK: - Equatable Tests
    
    func testEquatable() {
        let entry1 = GuestEntry(
            id: "same-id",
            metricId: metricId,
            value: .numeric(10),
            sessionId: sessionId
        )
        let entry2 = GuestEntry(
            id: "same-id",
            metricId: metricId,
            value: .numeric(10),
            sessionId: sessionId
        )
        let entry3 = GuestEntry(
            id: "different-id",
            metricId: metricId,
            value: .numeric(10),
            sessionId: sessionId
        )
        
        XCTAssertEqual(entry1, entry2)
        XCTAssertNotEqual(entry1, entry3)
    }
    
    // MARK: - Hashable Tests
    
    func testHashable() {
        let entry1 = GuestEntry(
            id: "same-id",
            metricId: metricId,
            value: .numeric(10),
            sessionId: sessionId
        )
        let entry2 = GuestEntry(
            id: "same-id",
            metricId: metricId,
            value: .numeric(10),
            sessionId: sessionId
        )
        
        let set: Set<GuestEntry> = [entry1, entry2]
        XCTAssertEqual(set.count, 1) // Should deduplicate
    }
    
    // MARK: - Performance Tests
    
    func testInitializationPerformance() {
        measure {
            for i in 0..<1000 {
                _ = GuestEntry(
                    metricId: metricId,
                    value: .numeric(Double(i)),
                    sessionId: sessionId
                )
            }
        }
    }
    
    func testValidationPerformance() {
        measure {
            for _ in 0..<1000 {
                _ = try? testEntry.validate()
            }
        }
    }
    
    func testDatabaseConversionPerformance() {
        measure {
            for _ in 0..<1000 {
                let values = testEntry.toDatabaseValues()
                _ = try? GuestEntry.fromDatabaseValues(values)
            }
        }
    }
}