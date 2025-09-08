#!/bin/bash

# mLog Development Environment Stop Script

echo "🛑 Stopping mLog development environment..."

# Stop all services
docker-compose -f docker-compose.dev.yml down

echo "✅ Development environment stopped."
echo ""
echo "📖 To remove volumes (reset database): docker-compose -f docker-compose.dev.yml down -v"