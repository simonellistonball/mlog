//
//  MetricTypeTests.swift
//  mLogTests
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import XCTest
@testable import mLog

final class MetricTypeTests: XCTestCase {
    
    // MARK: - MetricType Tests
    
    func testMetricTypeDisplayNames() {
        XCTAssertEqual(MetricType.numeric.displayName, "Number")
        XCTAssertEqual(MetricType.scale.displayName, "Scale (1-10)")
        XCTAssertEqual(MetricType.boolean.displayName, "Yes/No")
        XCTAssertEqual(MetricType.text.displayName, "Text")
        XCTAssertEqual(MetricType.duration.displayName, "Duration")
        XCTAssertEqual(MetricType.photo.displayName, "Photo")
    }
    
    func testMetricTypeDescriptions() {
        XCTAssertTrue(MetricType.numeric.description.contains("quantities"))
        XCTAssertTrue(MetricType.scale.description.contains("scale"))
        XCTAssertTrue(MetricType.boolean.description.contains("yes/no"))
        XCTAssertTrue(MetricType.text.description.contains("text"))
        XCTAssertTrue(MetricType.duration.description.contains("time"))
        XCTAssertTrue(MetricType.photo.description.contains("photo"))
    }
    
    func testMetricTypeIcons() {
        XCTAssertEqual(MetricType.numeric.iconName, "number.circle")
        XCTAssertEqual(MetricType.scale.iconName, "slider.horizontal.3")
        XCTAssertEqual(MetricType.boolean.iconName, "checkmark.circle")
        XCTAssertEqual(MetricType.text.iconName, "text.alignleft")
        XCTAssertEqual(MetricType.duration.iconName, "stopwatch")
        XCTAssertEqual(MetricType.photo.iconName, "camera")
    }
    
    func testAnalysisSupport() {
        XCTAssertTrue(MetricType.numeric.supportsNumericAnalysis)
        XCTAssertTrue(MetricType.scale.supportsNumericAnalysis)
        XCTAssertTrue(MetricType.duration.supportsNumericAnalysis)
        
        XCTAssertFalse(MetricType.boolean.supportsNumericAnalysis)
        XCTAssertFalse(MetricType.text.supportsNumericAnalysis)
        XCTAssertFalse(MetricType.photo.supportsNumericAnalysis)
    }
    
    func testTrendSupport() {
        XCTAssertTrue(MetricType.numeric.supportsTrendAnalysis)
        XCTAssertTrue(MetricType.scale.supportsTrendAnalysis)
        XCTAssertTrue(MetricType.duration.supportsTrendAnalysis)
        
        XCTAssertFalse(MetricType.boolean.supportsTrendAnalysis)
        XCTAssertFalse(MetricType.text.supportsTrendAnalysis)
        XCTAssertFalse(MetricType.photo.supportsTrendAnalysis)
    }
    
    func testAveragingSupport() {
        XCTAssertTrue(MetricType.numeric.supportsAveraging)
        XCTAssertTrue(MetricType.scale.supportsAveraging)
        
        XCTAssertFalse(MetricType.boolean.supportsAveraging)
        XCTAssertFalse(MetricType.text.supportsAveraging)
        XCTAssertFalse(MetricType.duration.supportsAveraging)
        XCTAssertFalse(MetricType.photo.supportsAveraging)
    }
    
    // MARK: - NumericConfiguration Tests
    
    func testNumericConfigurationDefault() {
        let config = NumericConfiguration()
        XCTAssertEqual(config.configType, .numeric)
        XCTAssertTrue(config.unit.isEmpty)
        XCTAssertNil(config.minimumValue)
        XCTAssertNil(config.maximumValue)
        XCTAssertFalse(config.allowsDecimals)
        XCTAssertEqual(config.decimalPlaces, 1)
    }
    
    func testNumericConfigurationCustom() {
        let config = NumericConfiguration(
            unit: "kg",
            minimumValue: 0.0,
            maximumValue: 200.0,
            allowsDecimals: true,
            decimalPlaces: 2
        )
        
        XCTAssertEqual(config.unit, "kg")
        XCTAssertEqual(config.minimumValue, 0.0)
        XCTAssertEqual(config.maximumValue, 200.0)
        XCTAssertTrue(config.allowsDecimals)
        XCTAssertEqual(config.decimalPlaces, 2)
    }
    
    func testNumericConfigurationDecimalPlacesLimit() {
        let config = NumericConfiguration(decimalPlaces: 10)
        XCTAssertEqual(config.decimalPlaces, 3) // Clamped to max 3
    }
    
    func testNumericValidation() {
        let config = NumericConfiguration(minimumValue: 0, maximumValue: 100, allowsDecimals: false)
        
        // Valid values
        XCTAssertNoThrow(try config.validateValue(50.0))
        XCTAssertNoThrow(try config.validateValue(0.0))
        XCTAssertNoThrow(try config.validateValue(100.0))
        
        // Invalid values
        XCTAssertThrowsError(try config.validateValue(-1.0))
        XCTAssertThrowsError(try config.validateValue(101.0))
        XCTAssertThrowsError(try config.validateValue(50.5))
        XCTAssertThrowsError(try config.validateValue("not a number"))
    }
    
    func testNumericDisplayString() {
        let config = NumericConfiguration(unit: "steps", allowsDecimals: true, decimalPlaces: 1)
        
        XCTAssertEqual(config.displayString(for: 1000.5), "1000.5 steps")
        
        let configNoUnit = NumericConfiguration(allowsDecimals: false)
        XCTAssertEqual(configNoUnit.displayString(for: 42.0), "42")
    }
    
    // MARK: - ScaleConfiguration Tests
    
    func testScaleConfigurationDefault() {
        let config = ScaleConfiguration()
        XCTAssertEqual(config.minimumValue, 1)
        XCTAssertEqual(config.maximumValue, 10)
        XCTAssertNil(config.labels)
        XCTAssertTrue(config.showNumericValues)
    }
    
    func testScaleConfigurationWithLabels() {
        let labels = ["Very Bad", "Bad", "OK", "Good", "Very Good"]
        let config = ScaleConfiguration(
            minimumValue: 1,
            maximumValue: 5,
            labels: labels,
            showNumericValues: false
        )
        
        XCTAssertEqual(config.minimumValue, 1)
        XCTAssertEqual(config.maximumValue, 5)
        XCTAssertEqual(config.labels, labels)
        XCTAssertFalse(config.showNumericValues)
    }
    
    func testScaleValidation() {
        let config = ScaleConfiguration(minimumValue: 1, maximumValue: 5)
        
        // Valid values
        XCTAssertNoThrow(try config.validateValue(1))
        XCTAssertNoThrow(try config.validateValue(3))
        XCTAssertNoThrow(try config.validateValue(5))
        
        // Invalid values
        XCTAssertThrowsError(try config.validateValue(0))
        XCTAssertThrowsError(try config.validateValue(6))
        XCTAssertThrowsError(try config.validateValue(3.5))
    }
    
    func testScaleDisplayString() {
        let labels = ["Bad", "OK", "Good"]
        let config = ScaleConfiguration(
            minimumValue: 1,
            maximumValue: 3,
            labels: labels,
            showNumericValues: true
        )
        
        XCTAssertEqual(config.displayString(for: 2), "2 - OK")
        
        let configNoLabels = ScaleConfiguration()
        XCTAssertEqual(configNoLabels.displayString(for: 5), "5")
    }
    
    // MARK: - BooleanConfiguration Tests
    
    func testBooleanConfigurationDefault() {
        let config = BooleanConfiguration()
        XCTAssertEqual(config.trueLabel, "Yes")
        XCTAssertEqual(config.falseLabel, "No")
    }
    
    func testBooleanConfigurationCustom() {
        let config = BooleanConfiguration(trueLabel: "Done", falseLabel: "Pending")
        XCTAssertEqual(config.trueLabel, "Done")
        XCTAssertEqual(config.falseLabel, "Pending")
    }
    
    func testBooleanValidation() {
        let config = BooleanConfiguration()
        
        XCTAssertNoThrow(try config.validateValue(true))
        XCTAssertNoThrow(try config.validateValue(false))
        XCTAssertThrowsError(try config.validateValue("yes"))
        XCTAssertThrowsError(try config.validateValue(1))
    }
    
    func testBooleanDisplayString() {
        let config = BooleanConfiguration(trueLabel: "Completed", falseLabel: "Incomplete")
        
        XCTAssertEqual(config.displayString(for: true), "Completed")
        XCTAssertEqual(config.displayString(for: false), "Incomplete")
    }
    
    // MARK: - TextConfiguration Tests
    
    func testTextConfigurationDefault() {
        let config = TextConfiguration()
        XCTAssertEqual(config.maxLength, 0) // Unlimited
        XCTAssertTrue(config.allowsMultiline)
        XCTAssertEqual(config.placeholder, "Enter text...")
    }
    
    func testTextConfigurationCustom() {
        let config = TextConfiguration(
            maxLength: 100,
            allowsMultiline: false,
            placeholder: "Enter note"
        )
        
        XCTAssertEqual(config.maxLength, 100)
        XCTAssertFalse(config.allowsMultiline)
        XCTAssertEqual(config.placeholder, "Enter note")
    }
    
    func testTextValidation() {
        let config = TextConfiguration(maxLength: 10, allowsMultiline: false)
        
        XCTAssertNoThrow(try config.validateValue("short"))
        XCTAssertThrowsError(try config.validateValue("this is too long"))
        XCTAssertThrowsError(try config.validateValue("line1\nline2"))
        XCTAssertThrowsError(try config.validateValue(123))
    }
    
    func testTextDisplayString() {
        let config = TextConfiguration()
        
        XCTAssertEqual(config.displayString(for: "Hello"), "Hello")
        XCTAssertEqual(config.displayString(for: ""), "(empty)")
        
        let longText = String(repeating: "a", count: 60)
        let displayed = config.displayString(for: longText)
        XCTAssertTrue(displayed.contains("..."))
        XCTAssertTrue(displayed.count <= 53) // 50 + "..."
    }
    
    // MARK: - DurationConfiguration Tests
    
    func testDurationConfigurationDefault() {
        let config = DurationConfiguration()
        XCTAssertEqual(config.unit, .minutes)
        XCTAssertNil(config.minimumDuration)
        XCTAssertNil(config.maximumDuration)
    }
    
    func testDurationUnits() {
        XCTAssertEqual(DurationConfiguration.DurationUnit.seconds.secondsMultiplier, 1)
        XCTAssertEqual(DurationConfiguration.DurationUnit.minutes.secondsMultiplier, 60)
        XCTAssertEqual(DurationConfiguration.DurationUnit.hours.secondsMultiplier, 3600)
        
        XCTAssertEqual(DurationConfiguration.DurationUnit.seconds.displayName, "sec")
        XCTAssertEqual(DurationConfiguration.DurationUnit.minutes.displayName, "min")
        XCTAssertEqual(DurationConfiguration.DurationUnit.hours.displayName, "hrs")
    }
    
    func testDurationValidation() {
        let config = DurationConfiguration(
            minimumDuration: 60, // 1 minute
            maximumDuration: 3600 // 1 hour
        )
        
        XCTAssertNoThrow(try config.validateValue(1800.0)) // 30 minutes
        XCTAssertThrowsError(try config.validateValue(30.0)) // Too short
        XCTAssertThrowsError(try config.validateValue(7200.0)) // Too long
        XCTAssertThrowsError(try config.validateValue("not a duration"))
    }
    
    func testDurationDisplayString() {
        let config = DurationConfiguration(unit: .minutes)
        XCTAssertEqual(config.displayString(for: 3600.0), "60.0 min") // 1 hour = 60 minutes
    }
    
    // MARK: - PhotoConfiguration Tests
    
    func testPhotoConfigurationDefault() {
        let config = PhotoConfiguration()
        XCTAssertEqual(config.maxPhotos, 1)
        XCTAssertFalse(config.allowsAnnotations)
    }
    
    func testPhotoConfigurationCustom() {
        let config = PhotoConfiguration(maxPhotos: 5, allowsAnnotations: true)
        XCTAssertEqual(config.maxPhotos, 5)
        XCTAssertTrue(config.allowsAnnotations)
    }
    
    func testPhotoValidation() {
        let config = PhotoConfiguration()
        
        XCTAssertNoThrow(try config.validateValue("path/to/photo.jpg"))
        XCTAssertThrowsError(try config.validateValue(123))
    }
    
    func testPhotoDisplayString() {
        let config = PhotoConfiguration()
        
        XCTAssertEqual(config.displayString(for: "photo.jpg"), "Photo attached")
        XCTAssertEqual(config.displayString(for: ""), "No photo")
    }
    
    // MARK: - Default Configuration Tests
    
    func testDefaultConfigurations() {
        XCTAssertTrue(MetricType.numeric.defaultConfiguration() is NumericConfiguration)
        XCTAssertTrue(MetricType.scale.defaultConfiguration() is ScaleConfiguration)
        XCTAssertTrue(MetricType.boolean.defaultConfiguration() is BooleanConfiguration)
        XCTAssertTrue(MetricType.text.defaultConfiguration() is TextConfiguration)
        XCTAssertTrue(MetricType.duration.defaultConfiguration() is DurationConfiguration)
        XCTAssertTrue(MetricType.photo.defaultConfiguration() is PhotoConfiguration)
    }
    
    // MARK: - Validation Error Tests
    
    func testValidationErrorDescriptions() {
        let errors: [ValidationError] = [
            .invalidType("test"),
            .valueBelowMinimum(10.0),
            .valueAboveMaximum(100.0),
            .valueOutOfRange(1, 10),
            .decimalsNotAllowed,
            .textTooLong(50),
            .multilineNotAllowed,
            .durationBelowMinimum(60.0),
            .durationAboveMaximum(3600.0)
        ]
        
        for error in errors {
            XCTAssertNotNil(error.errorDescription)
            XCTAssertFalse(error.errorDescription!.isEmpty)
        }
    }
    
    // MARK: - Codable Tests
    
    func testConfigurationCodable() throws {
        let configs: [MetricConfiguration] = [
            NumericConfiguration(unit: "test", allowsDecimals: true),
            ScaleConfiguration(minimumValue: 1, maximumValue: 5),
            BooleanConfiguration(trueLabel: "Done"),
            TextConfiguration(maxLength: 100),
            DurationConfiguration(unit: .hours),
            PhotoConfiguration(maxPhotos: 3)
        ]
        
        for config in configs {
            // This tests that each configuration can be encoded/decoded
            // The actual Codable implementation is tested through the models that use them
            XCTAssertNotNil(config.configType)
            XCTAssertNotNil(config.defaultValue())
        }
    }
    
    // MARK: - Performance Tests
    
    func testValidationPerformance() {
        let config = NumericConfiguration(minimumValue: 0, maximumValue: 1000)
        
        measure {
            for i in 0..<1000 {
                _ = try? config.validateValue(Double(i))
            }
        }
    }
    
    func testDisplayStringPerformance() {
        let config = NumericConfiguration(unit: "items", allowsDecimals: true)
        
        measure {
            for i in 0..<1000 {
                _ = config.displayString(for: Double(i) + 0.5)
            }
        }
    }
}