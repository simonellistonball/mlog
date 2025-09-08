import { Pool } from 'pg';
import { Redis } from 'ioredis';
import { DatabaseService, db as databaseService } from './database';
import { RedisService, redisService } from './redis';
import { entriesService } from './entries';
import { metricsService } from './metrics';

export interface SyncOperation {
  id: string;
  userId: string;
  deviceId: string;
  operation:
    | 'CREATE_ENTRY'
    | 'UPDATE_ENTRY'
    | 'DELETE_ENTRY'
    | 'CREATE_METRIC'
    | 'UPDATE_METRIC'
    | 'DELETE_METRIC';
  resourceType: 'entry' | 'metric';
  resourceId?: string;
  data: any;
  clientTimestamp: Date;
  attempts: number;
  maxAttempts: number;
  status: 'pending' | 'processing' | 'completed' | 'failed' | 'cancelled';
  errorMessage?: string;
  createdAt: Date;
  updatedAt: Date;
  scheduledFor?: Date;
}

export interface SyncConflict {
  id: string;
  operationId: string;
  conflictType: 'version' | 'duplicate' | 'dependency' | 'constraint';
  description: string;
  clientData: any;
  serverData: any;
  resolution?: 'client_wins' | 'server_wins' | 'merge' | 'manual';
  createdAt: Date;
}

export interface SyncResult {
  success: boolean;
  processedCount: number;
  failedCount: number;
  conflictCount: number;
  conflicts: SyncConflict[];
  errors: Array<{ operationId: string; error: string }>;
}

export class SyncQueueService {
  private db: DatabaseService;
  private redis: RedisService;
  private processingQueues = new Set<string>();

  constructor() {
    this.db = databaseService;
    this.redis = redisService;
  }

  /**
   * Queue an operation for offline sync
   */
  async queueOperation(
    userId: string,
    deviceId: string,
    operation: SyncOperation['operation'],
    resourceType: SyncOperation['resourceType'],
    data: any,
    resourceId?: string,
    clientTimestamp?: Date
  ): Promise<string> {
    const operationId = crypto.randomUUID();

    const syncOperation: Omit<SyncOperation, 'id'> = {
      userId,
      deviceId,
      operation,
      resourceType,
      resourceId,
      data,
      clientTimestamp: clientTimestamp || new Date(),
      attempts: 0,
      maxAttempts: 3,
      status: 'pending',
      createdAt: new Date(),
      updatedAt: new Date(),
    };

    const query = `
      INSERT INTO sync_operations (
        id, user_id, device_id, operation, resource_type, resource_id,
        data, client_timestamp, attempts, max_attempts, status,
        created_at, updated_at
      ) VALUES (
        $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13
      )
    `;

    const values = [
      operationId,
      syncOperation.userId,
      syncOperation.deviceId,
      syncOperation.operation,
      syncOperation.resourceType,
      syncOperation.resourceId,
      JSON.stringify(syncOperation.data),
      syncOperation.clientTimestamp,
      syncOperation.attempts,
      syncOperation.maxAttempts,
      syncOperation.status,
      syncOperation.createdAt,
      syncOperation.updatedAt,
    ];

    try {
      await this.db.query(query, values);

      // Add to Redis queue for immediate processing if online
      await this.redis.lpush(`sync_queue:${userId}`, operationId);

      return operationId;
    } catch (error) {
      throw new Error(`Failed to queue sync operation: ${error}`);
    }
  }

  /**
   * Process pending sync operations for a user
   */
  async processSyncQueue(
    userId: string,
    deviceId?: string
  ): Promise<SyncResult> {
    const queueKey = `sync_queue:${userId}`;

    // Prevent concurrent processing for the same user
    if (this.processingQueues.has(userId)) {
      throw new Error('Sync already in progress for this user');
    }

    this.processingQueues.add(userId);

    try {
      const result: SyncResult = {
        success: true,
        processedCount: 0,
        failedCount: 0,
        conflictCount: 0,
        conflicts: [],
        errors: [],
      };

      // Get pending operations from database
      const getPendingQuery = `
        SELECT * FROM sync_operations
        WHERE user_id = $1 
          AND status IN ('pending', 'failed')
          AND attempts < max_attempts
          AND (scheduled_for IS NULL OR scheduled_for <= NOW())
          ${deviceId ? 'AND device_id = $2' : ''}
        ORDER BY client_timestamp ASC, created_at ASC
      `;

      const queryParams = deviceId ? [userId, deviceId] : [userId];
      const operations = await this.db.query(getPendingQuery, queryParams);

      // Process operations in order
      for (const row of operations.rows) {
        const operation = this.mapRowToSyncOperation(row);

        try {
          await this.processOperation(operation);
          result.processedCount++;
        } catch (error) {
          await this.handleOperationError(operation, error as Error);

          if (error instanceof SyncConflictError) {
            result.conflictCount++;
            result.conflicts.push(error.conflict);
          } else {
            result.failedCount++;
            result.errors.push({
              operationId: operation.id,
              error: (error as Error).message,
            });
          }
        }
      }

      // Clean up processed operations from Redis
      await this.redis.del(queueKey);

      result.success = result.failedCount === 0;
      return result;
    } finally {
      this.processingQueues.delete(userId);
    }
  }

  /**
   * Process a single sync operation
   */
  private async processOperation(operation: SyncOperation): Promise<void> {
    // Mark as processing
    await this.updateOperationStatus(operation.id, 'processing');

    try {
      switch (operation.operation) {
        case 'CREATE_ENTRY':
          await this.processCreateEntry(operation);
          break;
        case 'UPDATE_ENTRY':
          await this.processUpdateEntry(operation);
          break;
        case 'DELETE_ENTRY':
          await this.processDeleteEntry(operation);
          break;
        case 'CREATE_METRIC':
          await this.processCreateMetric(operation);
          break;
        case 'UPDATE_METRIC':
          await this.processUpdateMetric(operation);
          break;
        case 'DELETE_METRIC':
          await this.processDeleteMetric(operation);
          break;
        default:
          throw new Error(`Unknown operation type: ${operation.operation}`);
      }

      // Mark as completed
      await this.updateOperationStatus(operation.id, 'completed');
    } catch (error) {
      await this.incrementAttempts(operation.id);
      throw error;
    }
  }

  /**
   * Process entry creation with conflict detection
   */
  private async processCreateEntry(operation: SyncOperation): Promise<void> {
    const { data } = operation;

    // Check for duplicate entries based on timestamp and metric
    const duplicateCheck = await this.db.query(
      `
      SELECT id FROM entries
      WHERE user_id = $1 AND metric_id = $2 AND timestamp = $3 AND deleted_at IS NULL
    `,
      [operation.userId, data.metricId, new Date(data.timestamp)]
    );

    if (duplicateCheck.rows.length > 0) {
      throw new SyncConflictError({
        id: crypto.randomUUID(),
        operationId: operation.id,
        conflictType: 'duplicate',
        description: 'Entry with same timestamp and metric already exists',
        clientData: data,
        serverData: duplicateCheck.rows[0],
        createdAt: new Date(),
      });
    }

    // Create the entry
    await entriesService.createEntry(operation.userId, {
      metricId: data.metricId,
      value: data.value,
      timestamp: new Date(data.timestamp),
      metadata: data.metadata || {},
    });
  }

  /**
   * Process entry update with version conflict detection
   */
  private async processUpdateEntry(operation: SyncOperation): Promise<void> {
    if (!operation.resourceId) {
      throw new Error('Resource ID required for update operation');
    }

    const { data } = operation;

    // Get current entry version
    const currentEntry = await entriesService.getEntry(
      operation.userId,
      operation.resourceId
    );

    if (!currentEntry) {
      throw new Error('Entry not found for update');
    }

    // Check for version conflicts based on updatedAt timestamp
    if (
      data.lastUpdated &&
      new Date(data.lastUpdated) < currentEntry.updatedAt
    ) {
      throw new SyncConflictError({
        id: crypto.randomUUID(),
        operationId: operation.id,
        conflictType: 'version',
        description: 'Entry has been modified by another client',
        clientData: data,
        serverData: currentEntry,
        createdAt: new Date(),
      });
    }

    // Update the entry
    await entriesService.updateEntry(operation.userId, operation.resourceId, {
      value: data.value,
      timestamp: data.timestamp ? new Date(data.timestamp) : undefined,
      metadata: data.metadata,
    });
  }

  /**
   * Process entry deletion
   */
  private async processDeleteEntry(operation: SyncOperation): Promise<void> {
    if (!operation.resourceId) {
      throw new Error('Resource ID required for delete operation');
    }

    try {
      await entriesService.deleteEntry(operation.userId, operation.resourceId);
    } catch (error) {
      // If entry doesn't exist, consider operation successful
      if ((error as Error).message.includes('not found')) {
        return;
      }
      throw error;
    }
  }

  /**
   * Process metric creation
   */
  private async processCreateMetric(operation: SyncOperation): Promise<void> {
    const { data } = operation;

    // Check for duplicate metrics by name
    const existingMetrics = await metricsService.getMetrics(operation.userId);
    const duplicate = existingMetrics.metrics.find(m => m.name === data.name);

    if (duplicate) {
      throw new SyncConflictError({
        id: crypto.randomUUID(),
        operationId: operation.id,
        conflictType: 'duplicate',
        description: 'Metric with same name already exists',
        clientData: data,
        serverData: duplicate,
        createdAt: new Date(),
      });
    }

    await metricsService.createMetric(operation.userId, data);
  }

  /**
   * Process metric update
   */
  private async processUpdateMetric(operation: SyncOperation): Promise<void> {
    if (!operation.resourceId) {
      throw new Error('Resource ID required for update operation');
    }

    const { data } = operation;
    await metricsService.updateMetric(
      operation.userId,
      operation.resourceId,
      data
    );
  }

  /**
   * Process metric deletion
   */
  private async processDeleteMetric(operation: SyncOperation): Promise<void> {
    if (!operation.resourceId) {
      throw new Error('Resource ID required for delete operation');
    }

    try {
      await metricsService.deleteMetric(operation.userId, operation.resourceId);
    } catch (error) {
      // If metric doesn't exist, consider operation successful
      if ((error as Error).message.includes('not found')) {
        return;
      }
      throw error;
    }
  }

  /**
   * Get sync conflicts for a user
   */
  async getSyncConflicts(userId: string): Promise<SyncConflict[]> {
    const query = `
      SELECT sc.*, so.operation, so.resource_type
      FROM sync_conflicts sc
      JOIN sync_operations so ON sc.operation_id = so.id
      WHERE so.user_id = $1 AND sc.resolution IS NULL
      ORDER BY sc.created_at DESC
    `;

    const result = await this.db.query(query, [userId]);
    return result.rows.map(row => this.mapRowToSyncConflict(row));
  }

  /**
   * Resolve a sync conflict
   */
  async resolveConflict(
    userId: string,
    conflictId: string,
    resolution: SyncConflict['resolution'],
    mergedData?: any
  ): Promise<void> {
    try {
      await this.db.query('BEGIN');

      // Update conflict resolution
      await this.db.query(
        `
        UPDATE sync_conflicts 
        SET resolution = $1, resolved_at = NOW()
        WHERE id = $2
      `,
        [resolution, conflictId]
      );

      // Get conflict details
      const conflictResult = await this.db.query(
        `
        SELECT sc.*, so.* 
        FROM sync_conflicts sc
        JOIN sync_operations so ON sc.operation_id = so.id
        WHERE sc.id = $1 AND so.user_id = $2
      `,
        [conflictId, userId]
      );

      if (conflictResult.rows.length === 0) {
        throw new Error('Conflict not found');
      }

      const conflict = conflictResult.rows[0];

      // Apply resolution based on type
      switch (resolution) {
        case 'client_wins':
          // Retry the original operation
          await this.updateOperationStatus(conflict.operation_id, 'pending');
          break;
        case 'server_wins':
          // Cancel the operation
          await this.updateOperationStatus(conflict.operation_id, 'cancelled');
          break;
        case 'merge':
          if (!mergedData) {
            throw new Error('Merged data required for merge resolution');
          }
          // Update operation with merged data
          await this.db.query(
            `
            UPDATE sync_operations 
            SET data = $1, status = 'pending', attempts = 0
            WHERE id = $2
          `,
            [JSON.stringify(mergedData), conflict.operation_id]
          );
          break;
      }

      await this.db.query('COMMIT');
    } catch (error) {
      await this.db.query('ROLLBACK');
      throw error;
    }
  }

  /**
   * Get sync status for a user
   */
  async getSyncStatus(userId: string): Promise<{
    pendingCount: number;
    failedCount: number;
    conflictCount: number;
    lastSync?: Date;
  }> {
    const query = `
      SELECT 
        COUNT(*) FILTER (WHERE status = 'pending') as pending_count,
        COUNT(*) FILTER (WHERE status = 'failed') as failed_count,
        MAX(updated_at) FILTER (WHERE status = 'completed') as last_sync
      FROM sync_operations
      WHERE user_id = $1
    `;

    const conflictQuery = `
      SELECT COUNT(*) as conflict_count
      FROM sync_conflicts sc
      JOIN sync_operations so ON sc.operation_id = so.id
      WHERE so.user_id = $1 AND sc.resolution IS NULL
    `;

    const [statusResult, conflictResult] = await Promise.all([
      this.db.query(query, [userId]),
      this.db.query(conflictQuery, [userId]),
    ]);

    const status = statusResult.rows[0];
    const conflicts = conflictResult.rows[0];

    return {
      pendingCount: parseInt(status.pending_count) || 0,
      failedCount: parseInt(status.failed_count) || 0,
      conflictCount: parseInt(conflicts.conflict_count) || 0,
      lastSync: status.last_sync ? new Date(status.last_sync) : undefined,
    };
  }

  /**
   * Clean up old completed operations
   */
  async cleanupCompletedOperations(
    olderThanDays: number = 30
  ): Promise<number> {
    const query = `
      DELETE FROM sync_operations
      WHERE status = 'completed' 
        AND updated_at < NOW() - INTERVAL '${olderThanDays} days'
    `;

    const result = await this.db.query(query);
    return result.rowCount || 0;
  }

  /**
   * Update operation status
   */
  private async updateOperationStatus(
    operationId: string,
    status: SyncOperation['status']
  ): Promise<void> {
    await this.db.query(
      `
      UPDATE sync_operations 
      SET status = $1, updated_at = NOW()
      WHERE id = $2
    `,
      [status, operationId]
    );
  }

  /**
   * Increment operation attempts
   */
  private async incrementAttempts(operationId: string): Promise<void> {
    await this.db.query(
      `
      UPDATE sync_operations 
      SET attempts = attempts + 1, updated_at = NOW(),
          scheduled_for = CASE 
            WHEN attempts >= max_attempts - 1 THEN NULL
            ELSE NOW() + (INTERVAL '1 minute' * POWER(2, attempts))
          END
      WHERE id = $1
    `,
      [operationId]
    );
  }

  /**
   * Handle operation error
   */
  private async handleOperationError(
    operation: SyncOperation,
    error: Error
  ): Promise<void> {
    if (error instanceof SyncConflictError) {
      // Store conflict
      await this.storeConflict(error.conflict);
      await this.updateOperationStatus(operation.id, 'failed');
    } else {
      // Update error message
      await this.db.query(
        `
        UPDATE sync_operations 
        SET error_message = $1
        WHERE id = $2
      `,
        [error.message, operation.id]
      );

      // Mark as failed if max attempts reached
      if (operation.attempts >= operation.maxAttempts - 1) {
        await this.updateOperationStatus(operation.id, 'failed');
      }
    }
  }

  /**
   * Store sync conflict
   */
  private async storeConflict(conflict: SyncConflict): Promise<void> {
    const query = `
      INSERT INTO sync_conflicts (
        id, operation_id, conflict_type, description,
        client_data, server_data, created_at
      ) VALUES ($1, $2, $3, $4, $5, $6, $7)
    `;

    await this.db.query(query, [
      conflict.id,
      conflict.operationId,
      conflict.conflictType,
      conflict.description,
      JSON.stringify(conflict.clientData),
      JSON.stringify(conflict.serverData),
      conflict.createdAt,
    ]);
  }

  /**
   * Map database row to SyncOperation
   */
  private mapRowToSyncOperation(row: any): SyncOperation {
    return {
      id: row.id,
      userId: row.user_id,
      deviceId: row.device_id,
      operation: row.operation,
      resourceType: row.resource_type,
      resourceId: row.resource_id,
      data: JSON.parse(row.data),
      clientTimestamp: new Date(row.client_timestamp),
      attempts: row.attempts,
      maxAttempts: row.max_attempts,
      status: row.status,
      errorMessage: row.error_message,
      createdAt: new Date(row.created_at),
      updatedAt: new Date(row.updated_at),
      scheduledFor: row.scheduled_for ? new Date(row.scheduled_for) : undefined,
    };
  }

  /**
   * Map database row to SyncConflict
   */
  private mapRowToSyncConflict(row: any): SyncConflict {
    return {
      id: row.id,
      operationId: row.operation_id,
      conflictType: row.conflict_type,
      description: row.description,
      clientData: JSON.parse(row.client_data),
      serverData: JSON.parse(row.server_data),
      resolution: row.resolution,
      createdAt: new Date(row.created_at),
    };
  }
}

/**
 * Custom error for sync conflicts
 */
export class SyncConflictError extends Error {
  constructor(public conflict: SyncConflict) {
    super(`Sync conflict: ${conflict.description}`);
    this.name = 'SyncConflictError';
  }
}

// Global service instance
export const syncQueueService = new SyncQueueService();
