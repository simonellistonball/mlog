//
//  SQLiteManager.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import SQLite
import KeychainAccess

/// SQLite database manager with encryption support for guest data
public final class SQLiteManager {
    
    // MARK: - Singleton
    
    public static let shared = SQLiteManager()
    
    // MARK: - Properties
    
    private var connection: Connection?
    private let databaseQueue = DispatchQueue(label: "com.mlog.database", qos: .userInitiated)
    private let keychain = Keychain(service: "com.mlog.database")
    private let logger = Logger.shared
    
    // MARK: - Database Configuration
    
    private let databaseName = "mlog_guest.sqlite"
    private let encryptionKeyName = "database_encryption_key"
    private let currentSchemaVersion = 1
    
    // MARK: - Database URL
    
    private var databaseURL: URL {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documentsDirectory.appendingPathComponent(databaseName)
    }
    
    // MARK: - Initialization
    
    private init() {
        setupDatabase()
    }
    
    // MARK: - Database Setup
    
    private func setupDatabase() {
        do {
            try openConnection()
            try configurePragmas()
            try runMigrations()
            logger.info("SQLite database initialized successfully", category: .database)
        } catch {
            logger.error("Failed to initialize SQLite database: \(error)", category: .database)
            Task { @MainActor in
                ErrorHandler.shared.handle(MLogError.databaseConnectionFailed)
            }
        }
    }
    
    private func openConnection() throws {
        let encryptionKey = try getOrCreateEncryptionKey()
        
        // Create connection with encryption
        connection = try Connection(databaseURL.path, readonly: false)
        
        // Set encryption key using PRAGMA (SQLCipher)
        try connection?.execute("PRAGMA key = '\(encryptionKey)'")
        
        logger.debug("Database connection opened with encryption", category: .database)
    }
    
    private func configurePragmas() throws {
        guard let conn = connection else {
            throw MLogError.databaseConnectionFailed
        }
        
        // Enable WAL mode for better concurrent access
        try conn.execute("PRAGMA journal_mode = WAL")
        
        // Set synchronous to NORMAL for better performance
        try conn.execute("PRAGMA synchronous = NORMAL")
        
        // Enable foreign key constraints
        try conn.execute("PRAGMA foreign_keys = ON")
        
        // Set cache size (in KB)
        try conn.execute("PRAGMA cache_size = -2000") // 2MB cache
        
        // Set temp store to memory
        try conn.execute("PRAGMA temp_store = MEMORY")
        
        logger.debug("Database pragmas configured", category: .database)
    }
    
    // MARK: - Encryption Key Management
    
    private func getOrCreateEncryptionKey() throws -> String {
        // Try to get existing key from keychain
        if let existingKey = try? keychain.get(encryptionKeyName) {
            return existingKey
        }
        
        // Generate new encryption key
        let keyData = Data((0..<32).map { _ in UInt8.random(in: 0...255) })
        let key = keyData.base64EncodedString()
        
        // Store in keychain
        try keychain.set(key, key: encryptionKeyName)
        
        logger.info("New database encryption key generated and stored", category: .security)
        return key
    }
    
    // MARK: - Migration System
    
    private func runMigrations() throws {
        let currentVersion = try getCurrentSchemaVersion()
        
        if currentVersion < currentSchemaVersion {
            logger.info("Running database migrations from version \(currentVersion) to \(currentSchemaVersion)", category: .database)
            
            for version in (currentVersion + 1)...currentSchemaVersion {
                try runMigration(toVersion: version)
            }
            
            try setSchemaVersion(currentSchemaVersion)
            logger.info("Database migrations completed successfully", category: .database)
        }
    }
    
    private func getCurrentSchemaVersion() throws -> Int {
        guard let conn = connection else {
            throw MLogError.databaseConnectionFailed
        }
        
        do {
            let version = try conn.scalar("PRAGMA user_version") as! Int64
            return Int(version)
        } catch {
            return 0 // New database
        }
    }
    
    private func setSchemaVersion(_ version: Int) throws {
        guard let conn = connection else {
            throw MLogError.databaseConnectionFailed
        }
        
        try conn.execute("PRAGMA user_version = \(version)")
    }
    
    private func runMigration(toVersion version: Int) throws {
        guard let conn = connection else {
            throw MLogError.databaseConnectionFailed
        }
        
        logger.info("Running migration to version \(version)", category: .database)
        
        switch version {
        case 1:
            try createInitialSchema(connection: conn)
        default:
            throw MLogError.databaseQueryFailed("Unknown migration version: \(version)")
        }
    }
    
    private func createInitialSchema(connection: Connection) throws {
        // Create guest_sessions table
        try connection.execute("""
            CREATE TABLE IF NOT EXISTS guest_sessions (
                id TEXT PRIMARY KEY NOT NULL,
                created_at INTEGER NOT NULL,
                last_accessed_at INTEGER NOT NULL,
                retention_days INTEGER NOT NULL DEFAULT 30
            )
        """)
        
        // Create guest_metrics table
        try connection.execute("""
            CREATE TABLE IF NOT EXISTS guest_metrics (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                configuration TEXT NOT NULL,
                icon TEXT,
                color TEXT,
                created_at INTEGER NOT NULL,
                is_custom INTEGER NOT NULL DEFAULT 0
            )
        """)
        
        // Create guest_entries table
        try connection.execute("""
            CREATE TABLE IF NOT EXISTS guest_entries (
                id TEXT PRIMARY KEY NOT NULL,
                metric_id TEXT NOT NULL,
                value TEXT NOT NULL,
                logged_at INTEGER NOT NULL,
                created_at INTEGER NOT NULL,
                FOREIGN KEY (metric_id) REFERENCES guest_metrics (id) ON DELETE CASCADE
            )
        """)
        
        // Create indexes for performance
        try connection.execute("CREATE INDEX IF NOT EXISTS idx_guest_entries_metric_id ON guest_entries (metric_id)")
        try connection.execute("CREATE INDEX IF NOT EXISTS idx_guest_entries_logged_at ON guest_entries (logged_at)")
        try connection.execute("CREATE INDEX IF NOT EXISTS idx_guest_metrics_created_at ON guest_metrics (created_at)")
        
        logger.info("Initial database schema created", category: .database)
    }
    
    // MARK: - Connection Management
    
    /// Get database connection for queries
    public func getConnection() throws -> Connection {
        guard let conn = connection else {
            throw MLogError.databaseConnectionFailed
        }
        return conn
    }
    
    /// Execute a query safely with error handling
    public func execute<T>(_ operation: @escaping (Connection) throws -> T) throws -> T {
        guard let conn = connection else {
            throw MLogError.databaseConnectionFailed
        }
        
        return try databaseQueue.sync {
            do {
                let result = try operation(conn)
                return result
            } catch {
                logger.error("Database operation failed: \(error)", category: .database)
                throw MLogError.databaseQueryFailed(error.localizedDescription)
            }
        }
    }
    
    /// Execute multiple operations in a transaction
    public func transaction<T>(_ operation: @escaping (Connection) throws -> T) throws -> T {
        return try execute { connection in
            var result: T!
            try connection.transaction {
                result = try operation(connection)
            }
            return result
        }
    }
    
    // MARK: - Database Maintenance
    
    /// Vacuum the database to reclaim space
    public func vacuum() throws {
        try execute { connection in
            try connection.execute("VACUUM")
        }
        logger.info("Database vacuum completed", category: .database)
    }
    
    /// Analyze the database for query optimization
    public func analyze() throws {
        try execute { connection in
            try connection.execute("ANALYZE")
        }
        logger.info("Database analyze completed", category: .database)
    }
    
    /// Get database file size
    public func getDatabaseSize() -> Int64 {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: databaseURL.path)
            return attributes[.size] as? Int64 ?? 0
        } catch {
            return 0
        }
    }
    
    // MARK: - Cleanup and Closure
    
    /// Close database connection
    public func closeConnection() {
        databaseQueue.sync {
            connection = nil
        }
        logger.info("Database connection closed", category: .database)
    }
    
    /// Delete database file (for testing or data reset)
    public func deleteDatabase() throws {
        closeConnection()
        
        let fileManager = FileManager.default
        
        // Delete main database file
        if fileManager.fileExists(atPath: databaseURL.path) {
            try fileManager.removeItem(at: databaseURL)
        }
        
        // Delete WAL and SHM files
        let walURL = databaseURL.appendingPathExtension("wal")
        let shmURL = databaseURL.appendingPathExtension("shm")
        
        try? fileManager.removeItem(at: walURL)
        try? fileManager.removeItem(at: shmURL)
        
        // Remove encryption key
        try? keychain.remove(encryptionKeyName)
        
        logger.info("Database deleted successfully", category: .database)
    }
    
    deinit {
        closeConnection()
    }
}

// MARK: - Database Information

public extension SQLiteManager {
    
    /// Get database information for debugging
    func getDatabaseInfo() -> DatabaseInfo {
        do {
            let conn = try getConnection()
            let pageCount = try conn.scalar("PRAGMA page_count") as! Int64
            let pageSize = try conn.scalar("PRAGMA page_size") as! Int64
            let walMode = try conn.scalar("PRAGMA journal_mode") as! String
            
            return DatabaseInfo(
                path: databaseURL.path,
                size: getDatabaseSize(),
                pageCount: Int(pageCount),
                pageSize: Int(pageSize),
                journalMode: walMode,
                schemaVersion: try getCurrentSchemaVersion()
            )
        } catch {
            return DatabaseInfo(
                path: databaseURL.path,
                size: getDatabaseSize(),
                pageCount: 0,
                pageSize: 0,
                journalMode: "unknown",
                schemaVersion: 0
            )
        }
    }
}

// MARK: - Database Info Structure

public struct DatabaseInfo {
    public let path: String
    public let size: Int64
    public let pageCount: Int
    public let pageSize: Int
    public let journalMode: String
    public let schemaVersion: Int
    
    public var formattedSize: String {
        let formatter = ByteCountFormatter()
        return formatter.string(fromByteCount: size)
    }
}