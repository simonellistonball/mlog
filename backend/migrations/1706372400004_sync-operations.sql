-- Migration: Add basic offline synchronization tables
-- Created: 2025-07-28

-- Sync operations table for queuing offline operations
CREATE TABLE IF NOT EXISTS sync_operations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- Device sessions table for tracking sync state per device
CREATE TABLE IF NOT EXISTS device_sync_state (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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

-- Basic indexes for performance
CREATE INDEX IF NOT EXISTS idx_sync_operations_user_status 
ON sync_operations (user_id, status) 
WHERE status IN ('pending', 'failed');

CREATE INDEX IF NOT EXISTS idx_sync_operations_user_device 
ON sync_operations (user_id, device_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_device_sync_state_user 
ON device_sync_state (user_id, last_sync_at DESC) 
WHERE is_active = TRUE;

-- Comments
COMMENT ON TABLE sync_operations IS 'Queue of operations to be synchronized from offline clients';
COMMENT ON TABLE device_sync_state IS 'Sync state tracking for each device per user';