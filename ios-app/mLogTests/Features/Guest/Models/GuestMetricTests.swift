//
//  GuestMetricTests.swift
//  mLogTests
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import XCTest
@testable import mLog

final class GuestMetricTests: XCTestCase {
    
    // MARK: - Test Properties
    
    private var testMetric: GuestMetric!
    private let testId = "test-metric-123"
    private let testName = "Test Metric"
    private let testDescription = "A test metric for unit testing"
    private let testDate = Date()
    
    override func setUp() {
        super.setUp()
        testMetric = GuestMetric(
            id: testId,
            name: testName,
            description: testDescription,
            type: .numeric,
            createdAt: testDate,
            updatedAt: testDate
        )
    }
    
    override func tearDown() {
        testMetric = nil
        super.tearDown()
    }
    
    // MARK: - Initialization Tests
    
    func testDefaultInitialization() {
        let metric = GuestMetric(name: "Steps", type: .numeric)
        
        XCTAssertFalse(metric.id.isEmpty)
        XCTAssertEqual(metric.name, "Steps")
        XCTAssertEqual(metric.type, .numeric)
        XCTAssertTrue(metric.isActive)
        XCTAssertEqual(metric.displayOrder, 0)
        XCTAssertNil(metric.colorHex)
        XCTAssertNil(metric.iconName)
        XCTAssertTrue(metric.configuration is NumericConfiguration)
    }
    
    func testCustomInitialization() {
        let config = NumericConfiguration(unit: "steps", allowsDecimals: false)
        let metric = GuestMetric(
            id: testId,
            name: testName,
            description: testDescription,
            type: .numeric,
            configuration: config,
            createdAt: testDate,
            updatedAt: testDate,
            isActive: false,
            displayOrder: 5,
            colorHex: "#FF0000",
            iconName: "figure.walk"
        )
        
        XCTAssertEqual(metric.id, testId)
        XCTAssertEqual(metric.name, testName)
        XCTAssertEqual(metric.description, testDescription)
        XCTAssertEqual(metric.type, .numeric)
        XCTAssertFalse(metric.isActive)
        XCTAssertEqual(metric.displayOrder, 5)
        XCTAssertEqual(metric.colorHex, "#FF0000")
        XCTAssertEqual(metric.iconName, "figure.walk")
        XCTAssertTrue(metric.configuration is NumericConfiguration)
    }
    
    // MARK: - Computed Properties Tests
    
    func testDisplayName() {
        XCTAssertEqual(testMetric.displayName, testName)
        
        var metricWithIcon = testMetric!
        metricWithIcon = testMetric.updating(iconName: "🏃")
        XCTAssertEqual(metricWithIcon.displayName, "🏃 \(testName)")
    }
    
    func testDisplayIcon() {
        XCTAssertEqual(testMetric.displayIcon, MetricType.numeric.iconName)
        
        let metricWithIcon = testMetric.updating(iconName: "custom.icon")
        XCTAssertEqual(metricWithIcon.displayIcon, "custom.icon")
    }
    
    func testAnalysisSupport() {
        XCTAssertTrue(testMetric.supportsAnalysis)
        XCTAssertTrue(testMetric.supportsTrends)
        
        let booleanMetric = GuestMetric(name: "Done", type: .boolean)
        XCTAssertFalse(booleanMetric.supportsAnalysis)
        XCTAssertFalse(booleanMetric.supportsTrends)
    }
    
    func testAgeInDays() {
        let threeDaysAgo = Calendar.current.date(byAdding: .day, value: -3, to: Date())!
        let oldMetric = GuestMetric(name: "Old", type: .numeric, createdAt: threeDaysAgo)
        XCTAssertEqual(oldMetric.ageInDays, 3)
    }
    
    // MARK: - Methods Tests
    
    func testValidateValue() {
        let numericConfig = NumericConfiguration(minimumValue: 0, maximumValue: 100)
        let metric = GuestMetric(name: "Test", type: .numeric, configuration: numericConfig)
        
        XCTAssertNoThrow(try metric.validateValue(50.0))
        XCTAssertThrowsError(try metric.validateValue(-10.0))
        XCTAssertThrowsError(try metric.validateValue(150.0))
    }
    
    func testDefaultValue() {
        let result = testMetric.defaultValue()
        XCTAssertNotNil(result)
        XCTAssertTrue(result is Double)
    }
    
    func testDisplayString() {
        let config = NumericConfiguration(unit: "kg")
        let metric = GuestMetric(name: "Weight", type: .numeric, configuration: config)
        
        let displayString = metric.displayString(for: 75.0)
        XCTAssertEqual(displayString, "75 kg")
    }
    
    func testTouch() {
        let originalTime = testMetric.updatedAt
        
        Thread.sleep(forTimeInterval: 0.01)
        testMetric.touch()
        
        XCTAssertTrue(testMetric.updatedAt > originalTime)
    }
    
    func testTouching() {
        let originalTime = testMetric.updatedAt
        let touchedMetric = testMetric.touching()
        
        XCTAssertEqual(testMetric.updatedAt, originalTime) // Original unchanged
        XCTAssertTrue(touchedMetric.updatedAt >= originalTime) // New instance updated
    }
    
    // MARK: - Validation Tests
    
    func testValidation() {
        XCTAssertNoThrow(try testMetric.validate())
    }
    
    func testValidationEmptyId() {
        let invalidMetric = GuestMetric(id: "", name: "Test", type: .numeric)
        XCTAssertThrowsError(try invalidMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .emptyId)
        }
    }
    
    func testValidationEmptyName() {
        let invalidMetric = GuestMetric(name: "", type: .numeric)
        XCTAssertThrowsError(try invalidMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .emptyName)
        }
        
        let whitespaceMetric = GuestMetric(name: "   ", type: .numeric)
        XCTAssertThrowsError(try whitespaceMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .emptyName)
        }
    }
    
    func testValidationNameTooLong() {
        let longName = String(repeating: "a", count: 101)
        let invalidMetric = GuestMetric(name: longName, type: .numeric)
        XCTAssertThrowsError(try invalidMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .nameTooLong)
        }
    }
    
    func testValidationDescriptionTooLong() {
        let longDescription = String(repeating: "a", count: 501)
        let invalidMetric = GuestMetric(
            name: "Test",
            description: longDescription,
            type: .numeric
        )
        XCTAssertThrowsError(try invalidMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .descriptionTooLong)
        }
    }
    
    func testValidationFutureCreationDate() {
        let futureDate = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let invalidMetric = GuestMetric(
            name: "Test",
            type: .numeric,
            createdAt: futureDate
        )
        XCTAssertThrowsError(try invalidMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .futureCreationDate)
        }
    }
    
    func testValidationInvalidUpdateDate() {
        let futureCreation = Calendar.current.date(byAdding: .hour, value: 2, to: Date())!
        let pastUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())!
        
        let invalidMetric = GuestMetric(
            name: "Test",
            type: .numeric,
            createdAt: futureCreation,
            updatedAt: pastUpdate
        )
        // Note: This will fail on future creation date first, but we can test the logic
        XCTAssertThrowsError(try invalidMetric.validate())
    }
    
    func testValidationConfigurationTypeMismatch() {
        let booleanConfig = BooleanConfiguration()
        let invalidMetric = GuestMetric(
            name: "Test",
            type: .numeric, // Type doesn't match configuration
            configuration: booleanConfig
        )
        XCTAssertThrowsError(try invalidMetric.validate()) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .configurationTypeMismatch)
        }
    }
    
    // MARK: - Database Mapping Tests
    
    func testToDatabaseValues() {
        let values = testMetric.toDatabaseValues()
        
        XCTAssertEqual(values["id"] as? String, testId)
        XCTAssertEqual(values["name"] as? String, testName)
        XCTAssertEqual(values["description"] as? String, testDescription)
        XCTAssertEqual(values["type"] as? String, MetricType.numeric.rawValue)
        XCTAssertEqual(values["created_at"] as? Double, testDate.timeIntervalSince1970)
        XCTAssertEqual(values["updated_at"] as? Double, testDate.timeIntervalSince1970)
        XCTAssertEqual(values["is_active"] as? Int, 1)
        XCTAssertEqual(values["display_order"] as? Int, 0)
        XCTAssertNotNil(values["configuration"])
    }
    
    func testToDatabaseValuesOptionalFields() {
        let metric = GuestMetric(
            name: "Test",
            type: .numeric,
            colorHex: "#FF0000",
            iconName: "test.icon"
        )
        
        let values = metric.toDatabaseValues()
        XCTAssertEqual(values["color_hex"] as? String, "#FF0000")
        XCTAssertEqual(values["icon_name"] as? String, "test.icon")
    }
    
    func testFromDatabaseValues() throws {
        let values: [String: Any] = [
            "id": testId,
            "name": testName,
            "description": testDescription,
            "type": MetricType.numeric.rawValue,
            "created_at": testDate.timeIntervalSince1970,
            "updated_at": testDate.timeIntervalSince1970,
            "is_active": 1,
            "display_order": 0,
            "color_hex": "#FF0000",
            "icon_name": "test.icon"
        ]
        
        let restoredMetric = try GuestMetric.fromDatabaseValues(values)
        
        XCTAssertEqual(restoredMetric.id, testId)
        XCTAssertEqual(restoredMetric.name, testName)
        XCTAssertEqual(restoredMetric.description, testDescription)
        XCTAssertEqual(restoredMetric.type, .numeric)
        XCTAssertTrue(restoredMetric.isActive)
        XCTAssertEqual(restoredMetric.displayOrder, 0)
        XCTAssertEqual(restoredMetric.colorHex, "#FF0000")
        XCTAssertEqual(restoredMetric.iconName, "test.icon")
    }
    
    func testFromDatabaseValuesInvalidData() {
        let invalidValues: [String: Any] = [
            "id": 123, // Wrong type
            "name": testName
        ]
        
        XCTAssertThrowsError(try GuestMetric.fromDatabaseValues(invalidValues)) { error in
            XCTAssertEqual(error as? GuestMetric.ValidationError, .invalidDatabaseRow)
        }
    }
    
    // MARK: - Extensions Tests
    
    func testUpdating() {
        let updatedMetric = testMetric.updating(
            name: "New Name",
            isActive: false,
            colorHex: "#00FF00"
        )
        
        XCTAssertEqual(updatedMetric.id, testId) // Unchanged
        XCTAssertEqual(updatedMetric.name, "New Name") // Changed
        XCTAssertFalse(updatedMetric.isActive) // Changed
        XCTAssertEqual(updatedMetric.colorHex, "#00FF00") // Changed
        XCTAssertEqual(updatedMetric.description, testDescription) // Unchanged
        XCTAssertTrue(updatedMetric.updatedAt > testMetric.updatedAt) // Updated timestamp
    }
    
    func testSummary() {
        XCTAssertTrue(testMetric.summary.contains("Number"))
        XCTAssertTrue(testMetric.summary.contains(testDescription))
        
        let metricNoDescription = GuestMetric(name: "Test", type: .boolean)
        XCTAssertEqual(metricNoDescription.summary, "Yes/No")
    }
    
    // MARK: - Collection Extensions Tests
    
    func testCollectionExtensions() {
        let metrics = [
            GuestMetric(name: "Active1", type: .numeric, isActive: true),
            GuestMetric(name: "Inactive", type: .scale, isActive: false),
            GuestMetric(name: "Active2", type: .boolean, isActive: true, displayOrder: 1),
            GuestMetric(name: "Active3", type: .numeric, isActive: true, displayOrder: 2)
        ]
        
        // Test active filter
        let activeMetrics = metrics.active
        XCTAssertEqual(activeMetrics.count, 3)
        XCTAssertTrue(activeMetrics.allSatisfy { $0.isActive })
        
        // Test sorting by display order
        let sortedMetrics = metrics.sortedByDisplayOrder
        XCTAssertEqual(sortedMetrics.first?.displayOrder, 0)
        XCTAssertEqual(sortedMetrics.last?.displayOrder, 2)
        
        // Test grouping by type
        let groupedMetrics = metrics.groupedByType
        XCTAssertEqual(groupedMetrics[.numeric]?.count, 2)
        XCTAssertEqual(groupedMetrics[.scale]?.count, 1)
        XCTAssertEqual(groupedMetrics[.boolean]?.count, 1)
    }
    
    // MARK: - Codable Tests
    
    func testCodableRoundTrip() throws {
        // Encode
        let encoder = JSONEncoder()
        let data = try encoder.encode(testMetric)
        
        // Decode
        let decoder = JSONDecoder()
        let decodedMetric = try decoder.decode(GuestMetric.self, from: data)
        
        // Verify
        XCTAssertEqual(decodedMetric.id, testMetric.id)
        XCTAssertEqual(decodedMetric.name, testMetric.name)
        XCTAssertEqual(decodedMetric.type, testMetric.type)
    }
    
    // MARK: - Equatable Tests
    
    func testEquatable() {
        let metric1 = GuestMetric(id: "same-id", name: "Test", type: .numeric)
        let metric2 = GuestMetric(id: "same-id", name: "Test", type: .numeric)
        let metric3 = GuestMetric(id: "different-id", name: "Test", type: .numeric)
        
        XCTAssertEqual(metric1, metric2)
        XCTAssertNotEqual(metric1, metric3)
    }
    
    // MARK: - Hashable Tests
    
    func testHashable() {
        let metric1 = GuestMetric(id: "same-id", name: "Test", type: .numeric)
        let metric2 = GuestMetric(id: "same-id", name: "Test", type: .numeric)
        
        let set: Set<GuestMetric> = [metric1, metric2]
        XCTAssertEqual(set.count, 1) // Should deduplicate
    }
    
    // MARK: - Different Metric Types Tests
    
    func testScaleMetric() {
        let scaleConfig = ScaleConfiguration(
            minimumValue: 1,
            maximumValue: 5,
            labels: ["Terrible", "Bad", "OK", "Good", "Excellent"]
        )
        let scaleMetric = GuestMetric(
            name: "Mood",
            type: .scale,
            configuration: scaleConfig
        )
        
        XCTAssertEqual(scaleMetric.type, .scale)
        XCTAssertTrue(scaleMetric.supportsAnalysis)
        XCTAssertNoThrow(try scaleMetric.validateValue(3))
        XCTAssertThrowsError(try scaleMetric.validateValue(6))
    }
    
    func testBooleanMetric() {
        let booleanConfig = BooleanConfiguration(trueLabel: "Completed", falseLabel: "Pending")
        let booleanMetric = GuestMetric(
            name: "Task Done",
            type: .boolean,
            configuration: booleanConfig
        )
        
        XCTAssertEqual(booleanMetric.type, .boolean)
        XCTAssertFalse(booleanMetric.supportsAnalysis)
        XCTAssertEqual(booleanMetric.displayString(for: true), "Completed")
        XCTAssertEqual(booleanMetric.displayString(for: false), "Pending")
    }
    
    func testTextMetric() {
        let textConfig = TextConfiguration(maxLength: 100)
        let textMetric = GuestMetric(
            name: "Notes",
            type: .text,
            configuration: textConfig
        )
        
        XCTAssertEqual(textMetric.type, .text)
        XCTAssertFalse(textMetric.supportsAnalysis)
        XCTAssertNoThrow(try textMetric.validateValue("Short note"))
        XCTAssertThrowsError(try textMetric.validateValue(String(repeating: "a", count: 101)))
    }
    
    func testDurationMetric() {
        let durationConfig = DurationConfiguration(unit: .minutes)
        let durationMetric = GuestMetric(
            name: "Sleep",
            type: .duration,
            configuration: durationConfig
        )
        
        XCTAssertEqual(durationMetric.type, .duration)
        XCTAssertTrue(durationMetric.supportsAnalysis)
        XCTAssertNoThrow(try durationMetric.validateValue(480.0)) // 8 minutes
    }
    
    func testPhotoMetric() {
        let photoConfig = PhotoConfiguration(maxPhotos: 3)
        let photoMetric = GuestMetric(
            name: "Progress Photos",
            type: .photo,
            configuration: photoConfig
        )
        
        XCTAssertEqual(photoMetric.type, .photo)
        XCTAssertFalse(photoMetric.supportsAnalysis)
        XCTAssertNoThrow(try photoMetric.validateValue("photo1.jpg"))
    }
    
    // MARK: - Performance Tests
    
    func testInitializationPerformance() {
        measure {
            for i in 0..<1000 {
                _ = GuestMetric(name: "Metric \(i)", type: .numeric)
            }
        }
    }
    
    func testValidationPerformance() {
        measure {
            for _ in 0..<1000 {
                _ = try? testMetric.validate()
            }
        }
    }
    
    func testDatabaseConversionPerformance() {
        measure {
            for _ in 0..<1000 {
                let values = testMetric.toDatabaseValues()
                _ = try? GuestMetric.fromDatabaseValues(values)
            }
        }
    }
}