import { z } from 'zod';
import { 
  uuidSchema, 
  paginationQuerySchema,
  dateStringSchema 
} from './common';

/**
 * Sync-related validation schemas
 */

// Sync operation types
export const syncOperationSchema = z.enum([
  'CREATE_ENTRY', 
  'UPDATE_ENTRY', 
  'DELETE_ENTRY',
  'CREATE_METRIC', 
  'UPDATE_METRIC', 
  'DELETE_METRIC'
]);

export const resourceTypeSchema = z.enum(['entry', 'metric']);

export const syncStatusSchema = z.enum([
  'pending', 
  'processing', 
  'completed', 
  'failed', 
  'cancelled'
]);

export const conflictTypeSchema = z.enum([
  'version', 
  'duplicate', 
  'dependency', 
  'constraint'
]);

export const resolutionTypeSchema = z.enum([
  'client_wins', 
  'server_wins', 
  'merge', 
  'manual'
]);

// Queue operation schema
export const queueOperationSchema = z.object({
  body: z.object({
    operation: syncOperationSchema,
    resourceType: resourceTypeSchema,
    resourceId: uuidSchema.optional(),
    data: z.record(z.string(), z.any()),
    clientTimestamp: dateStringSchema.optional(),
    deviceId: z.string().min(1).max(255),
  }),
});

// Process sync queue schema
export const processSyncQueueSchema = z.object({
  body: z.object({
    deviceId: z.string().min(1).max(255).optional(),
    maxOperations: z.number().int().min(1).max(1000).default(100),
    conflictResolution: z.enum(['skip', 'auto_resolve']).default('skip'),
  }),
});

// Get sync status schema
export const getSyncStatusSchema = z.object({
  query: z.object({
    deviceId: z.string().min(1).max(255).optional(),
  }),
});

// Sync conflicts list schema
export const getSyncConflictsSchema = z.object({
  query: z.object({
    ...paginationQuerySchema.shape,
    conflictType: conflictTypeSchema.optional(),
    resolved: z.coerce.boolean().optional(),
  }),
});

// Resolve conflict schema
export const resolveConflictSchema = z.object({
  params: z.object({
    conflictId: uuidSchema,
  }),
  body: z.object({
    resolution: resolutionTypeSchema,
    mergedData: z.record(z.string(), z.any()).optional(),
    notes: z.string().max(1000).optional(),
  }),
});

// Bulk resolve conflicts schema
export const bulkResolveConflictsSchema = z.object({
  body: z.object({
    conflicts: z.array(z.object({
      conflictId: uuidSchema,
      resolution: resolutionTypeSchema,
      mergedData: z.record(z.string(), z.any()).optional(),
    })).min(1).max(50),
  }),
});

// Device registration schema
export const registerDeviceSchema = z.object({
  body: z.object({
    deviceId: z.string().min(1).max(255),
    deviceName: z.string().min(1).max(255).optional(),
    deviceType: z.enum(['mobile', 'desktop', 'tablet', 'web']).optional(),
    capabilities: z.object({
      supportsOffline: z.boolean().default(true),
      supportsPush: z.boolean().default(false),
      supportsBackground: z.boolean().default(false),
    }).optional(),
  }),
});

// Incremental sync schema
export const incrementalSyncSchema = z.object({
  body: z.object({
    deviceId: z.string().min(1).max(255),
    resourceTypes: z.array(resourceTypeSchema).min(1),
    sinceTimestamp: dateStringSchema.optional(),
    includeDeleted: z.boolean().default(true),
    maxChanges: z.number().int().min(1).max(1000).default(500),
  }),
});

// Sync checkpoint schema
export const updateSyncCheckpointSchema = z.object({
  body: z.object({
    resourceType: resourceTypeSchema,
    timestamp: dateStringSchema,
    checkpointData: z.record(z.string(), z.any()).optional(),
  }),
});

// Cleanup operations schema
export const cleanupOperationsSchema = z.object({
  body: z.object({
    olderThanDays: z.number().int().min(1).max(365).default(30),
    includeFailed: z.boolean().default(false),
    dryRun: z.boolean().default(false),
  }),
});

// Sync analytics schema
export const syncAnalyticsSchema = z.object({
  query: z.object({
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    deviceId: z.string().max(255).optional(),
    aggregation: z.enum(['hour', 'day', 'week', 'month']).default('day'),
    ...paginationQuerySchema.shape,
  }),
});

// Retry failed operations schema
export const retryFailedOperationsSchema = z.object({
  body: z.object({
    operationIds: z.array(uuidSchema).min(1).max(100).optional(),
    deviceId: z.string().max(255).optional(),
    resetAttempts: z.boolean().default(false),
    maxAttempts: z.number().int().min(1).max(10).optional(),
  }),
});

// Export operation schema
export const exportSyncDataSchema = z.object({
  query: z.object({
    deviceId: z.string().max(255).optional(),
    status: syncStatusSchema.optional(),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    format: z.enum(['json', 'csv']).default('json'),
  }),
});

// Import operations schema
export const importSyncDataSchema = z.object({
  body: z.object({
    operations: z.array(z.object({
      operation: syncOperationSchema,
      resourceType: resourceTypeSchema,
      resourceId: uuidSchema.optional(),
      data: z.record(z.string(), z.any()),
      clientTimestamp: dateStringSchema,
      deviceId: z.string().min(1).max(255),
    })).min(1).max(1000),
    skipConflicts: z.boolean().default(false),
    overwriteExisting: z.boolean().default(false),
  }),
});

// Sync health check schema
export const syncHealthCheckSchema = z.object({
  query: z.object({
    deviceId: z.string().max(255).optional(),
    detailed: z.coerce.boolean().default(false),
  }),
});

// Manual sync trigger schema
export const manualSyncTriggerSchema = z.object({
  body: z.object({
    deviceId: z.string().min(1).max(255).optional(),
    resourceTypes: z.array(resourceTypeSchema).optional(),
    direction: z.enum(['push', 'pull', 'bidirectional']).default('bidirectional'),
    forceFull: z.boolean().default(false),
  }),
});

// Export types for TypeScript
export type SyncOperation = z.infer<typeof syncOperationSchema>;
export type ResourceType = z.infer<typeof resourceTypeSchema>;
export type SyncStatus = z.infer<typeof syncStatusSchema>;
export type ConflictType = z.infer<typeof conflictTypeSchema>;
export type ResolutionType = z.infer<typeof resolutionTypeSchema>;

export type QueueOperationInput = z.infer<typeof queueOperationSchema>['body'];
export type ProcessSyncQueueInput = z.infer<typeof processSyncQueueSchema>['body'];
export type GetSyncStatusQuery = z.infer<typeof getSyncStatusSchema>['query'];
export type GetSyncConflictsQuery = z.infer<typeof getSyncConflictsSchema>['query'];
export type ResolveConflictInput = z.infer<typeof resolveConflictSchema>['body'];
export type BulkResolveConflictsInput = z.infer<typeof bulkResolveConflictsSchema>['body'];
export type RegisterDeviceInput = z.infer<typeof registerDeviceSchema>['body'];
export type IncrementalSyncInput = z.infer<typeof incrementalSyncSchema>['body'];
export type UpdateSyncCheckpointInput = z.infer<typeof updateSyncCheckpointSchema>['body'];
export type CleanupOperationsInput = z.infer<typeof cleanupOperationsSchema>['body'];
export type SyncAnalyticsQuery = z.infer<typeof syncAnalyticsSchema>['query'];
export type RetryFailedOperationsInput = z.infer<typeof retryFailedOperationsSchema>['body'];
export type ExportSyncDataQuery = z.infer<typeof exportSyncDataSchema>['query'];
export type ImportSyncDataInput = z.infer<typeof importSyncDataSchema>['body'];
export type SyncHealthCheckQuery = z.infer<typeof syncHealthCheckSchema>['query'];
export type ManualSyncTriggerInput = z.infer<typeof manualSyncTriggerSchema>['body'];