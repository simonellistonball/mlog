//
//  GuestEntry.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Model representing a single metric entry for guest mode
public struct GuestEntry: Codable, Identifiable, Equatable, Hashable {
    
    // MARK: - Properties
    
    /// Unique identifier for the entry
    public let id: String
    
    /// ID of the metric this entry belongs to
    public let metricId: String
    
    /// The recorded value (serialized as JSON)
    public let value: EntryValue
    
    /// When this entry was recorded
    public let recordedAt: Date
    
    /// When this entry was created in the system
    public let createdAt: Date
    
    /// Optional notes from the user
    public let notes: String?
    
    /// Location data (optional)
    public let location: EntryLocation?
    
    /// ID of the guest session this entry belongs to
    public let sessionId: String
    
    // MARK: - Initialization
    
    /// Create a new guest entry
    public init(
        id: String = UUID().uuidString,
        metricId: String,
        value: EntryValue,
        recordedAt: Date = Date(),
        createdAt: Date = Date(),
        notes: String? = nil,
        location: EntryLocation? = nil,
        sessionId: String
    ) {
        self.id = id
        self.metricId = metricId
        self.value = value
        self.recordedAt = recordedAt
        self.createdAt = createdAt
        self.notes = notes
        self.location = location
        self.sessionId = sessionId
    }
    
    // MARK: - Computed Properties
    
    /// Age of the entry in hours
    public var ageInHours: Int {
        Calendar.current.dateComponents([.hour], from: createdAt, to: Date()).hour ?? 0
    }
    
    /// Age of the entry in days
    public var ageInDays: Int {
        Calendar.current.dateComponents([.day], from: createdAt, to: Date()).day ?? 0
    }
    
    /// Whether the entry was recorded today
    public var isToday: Bool {
        Calendar.current.isDateInToday(recordedAt)
    }
    
    /// Whether the entry was recorded yesterday
    public var isYesterday: Bool {
        Calendar.current.isDateInYesterday(recordedAt)
    }
    
    /// Whether the entry has notes
    public var hasNotes: Bool {
        return notes?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }
    
    /// Whether the entry has location data
    public var hasLocation: Bool {
        return location != nil
    }
    
    // MARK: - Methods
    
    /// Validate the entry data
    public func validate() throws {
        guard !id.isEmpty else {
            throw GuestEntry.ValidationError.emptyId
        }
        
        guard !metricId.isEmpty else {
            throw GuestEntry.ValidationError.emptyMetricId
        }
        
        guard !sessionId.isEmpty else {
            throw GuestEntry.ValidationError.emptySessionId
        }
        
        guard createdAt <= Date() else {
            throw GuestEntry.ValidationError.futureCreationDate
        }
        
        guard recordedAt <= Date() else {
            throw GuestEntry.ValidationError.futureRecordedDate
        }
        
        if let notes = notes, notes.count > 1000 {
            throw GuestEntry.ValidationError.notesTooLong
        }
        
        // Validate the entry value
        try value.validate()
    }
    
    /// Get display string for the value
    public func displayString(using metric: GuestMetric) -> String {
        return metric.displayString(for: value.rawValue)
    }
    
    // MARK: - Database Mapping
    
    /// Convert to database row values
    public func toDatabaseValues() -> [String: Any] {
        var values: [String: Any] = [
            "id": id,
            "metric_id": metricId,
            "session_id": sessionId,
            "recorded_at": recordedAt.timeIntervalSince1970,
            "created_at": createdAt.timeIntervalSince1970
        ]
        
        // Serialize value to JSON
        do {
            let valueData = try JSONEncoder().encode(value)
            values["value"] = String(data: valueData, encoding: .utf8)
        } catch {
            values["value"] = nil
        }
        
        if let notes = notes {
            values["notes"] = notes
        }
        
        // Serialize location to JSON
        if let location = location {
            do {
                let locationData = try JSONEncoder().encode(location)
                values["location"] = String(data: locationData, encoding: .utf8)
            } catch {
                values["location"] = nil
            }
        }
        
        return values
    }
    
    /// Create from database row values
    public static func fromDatabaseValues(_ values: [String: Any]) throws -> GuestEntry {
        guard let id = values["id"] as? String,
              let metricId = values["metric_id"] as? String,
              let sessionId = values["session_id"] as? String,
              let recordedAtTimestamp = values["recorded_at"] as? Double,
              let createdAtTimestamp = values["created_at"] as? Double else {
            throw GuestEntry.ValidationError.invalidDatabaseRow
        }
        
        // Deserialize value
        var entryValue = EntryValue.null
        if let valueString = values["value"] as? String,
           let valueData = valueString.data(using: .utf8) {
            do {
                entryValue = try JSONDecoder().decode(EntryValue.self, from: valueData)
            } catch {
                // Keep null value on error
            }
        }
        
        let notes = values["notes"] as? String
        
        // Deserialize location
        var location: EntryLocation?
        if let locationString = values["location"] as? String,
           let locationData = locationString.data(using: .utf8) {
            do {
                location = try JSONDecoder().decode(EntryLocation.self, from: locationData)
            } catch {
                // Keep nil location on error
            }
        }
        
        let entry = GuestEntry(
            id: id,
            metricId: metricId,
            value: entryValue,
            recordedAt: Date(timeIntervalSince1970: recordedAtTimestamp),
            createdAt: Date(timeIntervalSince1970: createdAtTimestamp),
            notes: notes,
            location: location,
            sessionId: sessionId
        )
        
        try entry.validate()
        return entry
    }
}

// MARK: - Entry Value

/// Type-safe wrapper for entry values
public enum EntryValue: Codable, Equatable, Hashable {
    case numeric(Double)
    case scale(Int)
    case boolean(Bool)
    case text(String)
    case duration(TimeInterval)
    case photo(String) // URL or path
    case null
    
    // MARK: - Raw Value Access
    
    /// Get the raw value for validation and display
    public var rawValue: Any {
        switch self {
        case .numeric(let value):
            return value
        case .scale(let value):
            return value
        case .boolean(let value):
            return value
        case .text(let value):
            return value
        case .duration(let value):
            return value
        case .photo(let value):
            return value
        case .null:
            return NSNull()
        }
    }
    
    /// Get the metric type this value is compatible with
    public var compatibleType: MetricType? {
        switch self {
        case .numeric:
            return .numeric
        case .scale:
            return .scale
        case .boolean:
            return .boolean
        case .text:
            return .text
        case .duration:
            return .duration
        case .photo:
            return .photo
        case .null:
            return nil
        }
    }
    
    /// Whether this value is null/empty
    public var isNull: Bool {
        switch self {
        case .null:
            return true
        case .text(let str):
            return str.isEmpty
        case .photo(let path):
            return path.isEmpty
        default:
            return false
        }
    }
    
    // MARK: - Type-safe Accessors
    
    /// Get numeric value if applicable
    public var numericValue: Double? {
        switch self {
        case .numeric(let value):
            return value
        case .scale(let value):
            return Double(value)
        case .duration(let value):
            return value
        default:
            return nil
        }
    }
    
    /// Get integer value if applicable
    public var integerValue: Int? {
        switch self {
        case .scale(let value):
            return value
        case .numeric(let value):
            return Int(value)
        case .boolean(let value):
            return value ? 1 : 0
        default:
            return nil
        }
    }
    
    /// Get string representation
    public var stringValue: String {
        switch self {
        case .numeric(let value):
            return String(value)
        case .scale(let value):
            return String(value)
        case .boolean(let value):
            return String(value)
        case .text(let value):
            return value
        case .duration(let value):
            return String(value)
        case .photo(let value):
            return value
        case .null:
            return ""
        }
    }
    
    // MARK: - Validation
    
    /// Validate the value
    public func validate() throws {
        switch self {
        case .text(let str):
            guard str.count <= 10000 else {
                throw GuestEntry.ValidationError.textValueTooLong
            }
        case .photo(let path):
            guard !path.isEmpty else {
                throw GuestEntry.ValidationError.emptyPhotoPath
            }
        case .duration(let interval):
            guard interval >= 0 else {
                throw GuestEntry.ValidationError.negativeDuration
            }
        default:
            break
        }
    }
    
    // MARK: - Convenience Initializers
    
    /// Create value from Any object
    public init(from value: Any, type: MetricType) throws {
        switch type {
        case .numeric:
            guard let numericValue = value as? Double else {
                throw GuestEntry.ValidationError.incompatibleValue
            }
            self = .numeric(numericValue)
            
        case .scale:
            guard let scaleValue = value as? Int else {
                throw GuestEntry.ValidationError.incompatibleValue
            }
            self = .scale(scaleValue)
            
        case .boolean:
            guard let boolValue = value as? Bool else {
                throw GuestEntry.ValidationError.incompatibleValue
            }
            self = .boolean(boolValue)
            
        case .text:
            guard let textValue = value as? String else {
                throw GuestEntry.ValidationError.incompatibleValue
            }
            self = .text(textValue)
            
        case .duration:
            guard let durationValue = value as? TimeInterval else {
                throw GuestEntry.ValidationError.incompatibleValue
            }
            self = .duration(durationValue)
            
        case .photo:
            guard let photoValue = value as? String else {
                throw GuestEntry.ValidationError.incompatibleValue
            }
            self = .photo(photoValue)
        }
        
        try validate()
    }
}

// MARK: - Entry Location

/// Location data for an entry
public struct EntryLocation: Codable, Equatable, Hashable {
    /// Latitude coordinate
    public let latitude: Double
    
    /// Longitude coordinate
    public let longitude: Double
    
    /// Location accuracy in meters
    public let accuracy: Double?
    
    /// Altitude in meters
    public let altitude: Double?
    
    /// Human-readable location name
    public let name: String?
    
    /// Address or description
    public let address: String?
    
    public init(
        latitude: Double,
        longitude: Double,
        accuracy: Double? = nil,
        altitude: Double? = nil,
        name: String? = nil,
        address: String? = nil
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.accuracy = accuracy
        self.altitude = altitude
        self.name = name
        self.address = address
    }
    
    /// Validate location data
    public func validate() throws {
        guard latitude >= -90 && latitude <= 90 else {
            throw GuestEntry.ValidationError.invalidLatitude
        }
        
        guard longitude >= -180 && longitude <= 180 else {
            throw GuestEntry.ValidationError.invalidLongitude
        }
        
        if let accuracy = accuracy, accuracy < 0 {
            throw GuestEntry.ValidationError.invalidAccuracy
        }
    }
    
    /// Display string for location
    public var displayString: String {
        if let name = name, !name.isEmpty {
            return name
        } else if let address = address, !address.isEmpty {
            return address
        } else {
            return String(format: "%.6f, %.6f", latitude, longitude)
        }
    }
}

// MARK: - Validation Errors

public extension GuestEntry {
    enum ValidationError: LocalizedError {
        case emptyId
        case emptyMetricId
        case emptySessionId
        case futureCreationDate
        case futureRecordedDate
        case notesTooLong
        case invalidDatabaseRow
        case textValueTooLong
        case emptyPhotoPath
        case negativeDuration
        case incompatibleValue
        case invalidLatitude
        case invalidLongitude
        case invalidAccuracy
        
        public var errorDescription: String? {
            switch self {
            case .emptyId:
                return "Entry ID cannot be empty"
            case .emptyMetricId:
                return "Metric ID cannot be empty"
            case .emptySessionId:
                return "Session ID cannot be empty"
            case .futureCreationDate:
                return "Creation date cannot be in the future"
            case .futureRecordedDate:
                return "Recorded date cannot be in the future"
            case .notesTooLong:
                return "Notes cannot exceed 1000 characters"
            case .invalidDatabaseRow:
                return "Invalid database row data for GuestEntry"
            case .textValueTooLong:
                return "Text value cannot exceed 10000 characters"
            case .emptyPhotoPath:
                return "Photo path cannot be empty"
            case .negativeDuration:
                return "Duration cannot be negative"
            case .incompatibleValue:
                return "Value is not compatible with metric type"
            case .invalidLatitude:
                return "Latitude must be between -90 and 90 degrees"
            case .invalidLongitude:
                return "Longitude must be between -180 and 180 degrees"
            case .invalidAccuracy:
                return "Location accuracy cannot be negative"
            }
        }
    }
}

// MARK: - Extensions

public extension GuestEntry {
    
    /// Relative time description
    var timeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: recordedAt, relativeTo: Date())
    }
    
    /// Short time description
    var shortTimeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: recordedAt, relativeTo: Date())
    }
    
    /// Date-only string
    var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: recordedAt)
    }
    
    /// Time-only string
    var timeString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: recordedAt)
    }
}

// MARK: - Collection Extensions

public extension Collection where Element == GuestEntry {
    
    /// Filter entries for today
    var today: [GuestEntry] {
        return filter { $0.isToday }
    }
    
    /// Sort by recorded date (newest first)
    var sortedByDate: [GuestEntry] {
        return sorted { $0.recordedAt > $1.recordedAt }
    }
    
    /// Group by date
    var groupedByDate: [String: [GuestEntry]] {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        
        return Dictionary(grouping: self) { entry in
            formatter.string(from: entry.recordedAt)
        }
    }
    
    /// Filter entries for a specific metric
    func forMetric(_ metricId: String) -> [GuestEntry] {
        return filter { $0.metricId == metricId }
    }
    
    /// Get entries with numeric values
    var numericEntries: [GuestEntry] {
        return filter { $0.value.numericValue != nil }
    }
}