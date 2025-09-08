#!/bin/bash

# mLog Development Environment Setup Script

set -e

echo "🚀 Setting up mLog development environment..."

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo "❌ Docker is not running. Please start Docker and try again."
    exit 1
fi

# Check if .env file exists, if not copy from example
if [ ! -f .env ]; then
    echo "📋 Creating .env file from .env.example..."
    cp .env.example .env
    echo "✅ .env file created. Please review and update as needed."
fi

# Build and start services
echo "🏗️ Building and starting services..."
docker-compose -f docker-compose.dev.yml up --build -d

# Wait for services to be healthy
echo "⏳ Waiting for services to be ready..."
sleep 10

# Check service health
echo "🏥 Checking service health..."
docker-compose -f docker-compose.dev.yml ps

# Setup test database
echo "🧪 Setting up test database..."
docker exec mlog-postgres /bin/bash -c "PGPASSWORD=mlog_password psql -h postgres -U mlog_user -d mlog_dev -c 'CREATE DATABASE mlog_test;' || echo 'Test database already exists'"

echo "✅ Development environment is ready!"
echo ""
echo "🌐 Available services:"
echo "  - Backend API: http://localhost:3000"
echo "  - PostgreSQL: localhost:5432"
echo "  - Redis: localhost:6379"
echo "  - pgAdmin: http://localhost:5050"
echo "  - Redis Commander: http://localhost:8081"
echo ""
echo "📖 Useful commands:"
echo "  - View logs: docker-compose -f docker-compose.dev.yml logs -f"
echo "  - Stop services: docker-compose -f docker-compose.dev.yml down"
echo "  - Reset database: docker-compose -f docker-compose.dev.yml down -v"