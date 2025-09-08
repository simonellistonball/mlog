-- Initialize mLog database
-- This script runs when the PostgreSQL container starts for the first time

-- Create extension for UUID generation
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create extension for full-text search
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- Set timezone
SET timezone = 'UTC';

-- Create initial roles if needed
-- (The main database and user are created by the container environment variables)

-- Apply initial schema
\i /docker-entrypoint-initdb.d/001_initial_schema.sql

-- Apply sample data (only in development)
\i /docker-entrypoint-initdb.d/001_sample_data.sql