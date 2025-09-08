# Backend Technical Design Document

## Overview

This document provides detailed technical specifications for the mLog backend service, covering Phase 1 implementation with foundation for future scaling. The backend serves as the central data layer and API for all client applications.

## Service Architecture

### Microservices Design

```
API Gateway (Fastify)
├── Authentication Service
├── User Management Service  
├── Metrics Service
├── Logging Service
├── Sync Service
└── Analytics Service (Phase 2)
```

### Technology Stack

**Core Runtime:**
- Node.js 22+ (LTS)
- TypeScript 5.0+
- Fastify 4.x (high-performance HTTP framework)

**Database & Storage:**
- PostgreSQL 15+ (primary database)
- Redis 7+ (caching, sessions, queues)
- AWS S3 (file storage, future)

**Infrastructure:**
- Docker containers
- Kubernetes orchestration
- nginx load balancer

## Database Design

### Core Schema Implementation

```sql
-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Users table with comprehensive user management
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    email_verified BOOLEAN DEFAULT false,
    email_verification_token VARCHAR(255),
    password_reset_token VARCHAR(255),
    password_reset_expires TIMESTAMP,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    last_login_at TIMESTAMP,
    subscription_tier VARCHAR(50) DEFAULT 'FREE' CHECK (subscription_tier IN ('FREE', 'PRO', 'TEAM')),
    subscription_expires TIMESTAMP,
    timezone VARCHAR(50) DEFAULT 'UTC',
    preferences JSONB DEFAULT '{}',
    deleted_at TIMESTAMP,
    
    CONSTRAINT valid_email CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

-- User sessions for device management
CREATE TABLE user_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255) NOT NULL,
    device_name VARCHAR(255),
    device_type VARCHAR(50),
    refresh_token_hash VARCHAR(255) NOT NULL,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    last_used_at TIMESTAMP DEFAULT NOW(),
    expires_at TIMESTAMP NOT NULL,
    
    UNIQUE(user_id, device_id)
);

-- Metrics definition with flexible configuration
CREATE TABLE metrics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    type VARCHAR(50) NOT NULL CHECK (type IN ('NUMBER', 'SCALE', 'BOOLEAN', 'TEXT', 'DURATION', 'CHOICE', 'PHOTO')),
    config JSONB DEFAULT '{}',
    is_template BOOLEAN DEFAULT false,
    template_id UUID REFERENCES metrics(id),
    category VARCHAR(100),
    icon VARCHAR(100),
    color VARCHAR(7) DEFAULT '#3B82F6',
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW(),
    deleted_at TIMESTAMP,
    
    CONSTRAINT valid_color CHECK (color ~* '^#[0-9A-Fa-f]{6}$')
);

-- Log entries with comprehensive metadata
CREATE TABLE entries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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
    attachments TEXT[] DEFAULT '{}',
    notes TEXT,
    
    CONSTRAINT valid_logged_at CHECK (logged_at <= NOW() + INTERVAL '1 hour'),
    CONSTRAINT valid_location CHECK (location IS NULL OR (
        location ? 'latitude' AND location ? 'longitude' AND
        (location->>'latitude')::numeric BETWEEN -90 AND 90 AND
        (location->>'longitude')::numeric BETWEEN -180 AND 180
    ))
);

-- Sync state tracking per device
CREATE TABLE sync_state (
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(255),
    last_sync_version BIGINT DEFAULT 0,
    last_sync_at TIMESTAMP DEFAULT NOW(),
    sync_conflicts JSONB DEFAULT '[]',
    
    PRIMARY KEY (user_id, device_id)
);

-- Metric templates for common use cases
CREATE TABLE metric_templates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    type VARCHAR(50) NOT NULL,
    config JSONB DEFAULT '{}',
    category VARCHAR(100),
    icon VARCHAR(100),
    color VARCHAR(7),
    is_featured BOOLEAN DEFAULT false,
    usage_count INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT NOW()
);

-- Performance indexes
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_email_verified ON users(email_verified);
CREATE INDEX idx_user_sessions_user_device ON user_sessions(user_id, device_id);
CREATE INDEX idx_user_sessions_refresh_token ON user_sessions USING hash(refresh_token_hash);
CREATE INDEX idx_metrics_user_active ON metrics(user_id, is_active) WHERE deleted_at IS NULL;
CREATE INDEX idx_metrics_templates ON metrics(is_template) WHERE is_template = true;
CREATE INDEX idx_entries_user_logged_at ON entries(user_id, logged_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_metric_logged_at ON entries(metric_id, logged_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_entries_sync_version ON entries(sync_version);
CREATE INDEX idx_entries_tags_gin ON entries USING gin(tags);
CREATE INDEX idx_entries_value_gin ON entries USING gin(value);
CREATE INDEX idx_sync_state_version ON sync_state(last_sync_version);

-- Full-text search
CREATE INDEX idx_entries_notes_fts ON entries USING gin(to_tsvector('english', notes)) WHERE notes IS NOT NULL;
```

### Migration Strategy

```typescript
// Database migration framework structure
interface Migration {
  version: string;
  description: string;
  up: (client: Client) => Promise<void>;
  down: (client: Client) => Promise<void>;
}

// Example migration
const migration_001_initial_schema: Migration = {
  version: '001',
  description: 'Initial schema creation',
  up: async (client) => {
    // Create tables, indexes, constraints
  },
  down: async (client) => {
    // Rollback changes
  }
};
```

## API Implementation

### Fastify Server Setup

```typescript
// server.ts
import Fastify from 'fastify';
import fastifyJwt from '@fastify/jwt';
import fastifyPostgres from '@fastify/postgres';
import fastifyRedis from '@fastify/redis';
import fastifyRateLimit from '@fastify/rate-limit';
import fastifyHelmet from '@fastify/helmet';
import fastifyCors from '@fastify/cors';

const server = Fastify({
  logger: {
    level: process.env.LOG_LEVEL || 'info',
    serializers: {
      req: (req) => ({
        method: req.method,
        url: req.url,
        headers: req.headers,
        remoteAddress: req.ip,
      }),
    },
  },
});

// Security plugins
await server.register(fastifyHelmet, {
  contentSecurityPolicy: {
    directives: {
      defaultSrc: ["'self'"],
      scriptSrc: ["'self'"],
      styleSrc: ["'self'", "'unsafe-inline'"],
    },
  },
});

await server.register(fastifyCors, {
  origin: process.env.ALLOWED_ORIGINS?.split(',') || ['http://localhost:3000'],
  credentials: true,
});

// Database connections
await server.register(fastifyPostgres, {
  connectionString: process.env.DATABASE_URL,
  max: 20,
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 2000,
});

await server.register(fastifyRedis, {
  host: process.env.REDIS_HOST || 'localhost',
  port: parseInt(process.env.REDIS_PORT || '6379'),
  password: process.env.REDIS_PASSWORD,
});

// Authentication
await server.register(fastifyJwt, {
  secret: process.env.JWT_SECRET!,
  sign: {
    expiresIn: '15m',
  },
});

// Rate limiting
await server.register(fastifyRateLimit, {
  max: 100,
  timeWindow: '1 minute',
  redis: server.redis,
});
```

### Authentication Service

```typescript
// services/auth.service.ts
import bcrypt from 'bcrypt';
import { randomBytes } from 'crypto';

export class AuthService {
  constructor(
    private db: FastifyPostgresDatabase,
    private redis: FastifyRedisDatabase,
    private jwt: FastifyJWT
  ) {}

  async register(email: string, password: string, deviceInfo: DeviceInfo): Promise<AuthResult> {
    // Validate input
    if (!this.isValidEmail(email)) {
      throw new BadRequestError('Invalid email format');
    }
    
    if (!this.isValidPassword(password)) {
      throw new BadRequestError('Password must be at least 8 characters with mixed case, numbers, and symbols');
    }

    // Check if user exists
    const existingUser = await this.db.oneOrNone(
      'SELECT id FROM users WHERE email = $1',
      [email.toLowerCase()]
    );
    
    if (existingUser) {
      throw new ConflictError('User already exists');
    }

    // Hash password and create user
    const passwordHash = await bcrypt.hash(password, 12);
    const emailVerificationToken = randomBytes(32).toString('hex');
    
    const user = await this.db.one(`
      INSERT INTO users (email, password_hash, email_verification_token)
      VALUES ($1, $2, $3)
      RETURNING id, email, created_at, subscription_tier
    `, [email.toLowerCase(), passwordHash, emailVerificationToken]);

    // Create session
    const session = await this.createSession(user.id, deviceInfo);
    
    // Generate tokens
    const accessToken = this.generateAccessToken(user.id, session.device_id);
    const refreshToken = this.generateRefreshToken();
    
    // Store refresh token hash
    await this.storeRefreshToken(session.id, refreshToken);
    
    // Send verification email (async)
    this.sendVerificationEmail(email, emailVerificationToken).catch(console.error);
    
    return {
      user: this.sanitizeUser(user),
      accessToken,
      refreshToken,
      expiresIn: 900, // 15 minutes
    };
  }

  async login(email: string, password: string, deviceInfo: DeviceInfo): Promise<AuthResult> {
    // Find user
    const user = await this.db.oneOrNone(`
      SELECT id, email, password_hash, email_verified, subscription_tier, last_login_at
      FROM users 
      WHERE email = $1 AND deleted_at IS NULL
    `, [email.toLowerCase()]);
    
    if (!user) {
      throw new UnauthorizedError('Invalid credentials');
    }

    // Verify password
    const passwordValid = await bcrypt.compare(password, user.password_hash);
    if (!passwordValid) {
      throw new UnauthorizedError('Invalid credentials');
    }

    // Update last login
    await this.db.none('UPDATE users SET last_login_at = NOW() WHERE id = $1', [user.id]);

    // Create or update session
    const session = await this.upsertSession(user.id, deviceInfo);
    
    // Generate tokens
    const accessToken = this.generateAccessToken(user.id, session.device_id);
    const refreshToken = this.generateRefreshToken();
    
    // Store refresh token hash
    await this.storeRefreshToken(session.id, refreshToken);
    
    return {
      user: this.sanitizeUser(user),
      accessToken,
      refreshToken,
      expiresIn: 900,
    };
  }

  async refreshTokens(refreshToken: string, deviceId: string): Promise<AuthResult> {
    const refreshTokenHash = this.hashToken(refreshToken);
    
    const session = await this.db.oneOrNone(`
      SELECT s.*, u.id as user_id, u.email, u.subscription_tier
      FROM user_sessions s
      JOIN users u ON s.user_id = u.id
      WHERE s.refresh_token_hash = $1 AND s.device_id = $2 AND s.expires_at > NOW()
    `, [refreshTokenHash, deviceId]);
    
    if (!session) {
      throw new UnauthorizedError('Invalid refresh token');
    }

    // Generate new tokens
    const accessToken = this.generateAccessToken(session.user_id, deviceId);
    const newRefreshToken = this.generateRefreshToken();
    
    // Update session
    await this.storeRefreshToken(session.id, newRefreshToken);
    await this.db.none(
      'UPDATE user_sessions SET last_used_at = NOW() WHERE id = $1',
      [session.id]
    );
    
    return {
      user: {
        id: session.user_id,
        email: session.email,
        subscriptionTier: session.subscription_tier,
      },
      accessToken,
      refreshToken: newRefreshToken,
      expiresIn: 900,
    };
  }

  private generateAccessToken(userId: string, deviceId: string): string {
    return this.jwt.sign({
      sub: userId,
      device: deviceId,
      type: 'access',
    });
  }

  private generateRefreshToken(): string {
    return randomBytes(40).toString('hex');
  }

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }
}
```

### Metrics Service

```typescript
// services/metrics.service.ts
export class MetricsService {
  constructor(private db: FastifyPostgresDatabase) {}

  async createMetric(userId: string, metricData: CreateMetricRequest): Promise<Metric> {
    // Validate metric configuration
    this.validateMetricConfig(metricData.type, metricData.config);
    
    // Check subscription limits
    await this.checkMetricLimit(userId);
    
    const metric = await this.db.one(`
      INSERT INTO metrics (user_id, name, description, type, config, category, icon, color)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
      RETURNING *
    `, [
      userId,
      metricData.name,
      metricData.description,
      metricData.type,
      JSON.stringify(metricData.config),
      metricData.category,
      metricData.icon,
      metricData.color
    ]);
    
    return this.transformMetric(metric);
  }

  async getUserMetrics(userId: string, includeInactive = false): Promise<Metric[]> {
    const whereClause = includeInactive 
      ? 'WHERE user_id = $1 AND deleted_at IS NULL'
      : 'WHERE user_id = $1 AND is_active = true AND deleted_at IS NULL';
    
    const metrics = await this.db.manyOrNone(`
      SELECT * FROM metrics 
      ${whereClause}
      ORDER BY sort_order ASC, created_at ASC
    `, [userId]);
    
    return metrics.map(this.transformMetric);
  }

  async updateMetric(userId: string, metricId: string, updates: UpdateMetricRequest): Promise<Metric> {
    // Verify ownership
    const existing = await this.getMetricByIdAndUser(metricId, userId);
    if (!existing) {
      throw new NotFoundError('Metric not found');
    }

    // Validate updates
    if (updates.config) {
      this.validateMetricConfig(existing.type, updates.config);
    }

    const updateFields = [];
    const values = [];
    let paramIndex = 1;

    if (updates.name !== undefined) {
      updateFields.push(`name = $${paramIndex++}`);
      values.push(updates.name);
    }
    
    if (updates.description !== undefined) {
      updateFields.push(`description = $${paramIndex++}`);
      values.push(updates.description);
    }
    
    if (updates.config !== undefined) {
      updateFields.push(`config = $${paramIndex++}`);
      values.push(JSON.stringify(updates.config));
    }
    
    if (updates.category !== undefined) {
      updateFields.push(`category = $${paramIndex++}`);
      values.push(updates.category);
    }

    if (updates.icon !== undefined) {
      updateFields.push(`icon = $${paramIndex++}`);
      values.push(updates.icon);
    }

    if (updates.color !== undefined) {
      updateFields.push(`color = $${paramIndex++}`);
      values.push(updates.color);
    }

    if (updates.isActive !== undefined) {
      updateFields.push(`is_active = $${paramIndex++}`);
      values.push(updates.isActive);
    }

    updateFields.push(`updated_at = NOW()`);
    values.push(metricId, userId);

    const metric = await this.db.one(`
      UPDATE metrics 
      SET ${updateFields.join(', ')}
      WHERE id = $${paramIndex++} AND user_id = $${paramIndex++}
      RETURNING *
    `, values);
    
    return this.transformMetric(metric);
  }

  private validateMetricConfig(type: MetricType, config: any): void {
    switch (type) {
      case 'NUMBER':
        if (config.min !== undefined && config.max !== undefined && config.min >= config.max) {
          throw new BadRequestError('Minimum value must be less than maximum');
        }
        break;
      
      case 'SCALE':
        if (!config.min || !config.max || config.min >= config.max) {
          throw new BadRequestError('Scale must have valid min and max values');
        }
        if (config.step && config.step <= 0) {
          throw new BadRequestError('Scale step must be positive');
        }
        break;
      
      case 'CHOICE':
        if (!config.options || !Array.isArray(config.options) || config.options.length === 0) {
          throw new BadRequestError('Choice metric must have at least one option');
        }
        break;
    }
  }

  private async checkMetricLimit(userId: string): Promise<void> {
    const user = await this.db.one(
      'SELECT subscription_tier FROM users WHERE id = $1',
      [userId]
    );
    
    const metricCount = await this.db.one(
      'SELECT COUNT(*) as count FROM metrics WHERE user_id = $1 AND deleted_at IS NULL',
      [userId]
    );
    
    const limit = user.subscription_tier === 'FREE' ? 5 : Infinity;
    
    if (metricCount.count >= limit) {
      throw new ForbiddenError('Metric limit reached for subscription tier');
    }
  }
}
```

### Logging Service

```typescript
// services/logging.service.ts
export class LoggingService {
  constructor(
    private db: FastifyPostgresDatabase,
    private redis: FastifyRedisDatabase
  ) {}

  async createEntry(userId: string, entryData: CreateEntryRequest): Promise<Entry> {
    // Validate metric ownership
    const metric = await this.db.oneOrNone(
      'SELECT id, type, config FROM metrics WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL',
      [entryData.metricId, userId]
    );
    
    if (!metric) {
      throw new NotFoundError('Metric not found');
    }

    // Validate entry value
    this.validateEntryValue(metric.type, metric.config, entryData.value);
    
    // Validate timestamp (not too far in future)
    const loggedAt = entryData.loggedAt || new Date();
    if (loggedAt > new Date(Date.now() + 60 * 60 * 1000)) {
      throw new BadRequestError('Cannot log entries more than 1 hour in the future');
    }

    const entry = await this.db.one(`
      INSERT INTO entries (user_id, metric_id, value, logged_at, device_id, tags, location, notes)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
      RETURNING *
    `, [
      userId,
      entryData.metricId,
      JSON.stringify(entryData.value),
      loggedAt,
      entryData.deviceId,
      entryData.tags || [],
      entryData.location ? JSON.stringify(entryData.location) : null,
      entryData.notes
    ]);
    
    // Cache recent entries for quick access
    await this.cacheRecentEntry(userId, entry);
    
    return this.transformEntry(entry);
  }

  async createBatchEntries(userId: string, entries: CreateEntryRequest[]): Promise<Entry[]> {
    if (entries.length > 100) {
      throw new BadRequestError('Batch size cannot exceed 100 entries');
    }

    // Validate all entries first
    const metricIds = [...new Set(entries.map(e => e.metricId))];
    const metrics = await this.db.manyOrNone(
      'SELECT id, type, config FROM metrics WHERE id = ANY($1) AND user_id = $2 AND deleted_at IS NULL',
      [metricIds, userId]
    );
    
    const metricMap = new Map(metrics.map(m => [m.id, m]));
    
    for (const entry of entries) {
      const metric = metricMap.get(entry.metricId);
      if (!metric) {
        throw new NotFoundError(`Metric ${entry.metricId} not found`);
      }
      this.validateEntryValue(metric.type, metric.config, entry.value);
    }

    // Insert all entries in a transaction
    const insertedEntries = await this.db.tx(async (t) => {
      const results = [];
      for (const entryData of entries) {
        const loggedAt = entryData.loggedAt || new Date();
        const entry = await t.one(`
          INSERT INTO entries (user_id, metric_id, value, logged_at, device_id, tags, location, notes)
          VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
          RETURNING *
        `, [
          userId,
          entryData.metricId,
          JSON.stringify(entryData.value),
          loggedAt,
          entryData.deviceId,
          entryData.tags || [],
          entryData.location ? JSON.stringify(entryData.location) : null,
          entryData.notes
        ]);
        results.push(entry);
      }
      return results;
    });
    
    return insertedEntries.map(this.transformEntry);
  }

  async getUserEntries(
    userId: string,
    options: GetEntriesOptions = {}
  ): Promise<PaginatedEntries> {
    const {
      metricId,
      startDate,
      endDate,
      tags,
      limit = 50,
      offset = 0,
      sortBy = 'logged_at',
      sortOrder = 'DESC'
    } = options;

    // Build dynamic query
    const conditions = ['user_id = $1', 'deleted_at IS NULL'];
    const values = [userId];
    let paramIndex = 2;

    if (metricId) {
      conditions.push(`metric_id = $${paramIndex++}`);
      values.push(metricId);
    }

    if (startDate) {
      conditions.push(`logged_at >= $${paramIndex++}`);
      values.push(startDate);
    }

    if (endDate) {
      conditions.push(`logged_at <= $${paramIndex++}`);
      values.push(endDate);
    }

    if (tags && tags.length > 0) {
      conditions.push(`tags && $${paramIndex++}`);
      values.push(tags);
    }

    const whereClause = conditions.join(' AND ');
    const orderClause = `ORDER BY ${sortBy} ${sortOrder}`;
    const limitClause = `LIMIT $${paramIndex++} OFFSET $${paramIndex++}`;
    values.push(limit, offset);

    // Get entries and total count
    const [entries, totalResult] = await Promise.all([
      this.db.manyOrNone(`
        SELECT e.*, m.name as metric_name, m.type as metric_type
        FROM entries e
        JOIN metrics m ON e.metric_id = m.id
        WHERE ${whereClause}
        ${orderClause}
        ${limitClause}
      `, values.slice(0, -2)),
      
      this.db.one(`
        SELECT COUNT(*) as total
        FROM entries e
        WHERE ${whereClause}
      `, values.slice(0, -2))
    ]);

    return {
      entries: entries.map(this.transformEntry),
      total: parseInt(totalResult.total),
      hasMore: offset + entries.length < parseInt(totalResult.total)
    };
  }

  private validateEntryValue(type: MetricType, config: any, value: any): void {
    switch (type) {
      case 'NUMBER':
        if (typeof value !== 'number') {
          throw new BadRequestError('Number metric requires numeric value');
        }
        if (config.min !== undefined && value < config.min) {
          throw new BadRequestError(`Value must be at least ${config.min}`);
        }
        if (config.max !== undefined && value > config.max) {
          throw new BadRequestError(`Value must be at most ${config.max}`);
        }
        break;
        
      case 'SCALE':
        if (typeof value !== 'number') {
          throw new BadRequestError('Scale metric requires numeric value');
        }
        if (value < config.min || value > config.max) {
          throw new BadRequestError(`Value must be between ${config.min} and ${config.max}`);
        }
        break;
        
      case 'BOOLEAN':
        if (typeof value !== 'boolean') {
          throw new BadRequestError('Boolean metric requires true/false value');
        }
        break;
        
      case 'TEXT':
        if (typeof value !== 'string') {
          throw new BadRequestError('Text metric requires string value');
        }
        if (config.maxLength && value.length > config.maxLength) {
          throw new BadRequestError(`Text length cannot exceed ${config.maxLength} characters`);
        }
        break;
        
      case 'CHOICE':
        if (!config.options.includes(value)) {
          throw new BadRequestError('Value must be one of the configured options');
        }
        break;
        
      case 'DURATION':
        if (typeof value !== 'number' || value < 0) {
          throw new BadRequestError('Duration must be a non-negative number (seconds)');
        }
        break;
    }
  }

  private async cacheRecentEntry(userId: string, entry: any): Promise<void> {
    const cacheKey = `recent_entries:${userId}`;
    await this.redis.lpush(cacheKey, JSON.stringify(entry));
    await this.redis.ltrim(cacheKey, 0, 99); // Keep last 100 entries
    await this.redis.expire(cacheKey, 3600); // 1 hour TTL
  }
}
```

## Synchronization Implementation

### Sync Service

```typescript
// services/sync.service.ts
export class SyncService {
  constructor(
    private db: FastifyPostgresDatabase,
    private redis: FastifyRedisDatabase
  ) {}

  async getDeltaSync(
    userId: string,
    deviceId: string,
    lastSyncVersion: number
  ): Promise<SyncDelta> {
    // Get current sync state
    const syncState = await this.getSyncState(userId, deviceId);
    
    // Get changes since last sync
    const [metricChanges, entryChanges] = await Promise.all([
      this.getMetricChanges(userId, lastSyncVersion),
      this.getEntryChanges(userId, lastSyncVersion)
    ]);

    // Get current max version
    const maxVersion = await this.getMaxSyncVersion(userId);

    return {
      syncVersion: maxVersion,
      changes: [...metricChanges, ...entryChanges],
      hasMoreChanges: false, // Implement pagination if needed
    };
  }

  async uploadChanges(
    userId: string,
    deviceId: string,
    changes: SyncChange[]
  ): Promise<SyncUploadResult> {
    const conflicts: ConflictResolution[] = [];
    const applied: string[] = [];
    const errors: SyncError[] = [];

    await this.db.tx(async (t) => {
      for (const change of changes) {
        try {
          const result = await this.applyChange(t, userId, deviceId, change);
          if (result.conflict) {
            conflicts.push(result.conflict);
          } else {
            applied.push(change.entityId);
          }
        } catch (error) {
          errors.push({
            entityId: change.entityId,
            error: error.message,
          });
        }
      }

      // Update sync state
      await this.updateSyncState(t, userId, deviceId);
    });

    return { applied, conflicts, errors };
  }

  private async applyChange(
    t: ITask<any>,
    userId: string,
    deviceId: string,
    change: SyncChange
  ): Promise<{ conflict?: ConflictResolution }> {
    switch (change.entityType) {
      case 'metric':
        return this.applyMetricChange(t, userId, deviceId, change);
      case 'entry':
        return this.applyEntryChange(t, userId, deviceId, change);
      default:
        throw new Error(`Unknown entity type: ${change.entityType}`);
    }
  }

  private async applyEntryChange(
    t: ITask<any>,
    userId: string,
    deviceId: string,
    change: SyncChange
  ): Promise<{ conflict?: ConflictResolution }> {
    const { entityId, operation, data, clientTimestamp } = change;

    switch (operation) {
      case 'create':
      case 'update':
        // Check for existing entry
        const existing = await t.oneOrNone(
          'SELECT * FROM entries WHERE id = $1 AND user_id = $2',
          [entityId, userId]
        );

        if (existing && existing.updated_at > clientTimestamp) {
          // Server version is newer - conflict
          return {
            conflict: {
              entityType: 'entry',
              entityId,
              serverData: this.transformEntry(existing),
              clientData: data,
              resolution: 'user_choice', // Let user decide
            }
          };
        }

        // Apply the change
        if (operation === 'create' || !existing) {
          await t.none(`
            INSERT INTO entries (id, user_id, metric_id, value, logged_at, device_id, tags, location, notes)
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
            ON CONFLICT (id) DO UPDATE SET
              value = EXCLUDED.value,
              logged_at = EXCLUDED.logged_at,
              tags = EXCLUDED.tags,
              location = EXCLUDED.location,
              notes = EXCLUDED.notes,
              updated_at = NOW()
          `, [
            entityId,
            userId,
            data.metricId,
            JSON.stringify(data.value),
            data.loggedAt,
            deviceId,
            data.tags || [],
            data.location ? JSON.stringify(data.location) : null,
            data.notes
          ]);
        } else {
          await t.none(`
            UPDATE entries SET
              value = $3,
              logged_at = $4,
              tags = $5,
              location = $6,
              notes = $7,
              updated_at = NOW()
            WHERE id = $1 AND user_id = $2
          `, [
            entityId,
            userId,
            JSON.stringify(data.value),
            data.loggedAt,
            data.tags || [],
            data.location ? JSON.stringify(data.location) : null,
            data.notes
          ]);
        }
        break;

      case 'delete':
        await t.none(
          'UPDATE entries SET deleted_at = NOW() WHERE id = $1 AND user_id = $2',
          [entityId, userId]
        );
        break;
    }

    return {};
  }

  private async getSyncState(userId: string, deviceId: string): Promise<SyncState> {
    const state = await this.db.oneOrNone(
      'SELECT * FROM sync_state WHERE user_id = $1 AND device_id = $2',
      [userId, deviceId]
    );

    if (!state) {
      // Create initial sync state
      return this.db.one(`
        INSERT INTO sync_state (user_id, device_id, last_sync_version)
        VALUES ($1, $2, 0)
        RETURNING *
      `, [userId, deviceId]);
    }

    return state;
  }

  private async getMaxSyncVersion(userId: string): Promise<number> {
    const result = await this.db.oneOrNone(`
      SELECT MAX(sync_version) as max_version
      FROM entries
      WHERE user_id = $1
    `, [userId]);

    return result?.max_version || 0;
  }
}
```

## Performance Optimization

### Caching Strategy

```typescript
// middleware/cache.middleware.ts
export const cacheMiddleware = (ttl: number = 300) => {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    const cacheKey = `cache:${request.method}:${request.url}:${JSON.stringify(request.query)}`;
    
    // Try to get from cache
    const cached = await request.server.redis.get(cacheKey);
    if (cached) {
      return reply.send(JSON.parse(cached));
    }

    // Store original send function
    const originalSend = reply.send.bind(reply);
    
    // Override send to cache the response
    reply.send = function(payload: any) {
      if (reply.statusCode === 200) {
        request.server.redis.setex(cacheKey, ttl, JSON.stringify(payload));
      }
      return originalSend(payload);
    };
  };
};

// Apply to specific routes
server.get('/api/v1/metrics', {
  preHandler: cacheMiddleware(600), // 10 minutes
}, async (request, reply) => {
  // Handler implementation
});
```

### Database Connection Pooling

```typescript
// config/database.ts
export const databaseConfig = {
  host: process.env.DB_HOST,
  port: parseInt(process.env.DB_PORT || '5432'),
  database: process.env.DB_NAME,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  
  // Connection pool settings
  max: 20, // Maximum connections
  min: 5,  // Minimum connections
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 2000,
  
  // Performance settings
  statement_timeout: 10000,
  query_timeout: 8000,
  application_name: 'mlog-api',
};
```

### Rate Limiting

```typescript
// middleware/rate-limit.middleware.ts
export const createRateLimit = (options: RateLimitOptions) => {
  return {
    max: options.max,
    timeWindow: options.timeWindow,
    keyGenerator: (request: FastifyRequest) => {
      return `${request.ip}:${request.user?.id || 'anonymous'}`;
    },
    onExceeded: (request: FastifyRequest, key: string) => {
      request.log.warn(`Rate limit exceeded for ${key}`);
    },
    redis: request.server.redis,
  };
};

// Apply different limits to different endpoints
server.register(fastifyRateLimit, createRateLimit({
  max: 10,
  timeWindow: '1 minute'
}));

server.register(fastifyRateLimit, {
  ...createRateLimit({ max: 100, timeWindow: '1 minute' }),
  prefix: 'api_'
});
```

## Monitoring & Logging

### Structured Logging

```typescript
// utils/logger.ts
import pino from 'pino';

const logger = pino({
  level: process.env.LOG_LEVEL || 'info',
  formatters: {
    level: (label) => ({ level: label }),
  },
  timestamp: pino.stdTimeFunctions.isoTime,
  redact: {
    paths: ['password', 'token', 'authorization'],
    censor: '[REDACTED]'
  },
});

export const createLogger = (service: string) => {
  return logger.child({ service });
};

// Usage in services
const log = createLogger('auth-service');

log.info({ userId: '123', action: 'login' }, 'User logged in successfully');
log.error({ error: err, userId: '123' }, 'Login failed');
```

### Health Checks

```typescript
// routes/health.routes.ts
export const healthRoutes = async (server: FastifyInstance) => {
  server.get('/health', async (request, reply) => {
    return { status: 'ok', timestamp: new Date() };
  });

  server.get('/health/ready', async (request, reply) => {
    try {
      // Check database connection
      await server.pg.query('SELECT 1');
      
      // Check Redis connection
      await server.redis.ping();
      
      return { status: 'ready', timestamp: new Date() };
    } catch (error) {
      reply.status(503);
      return { 
        status: 'not ready', 
        error: error.message,
        timestamp: new Date() 
      };
    }
  });

  server.get('/health/live', async (request, reply) => {
    return { status: 'alive', timestamp: new Date() };
  });
};
```

## Security Implementation

### Input Validation

```typescript
// schemas/validation.schemas.ts
export const createEntrySchema = {
  type: 'object',
  required: ['metricId', 'value'],
  properties: {
    metricId: { type: 'string', format: 'uuid' },
    value: {}, // Dynamic based on metric type
    loggedAt: { type: 'string', format: 'date-time' },
    tags: {
      type: 'array',
      items: { type: 'string', maxLength: 50 },
      maxItems: 10
    },
    notes: { type: 'string', maxLength: 1000 },
    location: {
      type: 'object',
      properties: {
        latitude: { type: 'number', minimum: -90, maximum: 90 },
        longitude: { type: 'number', minimum: -180, maximum: 180 }
      },
      required: ['latitude', 'longitude']
    }
  },
  additionalProperties: false
};

// Route with validation
server.post('/api/v1/entries', {
  schema: { body: createEntrySchema },
  preHandler: [authenticateUser]
}, async (request, reply) => {
  // Handler implementation
});
```

### Security Headers

```typescript
// middleware/security.middleware.ts
export const securityHeaders = async (request: FastifyRequest, reply: FastifyReply) => {
  reply.header('X-Content-Type-Options', 'nosniff');
  reply.header('X-Frame-Options', 'DENY');
  reply.header('X-XSS-Protection', '1; mode=block');
  reply.header('Referrer-Policy', 'strict-origin-when-cross-origin');
  reply.header('Permissions-Policy', 'geolocation=(), microphone=(), camera=()');
};
```

## Deployment Configuration

### Docker Configuration

```dockerfile
# Dockerfile
FROM node:22-alpine AS builder

WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production

FROM node:22-alpine AS runtime

RUN addgroup -g 1001 -S nodejs
RUN adduser -S nextjs -u 1001

WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY --chown=nextjs:nodejs . .

USER nextjs

EXPOSE 3000
ENV NODE_ENV=production

CMD ["npm", "start"]
```

### Kubernetes Deployment

```yaml
# k8s/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mlog-backend
spec:
  replicas: 3
  selector:
    matchLabels:
      app: mlog-backend
  template:
    metadata:
      labels:
        app: mlog-backend
    spec:
      containers:
      - name: mlog-backend
        image: mlog/backend:latest
        ports:
        - containerPort: 3000
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: mlog-secrets
              key: database-url
        - name: JWT_SECRET
          valueFrom:
            secretKeyRef:
              name: mlog-secrets
              key: jwt-secret
        livenessProbe:
          httpGet:
            path: /health/live
            port: 3000
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /health/ready
            port: 3000
          initialDelaySeconds: 5
          periodSeconds: 5
        resources:
          requests:
            memory: "256Mi"
            cpu: "250m"
          limits:
            memory: "512Mi"
            cpu: "500m"
```

This backend technical design provides a robust, scalable foundation for the mLog platform, implementing security best practices, performance optimizations, and comprehensive monitoring while maintaining clean, maintainable code architecture.