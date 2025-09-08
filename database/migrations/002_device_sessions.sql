-- Migration: Device Sessions Management
-- Description: Add device session tracking for authentication and security monitoring

-- Device sessions table for authentication tracking
CREATE TABLE device_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255) NOT NULL,
    
    -- Session tracking
    token_id VARCHAR(64) NOT NULL UNIQUE, -- Links to JWT token ID
    refresh_token_hash VARCHAR(255), -- Hashed refresh token for validation
    
    -- Device information
    device_name VARCHAR(255),
    device_type VARCHAR(50) CHECK (device_type IN ('mobile', 'desktop', 'tablet', 'web', 'unknown')),
    device_fingerprint VARCHAR(512), -- Browser/device fingerprint
    
    -- Connection metadata
    ip_address INET,
    user_agent TEXT,
    location_data JSONB DEFAULT '{}', -- GeoIP data
    
    -- Session lifecycle
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    last_accessed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    revoked_at TIMESTAMP WITH TIME ZONE,
    
    -- Security flags
    is_active BOOLEAN DEFAULT true,
    is_trusted BOOLEAN DEFAULT false,
    login_method VARCHAR(50) DEFAULT 'password', -- password, oauth, etc.
    
    -- Constraints
    CONSTRAINT device_id_not_empty CHECK (LENGTH(TRIM(device_id)) > 0),
    CONSTRAINT token_id_not_empty CHECK (LENGTH(TRIM(token_id)) > 0),
    CONSTRAINT valid_expires_at CHECK (expires_at > created_at),
    CONSTRAINT valid_location_data CHECK (jsonb_typeof(location_data) = 'object')
);

-- Indexes for performance
CREATE INDEX idx_device_sessions_user_id ON device_sessions(user_id);
CREATE INDEX idx_device_sessions_token_id ON device_sessions(token_id);
CREATE INDEX idx_device_sessions_device_id ON device_sessions(device_id);
CREATE INDEX idx_device_sessions_active ON device_sessions(user_id, is_active, expires_at) WHERE is_active = true;
CREATE INDEX idx_device_sessions_cleanup ON device_sessions(expires_at, revoked_at) WHERE revoked_at IS NULL;

-- Session activity log for security monitoring
CREATE TABLE session_activities (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    session_id UUID NOT NULL REFERENCES device_sessions(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    
    -- Activity details
    activity_type VARCHAR(50) NOT NULL, -- login, logout, refresh, access, revoke
    endpoint VARCHAR(255), -- API endpoint accessed
    ip_address INET,
    user_agent TEXT,
    
    -- Activity metadata
    details JSONB DEFAULT '{}',
    success BOOLEAN DEFAULT true,
    error_message TEXT,
    
    -- Timestamp
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Constraints
    CONSTRAINT activity_type_not_empty CHECK (LENGTH(TRIM(activity_type)) > 0),
    CONSTRAINT valid_details CHECK (jsonb_typeof(details) = 'object')
);

-- Indexes for activity tracking
CREATE INDEX idx_session_activities_session_id ON session_activities(session_id);
CREATE INDEX idx_session_activities_user_id ON session_activities(user_id);
CREATE INDEX idx_session_activities_type ON session_activities(activity_type, created_at);
CREATE INDEX idx_session_activities_timestamp ON session_activities(created_at);

-- Comments
COMMENT ON TABLE device_sessions IS 'Device session tracking for multi-device authentication';
COMMENT ON COLUMN device_sessions.token_id IS 'Unique identifier linking to JWT token';
COMMENT ON COLUMN device_sessions.device_fingerprint IS 'Browser/device fingerprint for additional security';
COMMENT ON COLUMN device_sessions.location_data IS 'GeoIP location data in JSON format';
COMMENT ON COLUMN device_sessions.is_trusted IS 'Whether this device is marked as trusted by the user';

COMMENT ON TABLE session_activities IS 'Session activity log for security monitoring and audit';
COMMENT ON COLUMN session_activities.activity_type IS 'Type of activity: login, logout, refresh, access, revoke';
COMMENT ON COLUMN session_activities.details IS 'Additional activity metadata in JSON format';