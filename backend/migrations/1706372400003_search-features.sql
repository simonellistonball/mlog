-- Migration: Add basic search features
-- Created: 2025-07-28

-- Saved searches table
CREATE TABLE IF NOT EXISTS saved_searches (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    filters JSONB NOT NULL DEFAULT '{}',
    options JSONB NOT NULL DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE,
    last_used TIMESTAMP WITH TIME ZONE,
    use_count INTEGER DEFAULT 0,
    is_public BOOLEAN DEFAULT FALSE
);

-- Create partial unique index for soft deletes
CREATE UNIQUE INDEX saved_searches_name_user_unique 
ON saved_searches (user_id, name) 
WHERE deleted_at IS NULL;

-- Search analytics table for tracking search patterns
CREATE TABLE IF NOT EXISTS search_analytics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    query_text TEXT,
    filters JSONB DEFAULT '{}',
    results_count INTEGER,
    search_time_ms INTEGER,
    clicked_result_id UUID REFERENCES entries(id) ON DELETE SET NULL,
    clicked_position INTEGER,
    session_id VARCHAR(255),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    ip_address INET,
    user_agent TEXT
);

-- Basic indexes for performance
CREATE INDEX IF NOT EXISTS idx_saved_searches_user_created 
ON saved_searches (user_id, created_at DESC)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_search_analytics_user_created 
ON search_analytics (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_search_analytics_session 
ON search_analytics (session_id, created_at)
WHERE session_id IS NOT NULL;

-- Add comments for documentation
COMMENT ON TABLE saved_searches IS 'User-defined search queries that can be saved and reused';
COMMENT ON TABLE search_analytics IS 'Analytics data for search queries and user interactions';