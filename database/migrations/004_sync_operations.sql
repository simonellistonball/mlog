-- Migration: Add offline synchronization tables
-- Created: 2025-07-28

-- Sync operations table for queuing offline operations
CREATE TABLE IF NOT EXISTS sync_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255) NOT NULL,
    operation VARCHAR(50) NOT NULL CHECK (operation IN (
        'CREATE_ENTRY', 'UPDATE_ENTRY', 'DELETE_ENTRY',
        'CREATE_METRIC', 'UPDATE_METRIC', 'DELETE_METRIC'
    )),
    resource_type VARCHAR(20) NOT NULL CHECK (resource_type IN ('entry', 'metric')),
    resource_id UUID,
    data JSONB NOT NULL,
    client_timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
    attempts INTEGER DEFAULT 0,
    max_attempts INTEGER DEFAULT 3,
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN (
        'pending', 'processing', 'completed', 'failed', 'cancelled'
    )),
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    scheduled_for TIMESTAMP WITH TIME ZONE,
    
    -- Ensure we can track operations per device
    CONSTRAINT sync_operations_user_device_idx UNIQUE(user_id, device_id, id)
);

-- Sync conflicts table for handling data conflicts
CREATE TABLE IF NOT EXISTS sync_conflicts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    operation_id UUID NOT NULL REFERENCES sync_operations(id) ON DELETE CASCADE,
    conflict_type VARCHAR(20) NOT NULL CHECK (conflict_type IN (
        'version', 'duplicate', 'dependency', 'constraint'
    )),
    description TEXT NOT NULL,
    client_data JSONB NOT NULL,
    server_data JSONB NOT NULL,
    resolution VARCHAR(20) CHECK (resolution IN (
        'client_wins', 'server_wins', 'merge', 'manual'
    )),
    resolved_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Device sessions table for tracking sync state per device
CREATE TABLE IF NOT EXISTS device_sync_state (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255) NOT NULL,
    device_name VARCHAR(255),
    last_sync_at TIMESTAMP WITH TIME ZONE,
    sync_token VARCHAR(255), -- For incremental sync
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT device_sync_state_user_device UNIQUE(user_id, device_id)
);

-- Sync checkpoints for incremental sync
CREATE TABLE IF NOT EXISTS sync_checkpoints (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    resource_type VARCHAR(20) NOT NULL CHECK (resource_type IN ('entry', 'metric')),
    last_sync_timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
    checkpoint_data JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT sync_checkpoints_user_resource UNIQUE(user_id, resource_type)
);

-- Indexes for performance

-- Sync operations indexes
CREATE INDEX IF NOT EXISTS idx_sync_operations_user_status 
ON sync_operations (user_id, status) 
WHERE status IN ('pending', 'failed');

CREATE INDEX IF NOT EXISTS idx_sync_operations_user_device 
ON sync_operations (user_id, device_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_sync_operations_status_scheduled 
ON sync_operations (status, scheduled_for) 
WHERE status = 'failed' AND scheduled_for IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_sync_operations_resource 
ON sync_operations (resource_type, resource_id) 
WHERE resource_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_sync_operations_cleanup 
ON sync_operations (status, updated_at) 
WHERE status = 'completed';

-- Sync conflicts indexes
CREATE INDEX IF NOT EXISTS idx_sync_conflicts_operation 
ON sync_conflicts (operation_id);

CREATE INDEX IF NOT EXISTS idx_sync_conflicts_unresolved 
ON sync_conflicts (created_at DESC) 
WHERE resolution IS NULL;

-- Device sync state indexes
CREATE INDEX IF NOT EXISTS idx_device_sync_state_user 
ON device_sync_state (user_id, last_sync_at DESC) 
WHERE is_active = TRUE;

CREATE INDEX IF NOT EXISTS idx_device_sync_state_token 
ON device_sync_state (sync_token) 
WHERE sync_token IS NOT NULL;

-- Sync checkpoints indexes
CREATE INDEX IF NOT EXISTS idx_sync_checkpoints_user_resource 
ON sync_checkpoints (user_id, resource_type, last_sync_timestamp);

-- Functions for sync management

-- Function to get next sync operations for processing
CREATE OR REPLACE FUNCTION get_next_sync_operations(
    p_user_id UUID,
    p_device_id VARCHAR DEFAULT NULL,
    p_limit INTEGER DEFAULT 100
)
RETURNS TABLE (
    id UUID,
    operation VARCHAR,
    resource_type VARCHAR,
    resource_id UUID,
    data JSONB,
    client_timestamp TIMESTAMP WITH TIME ZONE,
    attempts INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        so.id,
        so.operation,
        so.resource_type,
        so.resource_id,
        so.data,
        so.client_timestamp,
        so.attempts
    FROM sync_operations so
    WHERE so.user_id = p_user_id
        AND so.status IN ('pending', 'failed')
        AND so.attempts < so.max_attempts
        AND (so.scheduled_for IS NULL OR so.scheduled_for <= NOW())
        AND (p_device_id IS NULL OR so.device_id = p_device_id)
    ORDER BY so.client_timestamp ASC, so.created_at ASC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- Function to update sync checkpoint
CREATE OR REPLACE FUNCTION update_sync_checkpoint(
    p_user_id UUID,
    p_resource_type VARCHAR,
    p_timestamp TIMESTAMP WITH TIME ZONE,
    p_checkpoint_data JSONB DEFAULT '{}'
)
RETURNS void AS $$
BEGIN
    INSERT INTO sync_checkpoints (user_id, resource_type, last_sync_timestamp, checkpoint_data, updated_at)
    VALUES (p_user_id, p_resource_type, p_timestamp, p_checkpoint_data, NOW())
    ON CONFLICT (user_id, resource_type)
    DO UPDATE SET 
        last_sync_timestamp = EXCLUDED.last_sync_timestamp,
        checkpoint_data = EXCLUDED.checkpoint_data,
        updated_at = NOW();
END;
$$ LANGUAGE plpgsql;

-- Function to register or update device sync state
CREATE OR REPLACE FUNCTION register_device_sync(
    p_user_id UUID,
    p_device_id VARCHAR,
    p_device_name VARCHAR DEFAULT NULL
)
RETURNS UUID AS $$
DECLARE
    device_record_id UUID;
BEGIN
    INSERT INTO device_sync_state (user_id, device_id, device_name, updated_at)
    VALUES (p_user_id, p_device_id, p_device_name, NOW())
    ON CONFLICT (user_id, device_id)
    DO UPDATE SET 
        device_name = COALESCE(EXCLUDED.device_name, device_sync_state.device_name),
        is_active = TRUE,
        updated_at = NOW()
    RETURNING id INTO device_record_id;
    
    RETURN device_record_id;
END;
$$ LANGUAGE plpgsql;

-- Function to get changes since last sync
CREATE OR REPLACE FUNCTION get_changes_since_sync(
    p_user_id UUID,
    p_resource_type VARCHAR,
    p_since_timestamp TIMESTAMP WITH TIME ZONE
)
RETURNS TABLE (
    resource_id UUID,
    operation_type VARCHAR,
    data JSONB,
    timestamp TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    IF p_resource_type = 'entry' THEN
        RETURN QUERY
        SELECT 
            e.id as resource_id,
            CASE 
                WHEN e.deleted_at IS NOT NULL THEN 'DELETE'
                ELSE 'UPSERT'
            END as operation_type,
            jsonb_build_object(
                'id', e.id,
                'metricId', e.metric_id,
                'value', e.value,
                'timestamp', e.timestamp,
                'metadata', e.metadata,
                'createdAt', e.created_at,
                'updatedAt', e.updated_at,
                'deletedAt', e.deleted_at
            ) as data,
            GREATEST(e.created_at, e.updated_at, COALESCE(e.deleted_at, '1970-01-01'::timestamp)) as timestamp
        FROM entries e
        WHERE e.user_id = p_user_id
            AND GREATEST(e.created_at, e.updated_at, COALESCE(e.deleted_at, '1970-01-01'::timestamp)) > p_since_timestamp
        ORDER BY timestamp ASC;
        
    ELSIF p_resource_type = 'metric' THEN
        RETURN QUERY
        SELECT 
            m.id as resource_id,
            CASE 
                WHEN m.deleted_at IS NOT NULL THEN 'DELETE'
                ELSE 'UPSERT'
            END as operation_type,
            jsonb_build_object(
                'id', m.id,
                'name', m.name,
                'type', m.type,
                'description', m.description,
                'category', m.category,
                'configuration', m.configuration,
                'createdAt', m.created_at,
                'updatedAt', m.updated_at,
                'deletedAt', m.deleted_at
            ) as data,
            GREATEST(m.created_at, m.updated_at, COALESCE(m.deleted_at, '1970-01-01'::timestamp)) as timestamp
        FROM metrics m
        WHERE m.user_id = p_user_id
            AND GREATEST(m.created_at, m.updated_at, COALESCE(m.deleted_at, '1970-01-01'::timestamp)) > p_since_timestamp
        ORDER BY timestamp ASC;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Trigger to automatically update sync checkpoints
CREATE OR REPLACE FUNCTION update_sync_checkpoint_trigger()
RETURNS TRIGGER AS $$
BEGIN
    -- Update checkpoint for entries
    IF TG_TABLE_NAME = 'entries' THEN
        PERFORM update_sync_checkpoint(
            COALESCE(NEW.user_id, OLD.user_id),
            'entry',
            NOW(),
            '{}'::jsonb
        );
    END IF;
    
    -- Update checkpoint for metrics
    IF TG_TABLE_NAME = 'metrics' THEN
        PERFORM update_sync_checkpoint(
            COALESCE(NEW.user_id, OLD.user_id),
            'metric',
            NOW(),
            '{}'::jsonb
        );
    END IF;
    
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Create triggers for automatic checkpoint updates
DO $$ 
BEGIN
    -- Entries trigger
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger 
        WHERE tgname = 'entries_sync_checkpoint_trigger'
    ) THEN
        CREATE TRIGGER entries_sync_checkpoint_trigger
            AFTER INSERT OR UPDATE OR DELETE ON entries
            FOR EACH ROW
            EXECUTE FUNCTION update_sync_checkpoint_trigger();
    END IF;
    
    -- Metrics trigger
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger 
        WHERE tgname = 'metrics_sync_checkpoint_trigger'
    ) THEN
        CREATE TRIGGER metrics_sync_checkpoint_trigger
            AFTER INSERT OR UPDATE OR DELETE ON metrics
            FOR EACH ROW
            EXECUTE FUNCTION update_sync_checkpoint_trigger();
    END IF;
END $$;

-- Create a scheduled job function for cleanup
CREATE OR REPLACE FUNCTION cleanup_old_sync_operations()
RETURNS INTEGER AS $$
DECLARE
    deleted_count INTEGER;
BEGIN
    -- Delete completed operations older than 30 days
    DELETE FROM sync_operations
    WHERE status = 'completed' 
        AND updated_at < NOW() - INTERVAL '30 days';
    
    GET DIAGNOSTICS deleted_count = ROW_COUNT;
    
    -- Delete cancelled operations older than 7 days
    DELETE FROM sync_operations
    WHERE status = 'cancelled'
        AND updated_at < NOW() - INTERVAL '7 days';
    
    GET DIAGNOSTICS deleted_count = deleted_count + ROW_COUNT;
    
    -- Update statistics
    ANALYZE sync_operations;
    ANALYZE sync_conflicts;
    
    RETURN deleted_count;
END;
$$ LANGUAGE plpgsql;

-- Grant permissions
GRANT SELECT, INSERT, UPDATE, DELETE ON sync_operations TO your_app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON sync_conflicts TO your_app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON device_sync_state TO your_app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON sync_checkpoints TO your_app_user;

GRANT EXECUTE ON FUNCTION get_next_sync_operations TO your_app_user;
GRANT EXECUTE ON FUNCTION update_sync_checkpoint TO your_app_user;
GRANT EXECUTE ON FUNCTION register_device_sync TO your_app_user;
GRANT EXECUTE ON FUNCTION get_changes_since_sync TO your_app_user;
GRANT EXECUTE ON FUNCTION cleanup_old_sync_operations TO your_app_user;

-- Add comments for documentation
COMMENT ON TABLE sync_operations IS 'Queue of operations to be synchronized from offline clients';
COMMENT ON TABLE sync_conflicts IS 'Conflicts that occur during synchronization requiring resolution';
COMMENT ON TABLE device_sync_state IS 'Sync state tracking for each device per user';
COMMENT ON TABLE sync_checkpoints IS 'Checkpoints for incremental synchronization';

COMMENT ON FUNCTION get_next_sync_operations IS 'Get pending sync operations for processing';
COMMENT ON FUNCTION update_sync_checkpoint IS 'Update sync checkpoint for incremental sync';
COMMENT ON FUNCTION register_device_sync IS 'Register or update device sync state';
COMMENT ON FUNCTION get_changes_since_sync IS 'Get all changes since last sync timestamp';
COMMENT ON FUNCTION cleanup_old_sync_operations IS 'Clean up old completed/cancelled sync operations';