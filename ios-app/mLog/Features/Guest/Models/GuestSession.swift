//
//  GuestSession.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation

/// Model representing a guest user session with data retention management
public struct GuestSession: Codable, Identifiable, Equatable, Hashable {
    
    // MARK: - Properties
    
    /// Unique identifier for the session
    public let id: String
    
    /// When the session was created
    public let createdAt: Date
    
    /// When the session was last accessed
    public var lastAccessedAt: Date
    
    /// Number of days before data expires (default: 30)
    public let retentionDays: Int
    
    // MARK: - Initialization
    
    /// Create a new guest session
    public init(
        id: String = UUID().uuidString,
        createdAt: Date = Date(),
        lastAccessedAt: Date = Date(),
        retentionDays: Int = 30
    ) {
        self.id = id
        self.createdAt = createdAt
        self.lastAccessedAt = lastAccessedAt
        self.retentionDays = max(1, retentionDays) // Ensure at least 1 day
    }
    
    // MARK: - Computed Properties
    
    /// Date when the session expires
    public var expirationDate: Date {
        Calendar.current.date(byAdding: .day, value: retentionDays, to: createdAt) ?? createdAt
    }
    
    /// Number of days until expiration (can be negative if expired)
    public var daysUntilExpiration: Int {
        Calendar.current.dateComponents([.day], from: Date(), to: expirationDate).day ?? 0
    }
    
    /// Whether the session has expired
    public var isExpired: Bool {
        Date() > expirationDate
    }
    
    /// Whether the session will expire soon (within 5 days)
    public var isExpiringSoon: Bool {
        daysUntilExpiration <= 5 && daysUntilExpiration > 0
    }
    
    /// Age of the session in days
    public var ageInDays: Int {
        Calendar.current.dateComponents([.day], from: createdAt, to: Date()).day ?? 0
    }
    
    /// Time since last access in hours
    public var hoursSinceLastAccess: Int {
        Calendar.current.dateComponents([.hour], from: lastAccessedAt, to: Date()).hour ?? 0
    }
    
    // MARK: - Methods
    
    /// Update last accessed time to current date
    public mutating func updateLastAccess() {
        lastAccessedAt = Date()
    }
    
    /// Create a copy with updated last access time
    public func updatingLastAccess() -> GuestSession {
        var updated = self
        updated.updateLastAccess()
        return updated
    }
    
    /// Validate the session data
    public func validate() throws {
        guard !id.isEmpty else {
            throw ValidationError.emptyId
        }
        
        guard retentionDays > 0 else {
            throw ValidationError.invalidRetentionDays
        }
        
        guard createdAt <= Date() else {
            throw ValidationError.futureCreationDate
        }
        
        guard lastAccessedAt >= createdAt else {
            throw ValidationError.invalidLastAccessDate
        }
    }
    
    // MARK: - Database Mapping
    
    /// Convert to database row values
    public func toDatabaseValues() -> [String: Any] {
        return [
            "id": id,
            "created_at": createdAt.timeIntervalSince1970,
            "last_accessed_at": lastAccessedAt.timeIntervalSince1970,
            "retention_days": retentionDays
        ]
    }
    
    /// Create from database row values
    public static func fromDatabaseValues(_ values: [String: Any]) throws -> GuestSession {
        guard let id = values["id"] as? String,
              let createdAtTimestamp = values["created_at"] as? Double,
              let lastAccessedTimestamp = values["last_accessed_at"] as? Double,
              let retentionDays = values["retention_days"] as? Int else {
            throw ValidationError.invalidDatabaseRow
        }
        
        let session = GuestSession(
            id: id,
            createdAt: Date(timeIntervalSince1970: createdAtTimestamp),
            lastAccessedAt: Date(timeIntervalSince1970: lastAccessedTimestamp),
            retentionDays: retentionDays
        )
        
        try session.validate()
        return session
    }
}

// MARK: - Validation Errors

public extension GuestSession {
    enum ValidationError: LocalizedError {
        case emptyId
        case invalidRetentionDays
        case futureCreationDate
        case invalidLastAccessDate
        case invalidDatabaseRow
        
        public var errorDescription: String? {
            switch self {
            case .emptyId:
                return "Session ID cannot be empty"
            case .invalidRetentionDays:
                return "Retention days must be greater than 0"
            case .futureCreationDate:
                return "Creation date cannot be in the future"
            case .invalidLastAccessDate:
                return "Last access date cannot be before creation date"
            case .invalidDatabaseRow:
                return "Invalid database row data for GuestSession"
            }
        }
    }
}

// MARK: - Extensions

public extension GuestSession {
    
    /// User-friendly description of expiration status
    var expirationStatusDescription: String {
        if isExpired {
            return "Expired \(abs(daysUntilExpiration)) days ago"
        } else if isExpiringSoon {
            return "Expires in \(daysUntilExpiration) days"
        } else {
            return "Expires on \(DateFormatter.mediumDate.string(from: expirationDate))"
        }
    }
    
    /// Session duration description
    var durationDescription: String {
        let days = ageInDays
        if days == 0 {
            return "Started today"
        } else if days == 1 {
            return "Started yesterday"
        } else {
            return "Started \(days) days ago"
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