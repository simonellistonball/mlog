-- Create test database for running tests
-- This script runs automatically when the PostgreSQL container starts

-- Create test database
CREATE DATABASE mlog_test OWNER mlog_user;

-- Connect to test database and set permissions
\c mlog_test;

-- Grant all privileges on the test database
GRANT ALL PRIVILEGES ON DATABASE mlog_test TO mlog_user;
GRANT ALL ON SCHEMA public TO mlog_user;

-- Grant default privileges for future objects
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO mlog_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO mlog_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON FUNCTIONS TO mlog_user;