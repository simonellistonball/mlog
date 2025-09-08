# mLog Technical Architecture

## Overview

This document outlines the technical architecture for the mLog universal life logging platform, focusing on Phase 1 implementation (Backend + PWA MVP) while establishing patterns for future platform expansion.

## System Architecture

### High-Level Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   PWA Client    │    │  Mobile Apps    │    │   MCP Server    │
│                 │    │ (iOS/Android)   │    │  (Future)       │
└─────────┬───────┘    └─────────┬───────┘    └─────────┬───────┘
          │                      │                      │
          └──────────────────────┼──────────────────────┘
                                 │
                    ┌─────────────▼───────────┐
                    │      API Gateway       │
                    │   (Load Balancer)      │
                    └─────────────┬───────────┘
                                 │
              ┌──────────────────┼──────────────────┐
              │                  │                  │
    ┌─────────▼────────┐ ┌──────▼──────┐ ┌────────▼────────┐
    │ Authentication   │ │   Logging   │ │   Analytics     │
    │    Service       │ │   Service   │ │    Service      │
    └─────────┬────────┘ └──────┬──────┘ └────────┬────────┘
              │                 │                 │
              └─────────────────┼─────────────────┘
                               │
                  ┌─────────────▼───────────┐
                  │    Data Layer          │
                  │                        │
                  │ ┌─────────┐ ┌────────┐ │
                  │ │PostgreSQL│ │ Redis  │ │
                  │ │         │ │        │ │
                  │ └─────────┘ └────────┘ │
                  └────────────────────────┘
```

## Technology Stack

### Backend (Node.js)
- **Runtime**: Node.js 20+ with TypeScript
- **Framework**: Fastify with plugins
- **Database**: PostgreSQL 15+ (primary)
- **Cache**: Redis 7+ (sessions, rate limiting)
- **Queue**: Redis Bull for background jobs
- **Storage**: AWS S3 (file storage)
- **Monitoring**: OpenTelemetry + Prometheus
- **Testing**: Jest + Supertest

### PWA (React)
- **Framework**: React 19+ with TypeScript
- **State Management**: Zustand
- **UI Library**: Radix UI + Tailwind CSS
- **Local Storage**: IndexedDB (via Dexie.js)
- **Service Worker**: Workbox
- **Build Tool**: Vite
- **Testing**: Vitest + React Testing Library

### Shared Infrastructure
- **API Schema**: OpenAPI 3.0
- **Authentication**: JWT with refresh tokens
- **Real-time**: WebSockets (Socket.io)
- **Deployment**: Docker + Kubernetes
- **CI/CD**: GitHub Actions

## Data Architecture

### Core Data Models

```typescript
// User Entity
interface User {
  id: string;
  email: string;
  createdAt: Date;
  updatedAt: Date;
  subscriptionTier: 'FREE' | 'PRO' | 'TEAM';
  timezone: string;
  preferences: UserPreferences;
}

// Metric Definition
interface Metric {
  id: string;
  userId: string;
  name: string;
  type: 'NUMBER' | 'SCALE' | 'BOOLEAN' | 'TEXT' | 'DURATION' | 'CHOICE';
  config: MetricConfig;
  isTemplate: boolean;
  category: string;
  icon: string;
  color: string;
  createdAt: Date;
}

// Log Entry
interface Entry {
  id: string;
  userId: string;
  metricId: string;
  value: JsonValue;
  loggedAt: Date;
  createdAt: Date;
  updatedAt: Date;
  deviceId: string;
  syncVersion: number;
  deletedAt?: Date;
  tags: string[];
  location?: GeolocationCoordinates;
  attachments: string[];
}

// Sync State
interface SyncState {
  userId: string;
  deviceId: string;
  lastSyncVersion: number;
  lastSyncAt: Date;
}
```

### Database Schema

```sql
-- Core tables for Phase 1
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255),
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    subscription_tier VARCHAR(50) DEFAULT 'FREE',
    timezone VARCHAR(50) DEFAULT 'UTC',
    preferences JSONB DEFAULT '{}',
    deleted_at TIMESTAMP
);

CREATE TABLE metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL,
    config JSONB DEFAULT '{}',
    is_template BOOLEAN DEFAULT false,
    category VARCHAR(100),
    icon VARCHAR(100),
    color VARCHAR(7),
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    deleted_at TIMESTAMP
);

CREATE TABLE entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    metric_id UUID REFERENCES metrics(id) ON DELETE CASCADE,
    value JSONB NOT NULL,
    logged_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    device_id VARCHAR(255),
    sync_version BIGSERIAL,
    deleted_at TIMESTAMP,
    tags TEXT[] DEFAULT '{}',
    location JSONB,
    attachments TEXT[] DEFAULT '{}'
);

CREATE TABLE sync_state (
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255),
    last_sync_version BIGINT DEFAULT 0,
    last_sync_at TIMESTAMP DEFAULT NOW(),
    PRIMARY KEY (user_id, device_id)
);

-- Indexes for performance
CREATE INDEX idx_entries_user_logged_at ON entries(user_id, logged_at DESC);
CREATE INDEX idx_entries_metric_logged_at ON entries(metric_id, logged_at DESC);
CREATE INDEX idx_entries_sync_version ON entries(sync_version);
CREATE INDEX idx_metrics_user_type ON metrics(user_id, type);
CREATE INDEX idx_entries_value_gin ON entries USING gin(value);
```

## API Design

### Authentication Endpoints
```
POST /auth/register
POST /auth/login
POST /auth/refresh
POST /auth/logout
DELETE /auth/account
```

### Core API Endpoints
```
# Users
GET /api/v1/users/profile
PUT /api/v1/users/profile
GET /api/v1/users/preferences
PUT /api/v1/users/preferences

# Metrics
GET /api/v1/metrics
POST /api/v1/metrics
GET /api/v1/metrics/{id}
PUT /api/v1/metrics/{id}
DELETE /api/v1/metrics/{id}
GET /api/v1/metrics/templates

# Entries
GET /api/v1/entries
POST /api/v1/entries
POST /api/v1/entries/batch
GET /api/v1/entries/{id}
PUT /api/v1/entries/{id}
DELETE /api/v1/entries/{id}

# Sync
GET /api/v1/sync/delta?since={version}
POST /api/v1/sync/upload
GET /api/v1/sync/status

# Analytics (Phase 2)
GET /api/v1/analytics/dashboard
GET /api/v1/analytics/insights
GET /api/v1/analytics/trends
```

## Synchronization Strategy

### Delta Sync Protocol

```typescript
// Sync request from client
interface SyncRequest {
  deviceId: string;
  lastSyncVersion: number;
  changes: SyncChange[];
}

interface SyncChange {
  entityType: 'metric' | 'entry';
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  data?: JsonValue;
  clientTimestamp: Date;
}

// Sync response from server
interface SyncResponse {
  newSyncVersion: number;
  changes: SyncChange[];
  conflicts: ConflictResolution[];
}
```

### Conflict Resolution

1. **Last-Write-Wins**: Default strategy for simple updates
2. **Field-Level Merge**: For structured data with non-overlapping changes
3. **User Choice**: Present conflicts to user for manual resolution
4. **Tombstone Records**: For proper deletion handling

## Security Architecture

### Authentication Flow
1. User registers/logs in with email/password or OAuth
2. Server returns JWT access token + refresh token
3. Client stores tokens securely (httpOnly cookies for web)
4. Access token expires in 15 minutes, refresh token in 7 days
5. Client automatically refreshes tokens

### Data Protection
- **In Transit**: TLS 1.3 encryption
- **At Rest**: AES-256 encryption for sensitive data
- **Authentication**: JWT with short expiration
- **Authorization**: RBAC with user/admin roles
- **Rate Limiting**: Per-user and per-endpoint limits

## PWA Architecture

### Service Worker Strategy
```typescript
// Install event - cache core assets
self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => {
      return cache.addAll(CORE_ASSETS);
    })
  );
});

// Fetch event - network first for API, cache first for assets
self.addEventListener('fetch', (event) => {
  if (event.request.url.includes('/api/')) {
    event.respondWith(networkFirstStrategy(event.request));
  } else {
    event.respondWith(cacheFirstStrategy(event.request));
  }
});
```

### Offline Support
- **Local Storage**: IndexedDB for structured data
- **Sync Queue**: Store failed requests for retry
- **Optimistic Updates**: Update UI immediately, sync in background
- **Conflict Resolution**: Handle offline/online data conflicts

### State Management
```typescript
// Zustand store structure
interface AppState {
  // User state
  user: User | null;
  isAuthenticated: boolean;
  
  // Data state
  metrics: Metric[];
  entries: Entry[];
  
  // UI state
  isOnline: boolean;
  syncStatus: 'idle' | 'syncing' | 'error';
  
  // Actions
  login: (credentials: LoginCredentials) => Promise<void>;
  logout: () => void;
  createEntry: (entry: CreateEntryRequest) => Promise<void>;
  syncData: () => Promise<void>;
}
```

## Performance Requirements

### Backend Performance
- **API Response Time**: <200ms p95
- **Database Query Time**: <50ms p95
- **Sync Processing**: <500ms for typical payload
- **Concurrent Users**: 10,000 per instance
- **Uptime**: 99.9% SLA

### PWA Performance
- **Time to Interactive**: <2 seconds
- **First Contentful Paint**: <1 second
- **Log Creation**: <100ms local response
- **Offline Capability**: Full functionality
- **Bundle Size**: <500KB gzipped

## Monitoring & Observability

### Metrics Collection
- **System Metrics**: CPU, memory, disk, network
- **Application Metrics**: Request rate, latency, errors
- **Business Metrics**: User activity, log creation rate
- **Performance Metrics**: Database performance, sync success rate

### Logging Strategy
- **Structured Logging**: JSON format with correlation IDs
- **Log Levels**: ERROR, WARN, INFO, DEBUG
- **Sensitive Data**: Exclude PII from logs
- **Retention**: 30 days for INFO+, 7 days for DEBUG

### Health Checks
```typescript
// Health check endpoints
GET /health - Basic health status
GET /health/ready - Readiness probe
GET /health/live - Liveness probe
GET /health/detailed - Detailed system status
```

## Development Workflow

### Project Structure
```
mlog/
├── backend/
│   ├── src/
│   │   ├── services/
│   │   ├── routes/
│   │   ├── models/
│   │   ├── middleware/
│   │   └── utils/
│   ├── tests/
│   └── package.json
├── pwa/
│   ├── src/
│   │   ├── components/
│   │   ├── pages/
│   │   ├── stores/
│   │   ├── services/
│   │   └── utils/
│   ├── public/
│   └── package.json
├── shared/
│   ├── types/
│   └── utils/
└── docs/
```

### Testing Strategy
- **Unit Tests**: 80%+ coverage for business logic
- **Integration Tests**: API endpoints and database operations
- **E2E Tests**: Critical user flows
- **Performance Tests**: Load testing for scalability

### Deployment Pipeline
1. **Local Development**: Docker Compose for full stack
2. **CI/CD**: GitHub Actions for automated testing/deployment
3. **Staging**: Production-like environment for testing
4. **Production**: Kubernetes deployment with rolling updates

## Next Steps

1. **Setup Development Environment**
   - Initialize backend project with Fastify
   - Setup PostgreSQL and Redis
   - Create PWA project with React + Vite

2. **Implement Core Authentication**
   - User registration and login
   - JWT token management
   - Password security

3. **Build Basic Logging System**
   - Metric definition endpoints
   - Entry creation and retrieval
   - Basic sync functionality

4. **Develop PWA Interface**
   - Authentication screens
   - Quick logging interface
   - Offline support

This architecture provides a solid foundation for Phase 1 while establishing patterns that will scale through all development phases.