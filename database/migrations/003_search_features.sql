-- Migration: Add search features and full-text search capabilities
-- Created: 2025-07-28

-- Enable PostgreSQL extensions for full-text search and fuzzy matching
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;

-- Saved searches table
CREATE TABLE IF NOT EXISTS saved_searches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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
    is_public BOOLEAN DEFAULT FALSE,
    
    CONSTRAINT saved_searches_name_user_unique UNIQUE(user_id, name) WHERE deleted_at IS NULL
);

-- Search analytics table for tracking search patterns
CREATE TABLE IF NOT EXISTS search_analytics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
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

-- Create indexes for better search performance

-- Full-text search indexes on entries
CREATE INDEX IF NOT EXISTS idx_entries_value_fts 
ON entries USING gin(to_tsvector('english', value::text))
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_entries_notes_fts 
ON entries USING gin(to_tsvector('english', metadata->>'notes'))
WHERE deleted_at IS NULL AND metadata->>'notes' IS NOT NULL;

-- Trigram indexes for fuzzy search
CREATE INDEX IF NOT EXISTS idx_entries_value_trgm 
ON entries USING gin(value::text gin_trgm_ops)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_entries_notes_trgm 
ON entries USING gin((metadata->>'notes') gin_trgm_ops)
WHERE deleted_at IS NULL AND metadata->>'notes' IS NOT NULL;

-- JSON indexes for metadata searches
CREATE INDEX IF NOT EXISTS idx_entries_tags 
ON entries USING gin((metadata->'tags'))
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_entries_source 
ON entries ((metadata->>'source'))
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_entries_confidence 
ON entries (((metadata->>'confidence')::float))
WHERE deleted_at IS NULL AND metadata->>'confidence' IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_entries_location 
ON entries USING gin((metadata->'location'))
WHERE deleted_at IS NULL AND metadata->'location' IS NOT NULL;

-- Composite indexes for common search patterns
CREATE INDEX IF NOT EXISTS idx_entries_user_timestamp_desc 
ON entries (user_id, timestamp DESC)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_entries_user_metric_timestamp 
ON entries (user_id, metric_id, timestamp DESC)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_entries_user_created_desc 
ON entries (user_id, created_at DESC)
WHERE deleted_at IS NULL;

-- Metrics search indexes
CREATE INDEX IF NOT EXISTS idx_metrics_name_fts 
ON metrics USING gin(to_tsvector('english', name))
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_metrics_name_trgm 
ON metrics USING gin(name gin_trgm_ops)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_metrics_user_category 
ON metrics (user_id, category)
WHERE deleted_at IS NULL AND category IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_metrics_user_type 
ON metrics (user_id, type)
WHERE deleted_at IS NULL;

-- Saved searches indexes
CREATE INDEX IF NOT EXISTS idx_saved_searches_user_created 
ON saved_searches (user_id, created_at DESC)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_saved_searches_user_last_used 
ON saved_searches (user_id, last_used DESC NULLS LAST)
WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_saved_searches_public 
ON saved_searches (is_public, use_count DESC)
WHERE deleted_at IS NULL AND is_public = TRUE;

-- Search analytics indexes
CREATE INDEX IF NOT EXISTS idx_search_analytics_user_created 
ON search_analytics (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_search_analytics_query 
ON search_analytics USING gin(to_tsvector('english', query_text))
WHERE query_text IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_search_analytics_session 
ON search_analytics (session_id, created_at)
WHERE session_id IS NOT NULL;

-- Create a materialized view for search performance analytics
CREATE MATERIALIZED VIEW IF NOT EXISTS search_performance_stats AS
SELECT 
    date_trunc('day', created_at) as date,
    COUNT(*) as total_searches,
    AVG(search_time_ms) as avg_search_time,
    AVG(results_count) as avg_results_count,
    COUNT(DISTINCT user_id) as unique_users,
    COUNT(clicked_result_id) as total_clicks,
    ROUND(COUNT(clicked_result_id)::numeric / COUNT(*)::numeric * 100, 2) as click_through_rate
FROM search_analytics
WHERE created_at >= NOW() - INTERVAL '90 days'
GROUP BY date_trunc('day', created_at)
ORDER BY date DESC;

-- Create index on the materialized view
CREATE UNIQUE INDEX IF NOT EXISTS idx_search_performance_stats_date 
ON search_performance_stats (date);

-- Function to refresh search performance stats
CREATE OR REPLACE FUNCTION refresh_search_performance_stats()
RETURNS void AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY search_performance_stats;
END;
$$ LANGUAGE plpgsql;

-- Create a function for advanced text search with ranking
CREATE OR REPLACE FUNCTION search_entries_advanced(
    p_user_id UUID,
    p_query TEXT,
    p_limit INTEGER DEFAULT 50,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
    entry_id UUID,
    metric_id UUID,
    value JSONB,
    timestamp TIMESTAMP WITH TIME ZONE,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE,
    relevance_score FLOAT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        e.id,
        e.metric_id,
        e.value,
        e.timestamp,
        e.metadata,
        e.created_at,
        (
            ts_rank(to_tsvector('english', COALESCE(e.value::text, '')), plainto_tsquery('english', p_query)) * 1.0 +
            ts_rank(to_tsvector('english', COALESCE(e.metadata->>'notes', '')), plainto_tsquery('english', p_query)) * 0.8 +
            ts_rank(to_tsvector('english', array_to_string(ARRAY(SELECT jsonb_array_elements_text(e.metadata->'tags')), ' ')), plainto_tsquery('english', p_query)) * 0.6 +
            CASE WHEN similarity(e.value::text, p_query) > 0.1 THEN similarity(e.value::text, p_query) * 0.4 ELSE 0 END
        ) AS relevance_score
    FROM entries e
    WHERE e.user_id = p_user_id 
        AND e.deleted_at IS NULL
        AND (
            to_tsvector('english', COALESCE(e.value::text, '')) @@ plainto_tsquery('english', p_query) OR
            to_tsvector('english', COALESCE(e.metadata->>'notes', '')) @@ plainto_tsquery('english', p_query) OR
            to_tsvector('english', array_to_string(ARRAY(SELECT jsonb_array_elements_text(e.metadata->'tags')), ' ')) @@ plainto_tsquery('english', p_query) OR
            similarity(e.value::text, p_query) > 0.1
        )
    ORDER BY relevance_score DESC, e.timestamp DESC
    LIMIT p_limit OFFSET p_offset;
END;
$$ LANGUAGE plpgsql;

-- Create a function for tag suggestions
CREATE OR REPLACE FUNCTION get_tag_suggestions(
    p_user_id UUID,
    p_partial_tag TEXT,
    p_limit INTEGER DEFAULT 10
)
RETURNS TABLE (tag TEXT, usage_count BIGINT) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        tag_value as tag,
        COUNT(*) as usage_count
    FROM (
        SELECT jsonb_array_elements_text(metadata->'tags') as tag_value
        FROM entries
        WHERE user_id = p_user_id 
            AND deleted_at IS NULL
            AND metadata->'tags' IS NOT NULL
    ) tags
    WHERE tag_value ILIKE p_partial_tag || '%'
    GROUP BY tag_value
    ORDER BY usage_count DESC, tag_value
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- Create triggers to update search analytics
CREATE OR REPLACE FUNCTION update_search_stats_trigger()
RETURNS TRIGGER AS $$
BEGIN
    -- Refresh materialized view daily
    IF TG_OP = 'INSERT' AND NEW.created_at::date != OLD.created_at::date THEN
        PERFORM refresh_search_performance_stats();
    END IF;
    
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Only create trigger if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_trigger 
        WHERE tgname = 'search_analytics_stats_trigger'
    ) THEN
        CREATE TRIGGER search_analytics_stats_trigger
            AFTER INSERT OR UPDATE ON search_analytics
            FOR EACH ROW
            EXECUTE FUNCTION update_search_stats_trigger();
    END IF;
END $$;

-- Grant permissions
GRANT SELECT, INSERT, UPDATE, DELETE ON saved_searches TO your_app_user;
GRANT SELECT, INSERT ON search_analytics TO your_app_user;
GRANT SELECT ON search_performance_stats TO your_app_user;
GRANT EXECUTE ON FUNCTION search_entries_advanced(UUID, TEXT, INTEGER, INTEGER) TO your_app_user;
GRANT EXECUTE ON FUNCTION get_tag_suggestions(UUID, TEXT, INTEGER) TO your_app_user;

-- Add comments for documentation
COMMENT ON TABLE saved_searches IS 'User-defined search queries that can be saved and reused';
COMMENT ON TABLE search_analytics IS 'Analytics data for search queries and user interactions';
COMMENT ON MATERIALIZED VIEW search_performance_stats IS 'Aggregated search performance metrics';
COMMENT ON FUNCTION search_entries_advanced IS 'Advanced full-text search with relevance ranking';
COMMENT ON FUNCTION get_tag_suggestions IS 'Get tag suggestions based on partial input';