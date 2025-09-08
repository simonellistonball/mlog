import { z } from 'zod';

// Request schemas
export const queueOperationBodySchema = z.object({
  operation: z.enum([
    'CREATE_ENTRY',
    'UPDATE_ENTRY',
    'DELETE_ENTRY',
    'CREATE_METRIC',
    'UPDATE_METRIC',
    'DELETE_METRIC',
  ]),
  resourceType: z.enum(['entry', 'metric']),
  resourceId: z.string().uuid().optional(),
  data: z.record(z.string(), z.any()),
  clientTimestamp: z.date().optional(),
  deviceId: z.string().min(1).max(255),
});

export const processSyncQueueBodySchema = z.object({
  deviceId: z.string().min(1).max(255).optional(),
  maxOperations: z.coerce.number().int().min(1).max(1000).default(100),
  conflictResolution: z.enum(['skip', 'auto_resolve']).default('skip'),
});

export const getSyncStatusQuerySchema = z.object({
  deviceId: z.string().min(1).max(255).optional(),
});

export const getSyncConflictsQuerySchema = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  conflictType: z
    .enum(['version', 'duplicate', 'dependency', 'constraint'])
    .optional(),
  resolved: z.coerce.boolean().optional(),
});

export const conflictParamsSchema = z.object({
  conflictId: z.string().uuid(),
});

export const resolveConflictBodySchema = z.object({
  resolution: z.enum(['client_wins', 'server_wins', 'merge', 'manual']),
  mergedData: z.record(z.string(), z.any()).optional(),
  notes: z.string().max(1000).optional(),
});

export const bulkResolveConflictsBodySchema = z.object({
  conflicts: z
    .array(
      z.object({
        conflictId: z.string().uuid(),
        resolution: z.enum(['client_wins', 'server_wins', 'merge', 'manual']),
        mergedData: z.record(z.string(), z.any()).optional(),
      })
    )
    .min(1)
    .max(50),
});

export const cleanupOperationsBodySchema = z.object({
  olderThanDays: z.coerce.number().int().min(1).max(365).default(30),
  includeFailed: z.coerce.boolean().default(false),
  dryRun: z.coerce.boolean().default(false),
});

export const syncHealthCheckQuerySchema = z.object({
  deviceId: z.string().max(255).optional(),
  detailed: z.coerce.boolean().default(false),
});

// Response schemas
export const queueOperationResponseSchema = z.object({
  operationId: z.string().uuid(),
  status: z.literal('pending'),
  queuePosition: z.number(),
});

export const processSyncQueueResponseSchema = z.object({
  success: z.boolean(),
  processedCount: z.number(),
  failedCount: z.number(),
  conflictCount: z.number(),
  conflicts: z.array(
    z.object({
      id: z.string().uuid(),
      operationId: z.string().uuid(),
      conflictType: z.string(),
      description: z.string(),
    })
  ),
  errors: z.array(
    z.object({
      operationId: z.string().uuid(),
      error: z.string(),
    })
  ),
});

export const syncStatusResponseSchema = z.object({
  pendingCount: z.number(),
  failedCount: z.number(),
  conflictCount: z.number(),
  lastSync: z.date().nullable(),
  syncInProgress: z.boolean(),
});

export const syncConflictSchema = z.object({
  id: z.string().uuid(),
  operationId: z.string().uuid(),
  conflictType: z.string(),
  description: z.string(),
  clientData: z.record(z.string(), z.any()),
  serverData: z.record(z.string(), z.any()),
  resolution: z.string().nullable(),
  createdAt: z.date(),
});

export const syncConflictsResponseSchema = z.object({
  conflicts: z.array(syncConflictSchema),
  total: z.number(),
  hasMore: z.boolean(),
});

export const resolveConflictResponseSchema = z.object({
  success: z.boolean(),
  resolution: z.string(),
});

export const bulkResolveConflictsResponseSchema = z.object({
  resolved: z.number(),
  failed: z.number(),
  errors: z.array(
    z.object({
      conflictId: z.string().uuid(),
      error: z.string(),
    })
  ),
});

export const cleanupOperationsResponseSchema = z.object({
  deletedCount: z.number(),
  dryRun: z.boolean(),
});

export const syncHealthCheckResponseSchema = z.object({
  healthy: z.boolean(),
  status: z.string(),
  pendingOperations: z.number(),
  failedOperations: z.number(),
  lastSync: z.date().nullable(),
  recommendations: z.array(z.string()),
});

export const errorResponseSchema = z.object({
  error: z.string(),
  message: z.string(),
});
