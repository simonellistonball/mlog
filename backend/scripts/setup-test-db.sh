#!/bin/bash
set -e

# Database connection details
POSTGRES_HOST="${POSTGRES_HOST:-postgres}"
POSTGRES_PORT="${POSTGRES_PORT:-5432}"
POSTGRES_USER="${POSTGRES_USER:-postgres}"
POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-postgres}"
POSTGRES_DB="${POSTGRES_DB:-postgres}"

# Test database details
TEST_DB_NAME="mlog_test"
TEST_DB_USER="mlog_user"
TEST_DB_PASSWORD="mlog_password"

echo "Setting up test database..."

# Wait for PostgreSQL to be ready
until PGPASSWORD=$POSTGRES_PASSWORD psql -h $POSTGRES_HOST -p $POSTGRES_PORT -U $POSTGRES_USER -d $POSTGRES_DB -c '\q' 2>/dev/null; do
  echo "Waiting for PostgreSQL to be ready..."
  sleep 2
done

echo "PostgreSQL is ready!"

# Create test database and user
PGPASSWORD=$POSTGRES_PASSWORD psql -h $POSTGRES_HOST -p $POSTGRES_PORT -U $POSTGRES_USER -d $POSTGRES_DB <<-EOSQL
  -- Create user if not exists
  DO \$\$
  BEGIN
    IF NOT EXISTS (SELECT FROM pg_user WHERE usename = '$TEST_DB_USER') THEN
      CREATE USER $TEST_DB_USER WITH PASSWORD '$TEST_DB_PASSWORD';
    END IF;
  END
  \$\$;

  -- Drop test database if exists (for clean test runs)
  DROP DATABASE IF EXISTS $TEST_DB_NAME;
  
  -- Create test database
  CREATE DATABASE $TEST_DB_NAME OWNER $TEST_DB_USER;
  
  -- Grant all privileges
  GRANT ALL PRIVILEGES ON DATABASE $TEST_DB_NAME TO $TEST_DB_USER;
EOSQL

echo "Test database '$TEST_DB_NAME' created successfully!"

# Connect to the test database and set up schema permissions
PGPASSWORD=$POSTGRES_PASSWORD psql -h $POSTGRES_HOST -p $POSTGRES_PORT -U $POSTGRES_USER -d $TEST_DB_NAME <<-EOSQL
  -- Grant schema permissions
  GRANT ALL ON SCHEMA public TO $TEST_DB_USER;
  
  -- Grant default privileges for future objects
  ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO $TEST_DB_USER;
  ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO $TEST_DB_USER;
  ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON FUNCTIONS TO $TEST_DB_USER;
EOSQL

echo "Test database setup complete!"