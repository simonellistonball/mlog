# Development Environment Setup

## Overview

This document provides comprehensive instructions for setting up the mLog development environment using Dev Containers. The entire stack runs in containerized environments, ensuring consistency across all developer machines and eliminating "works on my machine" issues.

## Development Container Architecture

### Container Structure

```
mlog/
├── .devcontainer/
│   ├── devcontainer.json          # Main dev container config
│   ├── docker-compose.yml         # Multi-service development
│   ├── Dockerfile.dev             # Development environment image
│   └── postCreateCommand.sh       # Setup automation
├── .devcontainer-test/
│   ├── devcontainer.json          # Test environment config
│   ├── docker-compose.test.yml    # Test services
│   └── Dockerfile.test            # Test environment image
└── scripts/
    ├── setup-dev.sh               # Development setup
    ├── setup-test.sh              # Test environment setup
    └── health-check.sh            # Environment verification
```

### Service Architecture

The development environment consists of multiple containers:

- **App Container**: Main development workspace (Node.js, TypeScript, tools)
- **Database**: PostgreSQL 15 with development data
- **Cache**: Redis 7 for sessions and caching
- **Test Database**: Isolated PostgreSQL for testing
- **Monitoring**: Local observability stack (optional)

## Prerequisites

### Required Software

- **Visual Studio Code** with Dev Containers extension
- **Docker Desktop** (latest stable version)
- **Git** (2.30+)
- **Node.js** 20+ (for local tooling, optional)

### System Requirements

- **RAM**: 8GB minimum, 16GB recommended
- **Storage**: 10GB available space
- **CPU**: 4+ cores recommended
- **OS**: Windows 10+, macOS 10.15+, or Linux

### VSCode Extensions (Auto-installed)

```json
// .devcontainer/devcontainer.json extensions
"extensions": [
  "ms-vscode.vscode-typescript-next",
  "bradlc.vscode-tailwindcss",
  "ms-vscode.vscode-json",
  "esbenp.prettier-vscode",
  "dbaeumer.vscode-eslint",
  "ms-vscode.vscode-jest",
  "ms-playwright.playwright",
  "humao.rest-client",
  "redhat.vscode-yaml",
  "ms-vscode-remote.remote-containers"
]
```

## Development Container Configuration

### Main Development Container

```json
// .devcontainer/devcontainer.json
{
  "name": "mLog Development",
  "dockerComposeFile": "docker-compose.yml",
  "service": "app",
  "workspaceFolder": "/workspace",

  "features": {
    "ghcr.io/devcontainers/features/node:1": {
      "version": "20",
      "nodeGypDependencies": true
    },
    "ghcr.io/devcontainers/features/git:1": {
      "version": "latest"
    },
    "ghcr.io/devcontainers/features/github-cli:1": {
      "version": "latest"
    },
    "ghcr.io/devcontainers/features/docker-in-docker:2": {
      "version": "latest",
      "moby": true
    }
  },

  "customizations": {
    "vscode": {
      "settings": {
        "typescript.preferences.quoteStyle": "single",
        "editor.formatOnSave": true,
        "editor.codeActionsOnSave": {
          "source.fixAll.eslint": true
        },
        "files.exclude": {
          "**/node_modules": true,
          "**/dist": true,
          "**/.git": true
        }
      },
      "extensions": [
        "ms-vscode.vscode-typescript-next",
        "bradlc.vscode-tailwindcss",
        "esbenp.prettier-vscode",
        "dbaeumer.vscode-eslint",
        "ms-vscode.vscode-jest",
        "ms-playwright.playwright"
      ]
    }
  },

  "forwardPorts": [3000, 3001, 5432, 6379],
  "portsAttributes": {
    "3000": {
      "label": "PWA Frontend",
      "onAutoForward": "notify"
    },
    "3001": {
      "label": "Backend API",
      "onAutoForward": "notify"
    },
    "5432": {
      "label": "PostgreSQL",
      "onAutoForward": "silent"
    },
    "6379": {
      "label": "Redis",
      "onAutoForward": "silent"
    }
  },

  "postCreateCommand": ".devcontainer/postCreateCommand.sh",
  "remoteUser": "node",
  "mounts": [
    "source=${localWorkspaceFolder}/.env.local,target=/workspace/.env.local,type=bind,consistency=cached",
    "source=mlog-node-modules,target=/workspace/node_modules,type=volume"
  ]
}
```

### Docker Compose for Development

```yaml
# .devcontainer/docker-compose.yml
version: "3.8"

services:
  app:
    build:
      context: ..
      dockerfile: .devcontainer/Dockerfile.dev
    volumes:
      - ..:/workspace:cached
      - mlog-node-modules:/workspace/node_modules
    command: sleep infinity
    environment:
      - NODE_ENV=development
      - DATABASE_URL=postgresql://mlog:mlog@db:5432/mlog_dev
      - REDIS_URL=redis://redis:6379
      - JWT_SECRET=dev-secret-key-change-in-production
      - API_PORT=3001
      - PWA_PORT=3000
    depends_on:
      - db
      - redis
    networks:
      - mlog-dev

  db:
    image: postgres:15
    restart: unless-stopped
    environment:
      POSTGRES_DB: mlog_dev
      POSTGRES_USER: mlog
      POSTGRES_PASSWORD: mlog
      POSTGRES_MULTIPLE_DATABASES: mlog_test
    volumes:
      - postgres-data:/var/lib/postgresql/data
      - ../scripts/init-test-db.sql:/docker-entrypoint-initdb.d/init-test-db.sql
    ports:
      - "5432:5432"
    networks:
      - mlog-dev

  redis:
    image: redis:7-alpine
    restart: unless-stopped
    volumes:
      - redis-data:/data
    ports:
      - "6379:6379"
    networks:
      - mlog-dev

  # Optional: Local monitoring stack
  prometheus:
    image: prom/prometheus:latest
    ports:
      - "9090:9090"
    volumes:
      - ../monitoring/prometheus.yml:/etc/prometheus/prometheus.yml
    networks:
      - mlog-dev
    profiles:
      - monitoring

  grafana:
    image: grafana/grafana:latest
    ports:
      - "3100:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin
    volumes:
      - grafana-data:/var/lib/grafana
    networks:
      - mlog-dev
    profiles:
      - monitoring

  # OpenTelemetry Collector
  otel-collector:
    image: otel/opentelemetry-collector-contrib:latest
    command: ["--config=/etc/otel-collector-config.yml"]
    volumes:
      - ../monitoring/otel-collector-config.yml:/etc/otel-collector-config.yml
    ports:
      - "4317:4317" # OTLP gRPC receiver
      - "4318:4318" # OTLP HTTP receiver
      - "8889:8889" # Prometheus metrics
    depends_on:
      - jaeger
    networks:
      - mlog-dev
    profiles:
      - monitoring

  # Jaeger for distributed tracing
  jaeger:
    image: jaegertracing/all-in-one:latest
    environment:
      - COLLECTOR_OTLP_ENABLED=true
    ports:
      - "16686:16686" # Jaeger UI
      - "14250:14250" # Jaeger gRPC
      - "14268:14268" # Jaeger HTTP
    networks:
      - mlog-dev
    profiles:
      - monitoring

volumes:
  mlog-node-modules:
  postgres-data:
  redis-data:
  grafana-data:

networks:
  mlog-dev:
    driver: bridge
```

### Development Dockerfile

```dockerfile
# .devcontainer/Dockerfile.dev
FROM node:22-bullseye

# Install system dependencies
RUN apt-get update && apt-get install -y \
    git \
    curl \
    wget \
    unzip \
    postgresql-client \
    redis-tools \
    && rm -rf /var/lib/apt/lists/*

# Install global development tools
RUN npm install -g \
    typescript \
    ts-node \
    nodemon \
    @playwright/test \
    prisma \
    @nestjs/cli

# Set up workspace
WORKDIR /workspace
USER node

# Install browser dependencies for Playwright
RUN npx playwright install --with-deps chromium firefox webkit

# Create development directories
RUN mkdir -p /home/node/.vscode-server/extensions \
    && mkdir -p /home/node/.npm-global

# Set npm global directory
ENV NPM_CONFIG_PREFIX=/home/node/.npm-global
ENV PATH=$PATH:/home/node/.npm-global/bin

# Configure git (will be overridden by user config)
RUN git config --global user.email "dev@mlog.local" \
    && git config --global user.name "Dev User"

# Keep container running
CMD ["sleep", "infinity"]
```

### Post-Create Setup Script

```bash
#!/bin/bash
# .devcontainer/postCreateCommand.sh

set -e

echo "🚀 Setting up mLog development environment..."

# Install dependencies
echo "📦 Installing dependencies..."
npm install

# Setup environment files
echo "⚙️ Setting up environment configuration..."
if [ ! -f .env.local ]; then
    cp .env.example .env.local
    echo "Created .env.local from template"
fi

# Wait for database to be ready
echo "🗄️ Waiting for database..."
until pg_isready -h db -p 5432 -U mlog; do
    echo "Waiting for PostgreSQL..."
    sleep 2
done

# Run database migrations
echo "🔄 Running database migrations..."
cd backend && npm run migrate:dev && cd ..

# Seed development data
echo "🌱 Seeding development data..."
cd backend && npm run seed:dev && cd ..

# Install Playwright browsers
echo "🎭 Installing Playwright browsers..."
npx playwright install

# Build initial projects
echo "🔨 Building projects..."
npm run build:dev

# Setup git hooks
echo "🪝 Setting up git hooks..."
npx husky install

echo "✅ Development environment setup complete!"
echo ""
echo "🌐 Available services:"
echo "  - PWA Frontend: http://localhost:3000"
echo "  - Backend API: http://localhost:3001"
echo "  - API Docs: http://localhost:3001/docs"
echo "  - Database: localhost:5432"
echo "  - Redis: localhost:6379"
echo ""
echo "🧪 Run tests with: npm test"
echo "🚀 Start development with: npm run dev"
```

## Test Environment Container

### Test Container Configuration

```json
// .devcontainer-test/devcontainer.json
{
  "name": "mLog Testing",
  "dockerComposeFile": "docker-compose.test.yml",
  "service": "test",
  "workspaceFolder": "/workspace",

  "features": {
    "ghcr.io/devcontainers/features/node:1": {
      "version": "20"
    }
  },

  "customizations": {
    "vscode": {
      "settings": {
        "typescript.preferences.quoteStyle": "single",
        "jest.autoRun": "off",
        "jest.showCoverageOnLoad": true
      },
      "extensions": [
        "ms-vscode.vscode-jest",
        "ms-playwright.playwright",
        "hbenl.vscode-test-explorer"
      ]
    }
  },

  "forwardPorts": [5433, 6380],
  "postCreateCommand": ".devcontainer-test/postCreateCommand.sh",
  "remoteUser": "node"
}
```

### Test Docker Compose

```yaml
# .devcontainer-test/docker-compose.test.yml
version: "3.8"

services:
  test:
    build:
      context: ..
      dockerfile: .devcontainer-test/Dockerfile.test
    volumes:
      - ..:/workspace:cached
      - mlog-test-node-modules:/workspace/node_modules
    command: sleep infinity
    environment:
      - NODE_ENV=test
      - DATABASE_URL=postgresql://mlog:mlog@test-db:5432/mlog_test
      - REDIS_URL=redis://test-redis:6379
      - JWT_SECRET=test-secret-key
    depends_on:
      - test-db
      - test-redis
    networks:
      - mlog-test

  test-db:
    image: postgres:15
    environment:
      POSTGRES_DB: mlog_test
      POSTGRES_USER: mlog
      POSTGRES_PASSWORD: mlog
    volumes:
      - test-postgres-data:/var/lib/postgresql/data
    ports:
      - "5433:5432"
    networks:
      - mlog-test

  test-redis:
    image: redis:7-alpine
    volumes:
      - test-redis-data:/data
    ports:
      - "6380:6379"
    networks:
      - mlog-test

volumes:
  mlog-test-node-modules:
  test-postgres-data:
  test-redis-data:

networks:
  mlog-test:
    driver: bridge
```

## Project Structure and Scripts

### Package.json Scripts

```json
{
  "scripts": {
    "dev": "concurrently \"npm run dev:backend\" \"npm run dev:pwa\"",
    "dev:backend": "cd backend && npm run dev",
    "dev:pwa": "cd pwa && npm run dev",

    "build": "npm run build:backend && npm run build:pwa",
    "build:backend": "cd backend && npm run build",
    "build:pwa": "cd pwa && npm run build",
    "build:dev": "npm run build",

    "test": "npm run test:backend && npm run test:pwa",
    "test:backend": "cd backend && npm run test",
    "test:pwa": "cd pwa && npm run test",
    "test:e2e": "npx playwright test",
    "test:watch": "concurrently \"npm run test:backend -- --watch\" \"npm run test:pwa -- --watch\"",

    "lint": "npm run lint:backend && npm run lint:pwa",
    "lint:backend": "cd backend && npm run lint",
    "lint:pwa": "cd pwa && npm run lint",
    "lint:fix": "npm run lint:backend -- --fix && npm run lint:pwa -- --fix",

    "type-check": "npm run type-check:backend && npm run type-check:pwa",
    "type-check:backend": "cd backend && npm run type-check",
    "type-check:pwa": "cd pwa && npm run type-check",

    "db:migrate": "cd backend && npm run migrate",
    "db:seed": "cd backend && npm run seed:dev",
    "db:reset": "cd backend && npm run db:reset",

    "docker:dev": "docker-compose -f .devcontainer/docker-compose.yml up -d",
    "docker:test": "docker-compose -f .devcontainer-test/docker-compose.test.yml up -d",
    "docker:down": "docker-compose -f .devcontainer/docker-compose.yml down && docker-compose -f .devcontainer-test/docker-compose.test.yml down",

    "setup:dev": "./scripts/setup-dev.sh",
    "setup:test": "./scripts/setup-test.sh",
    "health-check": "./scripts/health-check.sh"
  }
}
```

### Development Setup Script

```bash
#!/bin/bash
# scripts/setup-dev.sh

set -e

echo "🔧 Setting up mLog development environment..."

# Check prerequisites
command -v docker >/dev/null 2>&1 || { echo "❌ Docker is required but not installed."; exit 1; }
command -v node >/dev/null 2>&1 || { echo "❌ Node.js is required but not installed."; exit 1; }

# Create environment file if it doesn't exist
if [ ! -f .env.local ]; then
    cat > .env.local << EOF
# Development Environment Configuration
NODE_ENV=development
DATABASE_URL=postgresql://mlog:mlog@localhost:5432/mlog_dev
REDIS_URL=redis://localhost:6379
JWT_SECRET=dev-secret-key-change-in-production
API_PORT=3001
PWA_PORT=3000
LOG_LEVEL=debug

# Optional: Third-party service keys for development
# SENDGRID_API_KEY=your-sendgrid-key
# AWS_ACCESS_KEY_ID=your-aws-key
# AWS_SECRET_ACCESS_KEY=your-aws-secret
EOF
    echo "✅ Created .env.local file"
fi

# Install root dependencies
echo "📦 Installing root dependencies..."
npm install

# Install backend dependencies
echo "📦 Installing backend dependencies..."
cd backend && npm install && cd ..

# Install PWA dependencies
echo "📦 Installing PWA dependencies..."
cd pwa && npm install && cd ..

# Setup git hooks
echo "🪝 Setting up git hooks..."
npx husky install
npx husky add .husky/pre-commit "npm run lint && npm run type-check"
npx husky add .husky/pre-push "npm test"

echo "✅ Development environment setup complete!"
echo ""
echo "🚀 Next steps:"
echo "  1. Open project in VS Code"
echo "  2. Install 'Dev Containers' extension"
echo "  3. Run 'Dev Containers: Reopen in Container'"
echo "  4. Wait for automatic setup to complete"
echo ""
echo "📖 For more information, see the Development Environment documentation"
```

### Health Check Script

```bash
#!/bin/bash
# scripts/health-check.sh

set -e

echo "🏥 Running health checks for mLog development environment..."

# Function to check if service is running
check_service() {
    local service=$1
    local url=$2
    local expected_status=${3:-200}

    echo -n "Checking $service..."
    if curl -s -o /dev/null -w "%{http_code}" "$url" | grep -q "$expected_status"; then
        echo " ✅"
    else
        echo " ❌"
        return 1
    fi
}

# Function to check database connectivity
check_database() {
    echo -n "Checking PostgreSQL..."
    if pg_isready -h localhost -p 5432 -U mlog > /dev/null 2>&1; then
        echo " ✅"
    else
        echo " ❌"
        return 1
    fi
}

# Function to check Redis connectivity
check_redis() {
    echo -n "Checking Redis..."
    if redis-cli -h localhost -p 6379 ping > /dev/null 2>&1; then
        echo " ✅"
    else
        echo " ❌"
        return 1
    fi
}

# Run checks
check_database
check_redis
check_service "Backend API" "http://localhost:3001/health"
check_service "PWA Frontend" "http://localhost:3000" "200"

echo ""
echo "🎉 All health checks passed!"
echo ""
echo "🌐 Available services:"
echo "  - PWA Frontend: http://localhost:3000"
echo "  - Backend API: http://localhost:3001"
echo "  - API Documentation: http://localhost:3001/docs"
echo "  - Database: localhost:5432 (user: mlog, db: mlog_dev)"
echo "  - Redis: localhost:6379"
```

## Environment Variables

### Development Environment Variables

```bash
# .env.example
# Copy this file to .env.local and customize for your development environment

# Application Environment
NODE_ENV=development
LOG_LEVEL=debug

# Database Configuration
DATABASE_URL=postgresql://mlog:mlog@localhost:5432/mlog_dev
DATABASE_TEST_URL=postgresql://mlog:mlog@localhost:5433/mlog_test

# Redis Configuration
REDIS_URL=redis://localhost:6379
REDIS_TEST_URL=redis://localhost:6380

# JWT Configuration
JWT_SECRET=dev-secret-key-change-in-production
JWT_EXPIRY=15m
JWT_REFRESH_EXPIRY=7d

# Server Configuration
API_PORT=3001
PWA_PORT=3000
API_HOST=0.0.0.0

# Email Configuration (Optional for development)
EMAIL_PROVIDER=console  # Options: console, sendgrid, ses
SENDGRID_API_KEY=your-sendgrid-key
SENDGRID_FROM_EMAIL=noreply@mlog.local

# File Storage (Optional for development)
STORAGE_PROVIDER=local  # Options: local, s3
AWS_REGION=us-east-1
AWS_ACCESS_KEY_ID=your-aws-key
AWS_SECRET_ACCESS_KEY=your-aws-secret
S3_BUCKET=mlog-dev-uploads

# Monitoring (Optional)
SENTRY_DSN=your-sentry-dsn
PROMETHEUS_ENABLED=true
PROMETHEUS_PORT=9090

# Feature Flags
ENABLE_VOICE_FEATURES=true
ENABLE_AI_INSIGHTS=false  # Disabled in development by default
ENABLE_ANALYTICS=true

# Third-party Integrations (Optional)
OPENAI_API_KEY=your-openai-key
GOOGLE_CLOUD_API_KEY=your-google-cloud-key
```

### VSCode Settings

```json
// .vscode/settings.json
{
  "typescript.preferences.quoteStyle": "single",
  "editor.formatOnSave": true,
  "editor.codeActionsOnSave": {
    "source.fixAll.eslint": true,
    "source.organizeImports": true
  },
  "files.exclude": {
    "**/node_modules": true,
    "**/dist": true,
    "**/.git": true,
    "**/coverage": true
  },
  "search.exclude": {
    "**/node_modules": true,
    "**/dist": true,
    "**/coverage": true
  },
  "jest.autoRun": "off",
  "jest.showCoverageOnLoad": true,
  "typescript.suggest.autoImports": true,
  "typescript.updateImportsOnFileMove.enabled": "always",
  "emmet.includeLanguages": {
    "typescript": "html",
    "typescriptreact": "html"
  },
  "tailwindCSS.includeLanguages": {
    "typescript": "html",
    "typescriptreact": "html"
  },
  "files.associations": {
    "*.css": "tailwindcss"
  }
}
```

## Development Workflow

### Daily Development Process

1. **Start Development Environment**

   ```bash
   # Open VS Code and reopen in container
   code .
   # Or manually start services
   npm run docker:dev
   npm run dev
   ```

2. **Make Changes**

   - Code changes trigger automatic reload
   - TypeScript compilation happens in watch mode
   - Tests run automatically on file changes (optional)

3. **Testing**

   ```bash
   # Run all tests
   npm test

   # Run specific test suites
   npm run test:backend
   npm run test:pwa
   npm run test:e2e

   # Watch mode for development
   npm run test:watch
   ```

4. **Code Quality Checks**

   ```bash
   # Lint code
   npm run lint

   # Type check
   npm run type-check

   # Fix auto-fixable issues
   npm run lint:fix
   ```

5. **Database Operations**

   ```bash
   # Create migration
   cd backend && npm run migrate:create -- add_user_preferences

   # Run migrations
   npm run db:migrate

   # Seed development data
   npm run db:seed

   # Reset database
   npm run db:reset
   ```

### Debugging

#### Backend Debugging

```json
// .vscode/launch.json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Debug Backend",
      "type": "node",
      "request": "launch",
      "program": "${workspaceFolder}/backend/src/index.ts",
      "outFiles": ["${workspaceFolder}/backend/dist/**/*.js"],
      "runtimeArgs": ["-r", "ts-node/register"],
      "env": {
        "NODE_ENV": "development"
      },
      "console": "integratedTerminal",
      "restart": true,
      "protocol": "inspector"
    },
    {
      "name": "Debug Tests",
      "type": "node",
      "request": "launch",
      "program": "${workspaceFolder}/node_modules/.bin/jest",
      "args": ["--runInBand"],
      "console": "integratedTerminal",
      "internalConsoleOptions": "neverOpen"
    }
  ]
}
```

#### Frontend Debugging

- Use React Developer Tools browser extension
- VS Code debugger with Chrome/Edge
- Console debugging with detailed logging

### Performance Monitoring

#### Local Development Metrics

```bash
# Monitor resource usage
docker stats

# Check database performance
cd backend && npm run db:analyze

# Profile application
npm run profile:backend
npm run profile:pwa

# Bundle size analysis
cd pwa && npm run analyze
```

## Troubleshooting

### Common Issues

#### Container Won't Start

```bash
# Check Docker daemon
docker version

# Rebuild containers
docker-compose -f .devcontainer/docker-compose.yml down
docker-compose -f .devcontainer/docker-compose.yml build --no-cache
docker-compose -f .devcontainer/docker-compose.yml up

# Check logs
docker-compose -f .devcontainer/docker-compose.yml logs
```

#### Database Connection Issues

```bash
# Check if PostgreSQL is running
docker-compose -f .devcontainer/docker-compose.yml ps

# Test connection
pg_isready -h localhost -p 5432 -U mlog

# Reset database
docker-compose -f .devcontainer/docker-compose.yml down -v
docker-compose -f .devcontainer/docker-compose.yml up
```

#### Port Conflicts

```bash
# Check what's using ports
lsof -i :3000
lsof -i :3001
lsof -i :5432

# Kill processes
kill -9 $(lsof -ti:3000)

# Use different ports
export PWA_PORT=3002
export API_PORT=3003
```

#### Slow Performance

- Increase Docker Desktop memory allocation (8GB+)
- Use volume mounts for node_modules
- Enable Docker Desktop's "Use the WSL 2 based engine" on Windows

#### Permission Issues (Linux/macOS)

```bash
# Fix file permissions
sudo chown -R $USER:$USER .

# Fix Docker permissions
sudo usermod -aG docker $USER
newgrp docker
```

### Getting Help

#### Documentation Resources

- [Dev Containers Documentation](https://code.visualstudio.com/docs/remote/containers)
- [Docker Compose Reference](https://docs.docker.com/compose/)
- [VS Code Remote Development](https://code.visualstudio.com/docs/remote/remote-overview)

#### Internal Resources

- Development team Slack channel: #mlog-dev
- Internal wiki: Development Environment Troubleshooting
- Team lead for complex issues

#### Debugging Steps

1. Check service health: `npm run health-check`
2. Review container logs: `docker-compose logs`
3. Verify environment variables: `printenv | grep MLOG`
4. Test database connectivity: `pg_isready -h localhost -p 5432 -U mlog`
5. Restart services: `docker-compose restart`

This development environment setup ensures that all developers work in identical, reproducible environments while providing flexibility for individual preferences and workflows.
