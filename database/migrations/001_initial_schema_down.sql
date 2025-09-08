-- Migration 001 Rollback: Drop initial database schema for mLog
-- Created: 2025-07-27

-- Drop triggers first
DROP TRIGGER IF EXISTS update_users_updated_at ON users;
DROP TRIGGER IF EXISTS update_metrics_updated_at ON metrics;
DROP TRIGGER IF EXISTS update_entries_updated_at ON entries;
DROP TRIGGER IF EXISTS update_sync_state_updated_at ON sync_state;

-- Drop function
DROP FUNCTION IF EXISTS update_updated_at_column();

-- Drop tables in reverse dependency order
DROP TABLE IF EXISTS sync_state;
DROP TABLE IF EXISTS entries;
DROP TABLE IF EXISTS metrics;
DROP TABLE IF EXISTS users;

-- Note: Extensions are typically left installed as they might be used by other applications
-- DROP EXTENSION IF EXISTS "pg_trgm";
-- DROP EXTENSION IF EXISTS "uuid-ossp";