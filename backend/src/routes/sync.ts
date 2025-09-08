import { FastifyPluginAsyncZod } from 'fastify-type-provider-zod';
import { syncQueueService } from '../services/sync-queue';
import { requireAuth } from '../middleware/auth';
import { rateLimitMiddlewares } from '../middleware/rate-limit';
import {
  queueOperationBodySchema,
  processSyncQueueBodySchema,
  getSyncStatusQuerySchema,
  getSyncConflictsQuerySchema,
  conflictParamsSchema,
  resolveConflictBodySchema,
  bulkResolveConflictsBodySchema,
  cleanupOperationsBodySchema,
  syncHealthCheckQuerySchema,
  queueOperationResponseSchema,
  processSyncQueueResponseSchema,
  syncStatusResponseSchema,
  syncConflictsResponseSchema,
  resolveConflictResponseSchema,
  bulkResolveConflictsResponseSchema,
  cleanupOperationsResponseSchema,
  syncHealthCheckResponseSchema,
  errorResponseSchema,
} from '../schemas/sync-fastify';

export const syncRoutes: FastifyPluginAsyncZod = async server => {
  // Queue a sync operation
  server.post(
    '/sync/queue',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Queue an operation for offline sync',
        description:
          'Add an operation to the sync queue for processing when online',
        security: [{ bearerAuth: [] }],
        body: queueOperationBodySchema,
        response: {
          201: queueOperationResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const {
        operation,
        resourceType,
        resourceId,
        data,
        clientTimestamp,
        deviceId,
      } = request.body;

      const operationId = await syncQueueService.queueOperation(
        request.user!.id,
        deviceId,
        operation,
        resourceType,
        data,
        resourceId,
        clientTimestamp ? new Date(clientTimestamp) : undefined
      );

      return reply.status(201).send({
        operationId,
        status: 'pending',
        queuePosition: 1, // Would need queue position calculation
      });
    }
  );

  // Process sync queue
  server.post(
    '/sync/process',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Process pending sync operations',
        description: 'Process all pending sync operations for the user',
        security: [{ bearerAuth: [] }],
        body: processSyncQueueBodySchema,
        response: {
          200: processSyncQueueResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { deviceId } = request.body;

      const result = await syncQueueService.processSyncQueue(
        request.user!.id,
        deviceId
      );

      return reply.send(result);
    }
  );

  // Get sync status
  server.get(
    '/sync/status',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Get sync status for user',
        description:
          'Get current sync status including pending operations and conflicts',
        security: [{ bearerAuth: [] }],
        querystring: getSyncStatusQuerySchema,
        response: {
          200: syncStatusResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const status = await syncQueueService.getSyncStatus(request.user!.id);

      return reply.send({
        ...status,
        lastSync: status.lastSync || null,
        syncInProgress: false, // Would need to track active sync processes
      });
    }
  );

  // Get sync conflicts
  server.get(
    '/sync/conflicts',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Get sync conflicts for user',
        description: 'Get list of sync conflicts requiring resolution',
        security: [{ bearerAuth: [] }],
        querystring: getSyncConflictsQuerySchema,
        response: {
          200: syncConflictsResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const conflicts = await syncQueueService.getSyncConflicts(
        request.user!.id
      );

      const serializedConflicts = conflicts.map(conflict => ({
        ...conflict,
        resolution: conflict.resolution || null,
        createdAt: conflict.createdAt,
      }));

      return reply.send({
        conflicts: serializedConflicts,
        total: conflicts.length,
        hasMore: false, // Would need pagination implementation
      });
    }
  );

  // Resolve sync conflict
  server.post(
    '/sync/conflicts/:conflictId/resolve',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Resolve a sync conflict',
        description:
          'Resolve a specific sync conflict with chosen resolution strategy',
        security: [{ bearerAuth: [] }],
        params: conflictParamsSchema,
        body: resolveConflictBodySchema,
        response: {
          200: resolveConflictResponseSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { conflictId } = request.params;
      const { resolution, mergedData } = request.body;

      await syncQueueService.resolveConflict(
        request.user!.id,
        conflictId,
        resolution,
        mergedData
      );

      return reply.send({
        success: true,
        resolution,
      });
    }
  );

  // Bulk resolve conflicts
  server.post(
    '/sync/conflicts/resolve-bulk',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Bulk resolve sync conflicts',
        description: 'Resolve multiple sync conflicts at once',
        security: [{ bearerAuth: [] }],
        body: bulkResolveConflictsBodySchema,
        response: {
          200: bulkResolveConflictsResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { conflicts } = request.body;

      const results = {
        resolved: 0,
        failed: 0,
        errors: [] as Array<{ conflictId: string; error: string }>,
      };

      for (const conflict of conflicts) {
        try {
          await syncQueueService.resolveConflict(
            request.user!.id,
            conflict.conflictId,
            conflict.resolution,
            conflict.mergedData
          );
          results.resolved++;
        } catch (error) {
          results.failed++;
          results.errors.push({
            conflictId: conflict.conflictId,
            error: (error as Error).message,
          });
        }
      }

      return reply.send(results);
    }
  );

  // Cleanup old operations
  server.post(
    '/sync/cleanup',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Clean up old sync operations',
        description: 'Remove old completed sync operations to free up space',
        security: [{ bearerAuth: [] }],
        body: cleanupOperationsBodySchema,
        response: {
          200: cleanupOperationsResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { olderThanDays } = request.body;

      const deletedCount =
        await syncQueueService.cleanupCompletedOperations(olderThanDays);

      return reply.send({
        deletedCount,
        dryRun: false,
      });
    }
  );

  // Sync health check
  server.get(
    '/sync/health',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['sync'],
        summary: 'Check sync system health',
        description: 'Get health status of sync system for user',
        security: [{ bearerAuth: [] }],
        querystring: syncHealthCheckQuerySchema,
        response: {
          200: syncHealthCheckResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const status = await syncQueueService.getSyncStatus(request.user!.id);

      const healthy = status.failedCount === 0 && status.conflictCount === 0;
      const recommendations: string[] = [];

      if (status.failedCount > 0) {
        recommendations.push(
          'You have failed sync operations that need attention'
        );
      }
      if (status.conflictCount > 0) {
        recommendations.push(
          'You have sync conflicts that need to be resolved'
        );
      }
      if (status.pendingCount > 100) {
        recommendations.push(
          'Large number of pending operations detected - consider processing sync queue'
        );
      }

      return reply.send({
        healthy,
        status: healthy ? 'OK' : 'NEEDS_ATTENTION',
        pendingOperations: status.pendingCount,
        failedOperations: status.failedCount,
        lastSync: status.lastSync || null,
        recommendations,
      });
    }
  );
};
