-- Migration 001: Initial database schema for mLog
-- Created: 2025-07-27

-- Enable UUID generation extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable trigram extension for text search
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- Users table
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255),
    email_verified BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE,
    
    -- Subscription and preferences
    subscription_tier VARCHAR(50) DEFAULT 'FREE' CHECK (subscription_tier IN ('FREE', 'PRO', 'TEAM')),
    timezone VARCHAR(50) DEFAULT 'UTC',
    preferences JSONB DEFAULT '{}',
    
    -- Metadata
    last_login_at TIMESTAMP WITH TIME ZONE,
    login_count INTEGER DEFAULT 0,
    
    -- Constraints
    CONSTRAINT valid_email CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT email_not_empty CHECK (LENGTH(TRIM(email)) > 0),
    CONSTRAINT password_hash_not_empty CHECK (password_hash IS NULL OR LENGTH(password_hash) > 0)
);

-- Metrics table
CREATE TABLE metrics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL CHECK (type IN ('NUMBER', 'SCALE', 'BOOLEAN', 'TEXT', 'DURATION', 'CHOICE')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE,
    
    -- Configuration and display
    config JSONB DEFAULT '{}',
    is_template BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    category VARCHAR(100),
    icon VARCHAR(100),
    color VARCHAR(7) DEFAULT '#3B82F6',
    
    -- Display order
    sort_order INTEGER DEFAULT 0,
    
    -- Constraints
    CONSTRAINT metric_name_not_empty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT valid_color CHECK (color ~* '^#[0-9A-Fa-f]{6}$'),
    CONSTRAINT unique_user_metric_name UNIQUE (user_id, name, deleted_at),
    CONSTRAINT valid_config CHECK (jsonb_typeof(config) = 'object')
);

-- Entries table
CREATE TABLE entries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    metric_id UUID NOT NULL REFERENCES metrics(id) ON DELETE CASCADE,
    value JSONB NOT NULL,
    logged_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE,
    
    -- Sync and device tracking
    device_id VARCHAR(255),
    sync_version BIGSERIAL,
    
    -- Additional metadata
    tags TEXT[] DEFAULT '{}',
    location JSONB,
    notes TEXT,
    attachments TEXT[] DEFAULT '{}',
    
    -- Constraints
    CONSTRAINT valid_value CHECK (jsonb_typeof(value) IS NOT NULL),
    CONSTRAINT logged_at_not_future CHECK (logged_at <= NOW() + INTERVAL '1 hour'),
    CONSTRAINT valid_location CHECK (
        location IS NULL OR (
            jsonb_typeof(location) = 'object' AND
            location ? 'latitude' AND
            location ? 'longitude' AND
            jsonb_typeof(location->'latitude') = 'number' AND
            jsonb_typeof(location->'longitude') = 'number'
        )
    ),
    CONSTRAINT valid_tags CHECK (array_length(tags, 1) IS NULL OR array_length(tags, 1) <= 50)
);

-- Sync state table for multi-device synchronization
CREATE TABLE sync_state (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255) NOT NULL,
    last_sync_version BIGINT DEFAULT 0,
    last_sync_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Device metadata
    device_name VARCHAR(255),
    device_type VARCHAR(50),
    app_version VARCHAR(50),
    
    PRIMARY KEY (user_id, device_id),
    
    -- Constraints
    CONSTRAINT device_id_not_empty CHECK (LENGTH(TRIM(device_id)) > 0),
    CONSTRAINT last_sync_version_positive CHECK (last_sync_version >= 0)
);

-- Performance indexes
-- Users table indexes
CREATE INDEX idx_users_email ON users(email) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_subscription_tier ON users(subscription_tier) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_created_at ON users(created_at) WHERE deleted_at IS NULL;

-- Metrics table indexes
CREATE INDEX idx_metrics_user_id ON metrics(user_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_metrics_user_type ON metrics(user_id, type) WHERE deleted_at IS NULL;
CREATE INDEX idx_metrics_user_active ON metrics(user_id, is_active) WHERE deleted_at IS NULL AND is_active = true;
CREATE INDEX idx_metrics_category ON metrics(category) WHERE deleted_at IS NULL;
CREATE INDEX idx_metrics_user_sort ON metrics(user_id, sort_order, created_at) WHERE deleted_at IS NULL;

-- Entries table indexes (most critical for performance)
CREATE INDEX idx_entries_user_logged_at ON entries(user_id, logged_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_metric_logged_at ON entries(metric_id, logged_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_user_metric_logged ON entries(user_id, metric_id, logged_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_sync_version ON entries(sync_version) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_device_sync ON entries(device_id, sync_version) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_created_at ON entries(created_at) WHERE deleted_at IS NULL;

-- JSONB indexes for value searches
CREATE INDEX idx_entries_value_gin ON entries USING gin(value) WHERE deleted_at IS NULL;

-- Tag indexes
CREATE INDEX idx_entries_tags_gin ON entries USING gin(tags) WHERE deleted_at IS NULL;

-- Location indexes (if location data is provided)
CREATE INDEX idx_entries_location ON entries USING gin(location) WHERE deleted_at IS NULL AND location IS NOT NULL;

-- Sync state table indexes
CREATE INDEX idx_sync_state_user_device ON sync_state(user_id, device_id);
CREATE INDEX idx_sync_state_last_sync ON sync_state(last_sync_at);
CREATE INDEX idx_sync_state_version ON sync_state(last_sync_version);

-- Updated timestamp triggers
-- Function to update updated_at column
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Apply triggers to all tables with updated_at
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_metrics_updated_at BEFORE UPDATE ON metrics FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_entries_updated_at BEFORE UPDATE ON entries FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_sync_state_updated_at BEFORE UPDATE ON sync_state FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Statistics and maintenance
-- Enable auto-vacuum for frequently updated tables
ALTER TABLE entries SET (autovacuum_vacuum_scale_factor = 0.1);
ALTER TABLE sync_state SET (autovacuum_vacuum_scale_factor = 0.1);

-- Comments for documentation
COMMENT ON TABLE users IS 'User accounts and authentication information';
COMMENT ON TABLE metrics IS 'User-defined metrics and their configuration';
COMMENT ON TABLE entries IS 'Log entries with values and metadata';
COMMENT ON TABLE sync_state IS 'Multi-device synchronization state tracking';

COMMENT ON COLUMN users.preferences IS 'User preferences stored as JSON';
COMMENT ON COLUMN metrics.config IS 'Metric-specific configuration (scale ranges, choices, etc.)';
COMMENT ON COLUMN entries.value IS 'The logged value, structure depends on metric type';
COMMENT ON COLUMN entries.sync_version IS 'Monotonic version number for conflict resolution';
COMMENT ON COLUMN entries.tags IS 'User-defined tags for categorization';
COMMENT ON COLUMN entries.location IS 'Optional GPS coordinates as {"latitude": 0, "longitude": 0}';

-- Grant permissions (will be configured per environment)
-- GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO mlog_app_user;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO mlog_app_user;