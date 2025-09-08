//
//  GuestMetric.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Model representing a metric definition for guest mode
public struct GuestMetric: Identifiable {
    
    // MARK: - Properties
    
    /// Unique identifier for the metric
    public let id: String
    
    /// User-defined name for the metric
    public let name: String
    
    /// Optional description of what this metric tracks
    public let description: String?
    
    /// The type of metric (numeric, scale, boolean, etc.)
    public let type: MetricType
    
    /// Type-specific configuration
    public let configuration: MetricConfiguration
    
    /// When this metric was created
    public let createdAt: Date
    
    /// When this metric was last modified
    public var updatedAt: Date
    
    /// Whether this metric is currently active
    public var isActive: Bool
    
    /// Display order for sorting metrics
    public var displayOrder: Int
    
    /// Color hex code for UI representation (optional)
    public let colorHex: String?
    
    /// Icon name for UI representation (uses SF Symbols)
    public let iconName: String?
    
    // MARK: - Initialization
    
    /// Create a new guest metric
    public init(
        id: String = UUID().uuidString,
        name: String,
        description: String? = nil,
        type: MetricType,
        configuration: MetricConfiguration? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isActive: Bool = true,
        displayOrder: Int = 0,
        colorHex: String? = nil,
        iconName: String? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.type = type
        self.configuration = configuration ?? type.defaultConfiguration()
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isActive = isActive
        self.displayOrder = displayOrder
        self.colorHex = colorHex
        self.iconName = iconName
    }
    
    // MARK: - Computed Properties
    
    /// Display name for the metric (uses iconName if available)
    public var displayName: String {
        if let iconName = iconName {
            return "\(iconName) \(name)"
        }
        return name
    }
    
    /// The icon to display (custom or type default)
    public var displayIcon: String {
        return iconName ?? type.iconName
    }
    
    /// Whether this metric supports numeric analysis
    public var supportsAnalysis: Bool {
        return type.supportsNumericAnalysis
    }
    
    /// Whether this metric can show trends
    public var supportsTrends: Bool {
        return type.supportsTrendAnalysis
    }
    
    /// Age of the metric in days
    public var ageInDays: Int {
        Calendar.current.dateComponents([.day], from: createdAt, to: Date()).day ?? 0
    }
    
    // MARK: - Methods
    
    /// Validate a value against this metric's configuration
    public func validateValue(_ value: Any) throws {
        try configuration.validateValue(value)
    }
    
    /// Get the default value for this metric
    public func defaultValue() -> Any {
        return configuration.defaultValue()
    }
    
    /// Convert a value to display string
    public func displayString(for value: Any) -> String {
        return configuration.displayString(for: value)
    }
    
    /// Update the metric's updatedAt timestamp
    public mutating func touch() {
        updatedAt = Date()
    }
    
    /// Create a copy with updated timestamp
    public func touching() -> GuestMetric {
        var updated = self
        updated.touch()
        return updated
    }
    
    /// Validate the metric data
    public func validate() throws {
        guard !id.isEmpty else {
            throw ValidationError.emptyId
        }
        
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ValidationError.emptyName
        }
        
        guard name.count <= 100 else {
            throw ValidationError.nameTooLong
        }
        
        if let description = description, description.count > 500 {
            throw ValidationError.descriptionTooLong
        }
        
        guard createdAt <= Date() else {
            throw ValidationError.futureCreationDate
        }
        
        guard updatedAt >= createdAt else {
            throw ValidationError.invalidUpdateDate
        }
        
        // Validate that configuration matches the type
        guard configuration.configType == type else {
            throw ValidationError.configurationTypeMismatch
        }
    }
}

// MARK: - Codable Implementation
extension GuestMetric: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, description, type, configuration
        case createdAt, updatedAt, isActive, displayOrder
        case colorHex, iconName
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        type = try container.decode(MetricType.self, forKey: .type)
        
        // Decode configuration using type wrapper
        let configWrapper = try container.decode(AnyMetricConfiguration.self, forKey: .configuration)
        configuration = configWrapper.configuration
        
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        isActive = try container.decode(Bool.self, forKey: .isActive)
        displayOrder = try container.decode(Int.self, forKey: .displayOrder)
        colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex)
        iconName = try container.decodeIfPresent(String.self, forKey: .iconName)
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encode(type, forKey: .type)
        
        // Encode configuration using type wrapper
        let configWrapper = AnyMetricConfiguration(configuration)
        try container.encode(configWrapper, forKey: .configuration)
        
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(isActive, forKey: .isActive)
        try container.encode(displayOrder, forKey: .displayOrder)
        try container.encodeIfPresent(colorHex, forKey: .colorHex)
        try container.encodeIfPresent(iconName, forKey: .iconName)
    }
}

// MARK: - Database Mapping
extension GuestMetric {
    /// Convert to database row values
    public func toDatabaseValues() -> [String: Any] {
        var values: [String: Any] = [
            "id": id,
            "name": name,
            "type": type.rawValue,
            "created_at": createdAt.timeIntervalSince1970,
            "updated_at": updatedAt.timeIntervalSince1970,
            "is_active": isActive ? 1 : 0,
            "display_order": displayOrder
        ]
        
        if let description = description {
            values["description"] = description
        }
        
        if let colorHex = colorHex {
            values["color_hex"] = colorHex
        }
        
        if let iconName = iconName {
            values["icon_name"] = iconName
        }
        
        // Serialize configuration to JSON
        do {
            let configData = try JSONEncoder().encode(AnyMetricConfiguration(configuration))
            values["configuration"] = String(data: configData, encoding: .utf8)
        } catch {
            // Log error but don't fail - use default configuration
            values["configuration"] = nil
        }
        
        return values
    }
    
    /// Create from database row values
    public static func fromDatabaseValues(_ values: [String: Any]) throws -> GuestMetric {
        guard let id = values["id"] as? String,
              let name = values["name"] as? String,
              let typeString = values["type"] as? String,
              let type = MetricType(rawValue: typeString),
              let createdAtTimestamp = values["created_at"] as? Double,
              let updatedAtTimestamp = values["updated_at"] as? Double,
              let isActiveInt = values["is_active"] as? Int,
              let displayOrder = values["display_order"] as? Int else {
            throw ValidationError.invalidDatabaseRow
        }
        
        let description = values["description"] as? String
        let colorHex = values["color_hex"] as? String
        let iconName = values["icon_name"] as? String
        let isActive = isActiveInt != 0
        
        // Deserialize configuration
        var configuration: MetricConfiguration = type.defaultConfiguration()
        if let configString = values["configuration"] as? String,
           let configData = configString.data(using: .utf8) {
            do {
                let anyConfig = try JSONDecoder().decode(AnyMetricConfiguration.self, from: configData)
                configuration = anyConfig.configuration
            } catch {
                // Use default configuration on error
            }
        }
        
        let metric = GuestMetric(
            id: id,
            name: name,
            description: description,
            type: type,
            configuration: configuration,
            createdAt: Date(timeIntervalSince1970: createdAtTimestamp),
            updatedAt: Date(timeIntervalSince1970: updatedAtTimestamp),
            isActive: isActive,
            displayOrder: displayOrder,
            colorHex: colorHex,
            iconName: iconName
        )
        
        try metric.validate()
        return metric
    }
}

// MARK: - Validation Errors

public extension GuestMetric {
    enum ValidationError: LocalizedError {
        case emptyId
        case emptyName
        case nameTooLong
        case descriptionTooLong
        case futureCreationDate
        case invalidUpdateDate
        case configurationTypeMismatch
        case invalidDatabaseRow
        
        public var errorDescription: String? {
            switch self {
            case .emptyId:
                return "Metric ID cannot be empty"
            case .emptyName:
                return "Metric name cannot be empty"
            case .nameTooLong:
                return "Metric name cannot exceed 100 characters"
            case .descriptionTooLong:
                return "Metric description cannot exceed 500 characters"
            case .futureCreationDate:
                return "Creation date cannot be in the future"
            case .invalidUpdateDate:
                return "Update date cannot be before creation date"
            case .configurationTypeMismatch:
                return "Configuration type does not match metric type"
            case .invalidDatabaseRow:
                return "Invalid database row data for GuestMetric"
            }
        }
    }
}

// MARK: - Type-Erased Configuration Wrapper

/// Wrapper to handle different configuration types in Codable context
private struct AnyMetricConfiguration: Codable {
    let configuration: MetricConfiguration
    
    init(_ configuration: MetricConfiguration) {
        self.configuration = configuration
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let typeString = try container.decode(String.self, forKey: .type)
        
        guard let type = MetricType(rawValue: typeString) else {
            throw DecodingError.dataCorruptedError(
                forKey: .type,
                in: container,
                debugDescription: "Unknown metric type: \(typeString)"
            )
        }
        
        let configContainer = try container.nestedContainer(keyedBy: CodingKeys.self, forKey: .config)
        
        switch type {
        case .numeric:
            configuration = try NumericConfiguration(from: decoder)
        case .scale:
            configuration = try ScaleConfiguration(from: decoder)
        case .boolean:
            configuration = try BooleanConfiguration(from: decoder)
        case .text:
            configuration = try TextConfiguration(from: decoder)
        case .duration:
            configuration = try DurationConfiguration(from: decoder)
        case .photo:
            configuration = try PhotoConfiguration(from: decoder)
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(configuration.configType.rawValue, forKey: .type)
        try configuration.encode(to: encoder)
    }
    
    private enum CodingKeys: String, CodingKey {
        case type
        case config
    }
}

// MARK: - Extensions

public extension GuestMetric {
    
    /// Create a copy with updated properties
    func updating(
        name: String? = nil,
        description: String? = nil,
        isActive: Bool? = nil,
        displayOrder: Int? = nil,
        colorHex: String? = nil,
        iconName: String? = nil
    ) -> GuestMetric {
        return GuestMetric(
            id: self.id,
            name: name ?? self.name,
            description: description ?? self.description,
            type: self.type,
            configuration: self.configuration,
            createdAt: self.createdAt,
            updatedAt: Date(),
            isActive: isActive ?? self.isActive,
            displayOrder: displayOrder ?? self.displayOrder,
            colorHex: colorHex ?? self.colorHex,
            iconName: iconName ?? self.iconName
        )
    }
    
    /// Summary description for display
    var summary: String {
        var parts = [type.displayName]
        
        if let description = description, !description.isEmpty {
            parts.append(description)
        }
        
        return parts.joined(separator: " - ")
    }
}

// MARK: - Equatable and Hashable Conformance

extension GuestMetric: Equatable {
    public static func == (lhs: GuestMetric, rhs: GuestMetric) -> Bool {
        return lhs.id == rhs.id &&
               lhs.name == rhs.name &&
               lhs.description == rhs.description &&
               lhs.type == rhs.type &&
               lhs.createdAt == rhs.createdAt &&
               lhs.updatedAt == rhs.updatedAt &&
               lhs.isActive == rhs.isActive &&
               lhs.displayOrder == rhs.displayOrder &&
               lhs.colorHex == rhs.colorHex &&
               lhs.iconName == rhs.iconName
    }
}

extension GuestMetric: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(name)
        hasher.combine(description)
        hasher.combine(type)
        hasher.combine(createdAt)
        hasher.combine(updatedAt)
        hasher.combine(isActive)
        hasher.combine(displayOrder)
        hasher.combine(colorHex)
        hasher.combine(iconName)
    }
}

// MARK: - Collection Extensions

public extension Collection where Element == GuestMetric {
    
    /// Filter active metrics
    var active: [GuestMetric] {
        return filter { $0.isActive }
    }
    
    /// Sort by display order
    var sortedByDisplayOrder: [GuestMetric] {
        return sorted { $0.displayOrder < $1.displayOrder }
    }
    
    /// Group by metric type
    var groupedByType: [MetricType: [GuestMetric]] {
        return Dictionary(grouping: self, by: { $0.type })
    }
}