//
//  DatabaseMigration.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import SQLite

/// Protocol for database migrations
public protocol DatabaseMigration {
    var version: Int { get }
    var description: String { get }
    func up(connection: Connection) throws
    func down(connection: Connection) throws
}

/// Migration manager for handling database schema changes
public final class MigrationManager {
    
    private let logger = Logger.shared
    
    // MARK: - Available Migrations
    
    private let migrations: [DatabaseMigration] = [
        InitialSchemaMigration()
        // Future migrations will be added here
    ]
    
    // MARK: - Migration Execution
    
    /// Run all pending migrations
    public func runMigrations(connection: Connection, from currentVersion: Int, to targetVersion: Int) throws {
        guard targetVersion > currentVersion else {
            logger.info("No migrations needed. Current version: \(currentVersion), Target: \(targetVersion)", category: .database)
            return
        }
        
        let pendingMigrations = migrations.filter { migration in
            migration.version > currentVersion && migration.version <= targetVersion
        }.sorted { $0.version < $1.version }
        
        logger.info("Running \(pendingMigrations.count) migrations from version \(currentVersion) to \(targetVersion)", category: .database)
        
        for migration in pendingMigrations {
            try runSingleMigration(migration, connection: connection)
        }
        
        logger.info("All migrations completed successfully", category: .database)
    }
    
    private func runSingleMigration(_ migration: DatabaseMigration, connection: Connection) throws {
        logger.info("Running migration \(migration.version): \(migration.description)", category: .database)
        
        let startTime = CFAbsoluteTimeGetCurrent()
        
        do {
            try connection.transaction {
                try migration.up(connection: connection)
            }
            
            let duration = CFAbsoluteTimeGetCurrent() - startTime
            logger.info("Migration \(migration.version) completed in \(String(format: "%.2f", duration))s", category: .database)
            
        } catch {
            logger.error("Migration \(migration.version) failed: \(error)", category: .database)
            throw MLogError.databaseQueryFailed("Migration \(migration.version) failed: \(error.localizedDescription)")
        }
    }
    
    /// Rollback to a specific version (for development/testing)
    public func rollbackTo(connection: Connection, version: Int) throws {
        let currentVersion = try getCurrentVersion(connection: connection)
        
        guard version < currentVersion else {
            logger.warning("Cannot rollback to version \(version) from current version \(currentVersion)", category: .database)
            return
        }
        
        let rollingBackMigrations = migrations.filter { migration in
            migration.version > version && migration.version <= currentVersion
        }.sorted { $0.version > $1.version } // Reverse order for rollback
        
        logger.info("Rolling back \(rollingBackMigrations.count) migrations to version \(version)", category: .database)
        
        for migration in rollingBackMigrations {
            try rollbackSingleMigration(migration, connection: connection)
        }
        
        try setVersion(connection: connection, version: version)
        logger.info("Rollback to version \(version) completed successfully", category: .database)
    }
    
    private func rollbackSingleMigration(_ migration: DatabaseMigration, connection: Connection) throws {
        logger.info("Rolling back migration \(migration.version): \(migration.description)", category: .database)
        
        do {
            try connection.transaction {
                try migration.down(connection: connection)
            }
            
            logger.info("Migration \(migration.version) rolled back successfully", category: .database)
            
        } catch {
            logger.error("Rollback of migration \(migration.version) failed: \(error)", category: .database)
            throw MLogError.databaseQueryFailed("Rollback of migration \(migration.version) failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Version Management
    
    private func getCurrentVersion(connection: Connection) throws -> Int {
        let version = try connection.scalar("PRAGMA user_version") as! Int64
        return Int(version)
    }
    
    private func setVersion(connection: Connection, version: Int) throws {
        try connection.execute("PRAGMA user_version = \(version)")
    }
}

// MARK: - Initial Schema Migration

/// Migration 001: Create initial database schema
private struct InitialSchemaMigration: DatabaseMigration {
    let version = 1
    let description = "Create initial database schema for guest mode"
    
    func up(connection: Connection) throws {
        // Create guest_sessions table
        try connection.execute("""
            CREATE TABLE guest_sessions (
                id TEXT PRIMARY KEY NOT NULL,
                created_at INTEGER NOT NULL,
                last_accessed_at INTEGER NOT NULL,
                retention_days INTEGER NOT NULL DEFAULT 30
            )
        """)
        
        // Create guest_metrics table
        try connection.execute("""
            CREATE TABLE guest_metrics (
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
            CREATE TABLE guest_entries (
                id TEXT PRIMARY KEY NOT NULL,
                metric_id TEXT NOT NULL,
                value TEXT NOT NULL,
                logged_at INTEGER NOT NULL,
                created_at INTEGER NOT NULL,
                FOREIGN KEY (metric_id) REFERENCES guest_metrics (id) ON DELETE CASCADE
            )
        """)
        
        // Create indexes for performance
        try connection.execute("""
            CREATE INDEX idx_guest_entries_metric_id ON guest_entries (metric_id)
        """)
        
        try connection.execute("""
            CREATE INDEX idx_guest_entries_logged_at ON guest_entries (logged_at)
        """)
        
        try connection.execute("""
            CREATE INDEX idx_guest_entries_created_at ON guest_entries (created_at)
        """)
        
        try connection.execute("""
            CREATE INDEX idx_guest_metrics_created_at ON guest_metrics (created_at)
        """)
        
        try connection.execute("""
            CREATE INDEX idx_guest_sessions_created_at ON guest_sessions (created_at)
        """)
    }
    
    func down(connection: Connection) throws {
        // Drop indexes first
        try connection.execute("DROP INDEX IF EXISTS idx_guest_sessions_created_at")
        try connection.execute("DROP INDEX IF EXISTS idx_guest_metrics_created_at")
        try connection.execute("DROP INDEX IF EXISTS idx_guest_entries_created_at")
        try connection.execute("DROP INDEX IF EXISTS idx_guest_entries_logged_at")
        try connection.execute("DROP INDEX IF EXISTS idx_guest_entries_metric_id")
        
        // Drop tables in reverse dependency order
        try connection.execute("DROP TABLE IF EXISTS guest_entries")
        try connection.execute("DROP TABLE IF EXISTS guest_metrics")
        try connection.execute("DROP TABLE IF EXISTS guest_sessions")
    }
}

// MARK: - Future Migration Templates

// Example of how future migrations would be structured:

/*
private struct AddUserAccountsMigration: DatabaseMigration {
    let version = 2
    let description = "Add user accounts support"
    
    func up(connection: Connection) throws {
        try connection.execute("""
            CREATE TABLE users (
                id TEXT PRIMARY KEY NOT NULL,
                email TEXT UNIQUE NOT NULL,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
            )
        """)
        
        // Add user_id column to existing tables
        try connection.execute("ALTER TABLE guest_metrics ADD COLUMN user_id TEXT")
        try connection.execute("ALTER TABLE guest_entries ADD COLUMN user_id TEXT")
    }
    
    func down(connection: Connection) throws {
        // Note: SQLite doesn't support DROP COLUMN, so we would need to recreate tables
        try connection.execute("DROP TABLE IF EXISTS users")
        // Recreate tables without user_id columns...
    }
}
*/