#!/bin/bash

# mLog Development Environment Reset Script

echo "🔄 Resetting mLog development environment..."

# Stop services and remove volumes
docker-compose -f docker-compose.dev.yml down -v

# Remove any orphaned containers
docker-compose -f docker-compose.dev.yml rm -f

# Rebuild and start fresh
echo "🏗️ Rebuilding and starting fresh environment..."
docker-compose -f docker-compose.dev.yml up --build -d

echo "✅ Development environment reset complete!"