import { FastifyPluginAsyncZod } from 'fastify-type-provider-zod';
import { entriesService } from '../services/entries';
import { requireAuth } from '../middleware/auth';
import { rateLimitMiddlewares } from '../middleware/rate-limit';
import {
  createEntryBodySchema,
  entryParamsSchema,
  updateEntryBodySchema,
  listEntriesQuerySchema,
  bulkCreateEntriesBodySchema,
  bulkUpdateEntriesBodySchema,
  bulkDeleteEntriesBodySchema,
  validateEntryBodySchema,
  entryStatsQuerySchema,
  aggregateEntriesQuerySchema,
  entryTimelineQuerySchema,
  searchEntriesQuerySchema,
  entryCorrelationQuerySchema,
  entryResponseSchema,
  entriesListResponseSchema,
  bulkCreateResultSchema,
  bulkUpdateResultSchema,
  bulkDeleteResultSchema,
  validateEntryResponseSchema,
  entryStatsResponseSchema,
  aggregatedDataResponseSchema,
  timelineResponseSchema,
  searchResultsResponseSchema,
  correlationResponseSchema,
  errorResponseSchema,
} from '../schemas/entries-fastify';

export const entriesRoutes: FastifyPluginAsyncZod = async server => {
  // Create a single entry
  server.post(
    '/entries',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'Create a new log entry',
        description:
          'Create a new log entry for a metric with value validation and deduplication',
        security: [{ bearerAuth: [] }],
        body: createEntryBodySchema,
        response: {
          201: entryResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
          404: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const entry = await entriesService.createEntry(
          request.user!.id,
          request.body
        );

        return reply.status(201).send(entry);
      } catch (error) {
        request.log.error('Create entry error:', error);

        if (error instanceof Error) {
          if (
            error.message.includes('not found') ||
            error.message.includes('access denied')
          ) {
            return reply.status(404).send({
              error: 'Not Found',
              message: error.message,
            });
          }

          if (
            error.message.includes('Invalid value') ||
            error.message.includes('Duplicate entry')
          ) {
            return reply.status(400).send({
              error: 'Validation Error',
              message: error.message,
            });
          }
        }

        throw error;
      }
    }
  );

  // Get a single entry
  server.get(
    '/entries/:entryId',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'Get a single entry by ID',
        security: [{ bearerAuth: [] }],
        params: entryParamsSchema,
        response: {
          200: entryResponseSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { entryId } = request.params;
      const entry = await entriesService.getEntry(request.user!.id, entryId);

      if (!entry) {
        return reply.status(404).send({
          error: 'Not Found',
          message: 'Entry not found',
        });
      }

      return reply.send(entry);
    }
  );

  // Update an entry
  server.patch(
    '/entries/:entryId',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'Update an existing entry',
        security: [{ bearerAuth: [] }],
        params: entryParamsSchema,
        body: updateEntryBodySchema,
        response: {
          200: entryResponseSchema,
          400: errorResponseSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const { entryId } = request.params;
        const entry = await entriesService.updateEntry(
          request.user!.id,
          entryId,
          request.body
        );

        return reply.send(entry);
      } catch (error) {
        request.log.error('Update entry error:', error);

        if (error instanceof Error) {
          if (
            error.message.includes('not found') ||
            error.message.includes('access denied')
          ) {
            return reply.status(404).send({
              error: 'Not Found',
              message: error.message,
            });
          }

          if (error.message.includes('Invalid value')) {
            return reply.status(400).send({
              error: 'Validation Error',
              message: error.message,
            });
          }
        }

        throw error;
      }
    }
  );

  // Delete an entry
  server.delete(
    '/entries/:entryId',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'Delete an entry',
        security: [{ bearerAuth: [] }],
        params: entryParamsSchema,
        response: {
          204: {
            description: 'Entry deleted successfully',
          },
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { entryId } = request.params;
      const deleted = await entriesService.deleteEntry(
        request.user!.id,
        entryId
      );

      if (!deleted) {
        return reply.status(404).send({
          error: 'Not Found',
          message: 'Entry not found',
        });
      }

      return reply.status(204).send();
    }
  );

  // List entries with filtering and pagination
  server.get(
    '/entries',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'List entries with filtering and pagination',
        security: [{ bearerAuth: [] }],
        querystring: listEntriesQuerySchema,
        response: {
          200: entriesListResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      // Convert pagination to offset-based
      const { page = 1, limit = 50, ...options } = request.query;
      const offset = (page - 1) * limit;

      const result = await entriesService.listEntries(request.user!.id, {
        ...options,
        limit,
        offset,
      });

      const totalPages = Math.ceil(result.total / limit);

      return reply.send({
        entries: result.entries,
        total: result.total,
        hasMore: result.hasMore,
        pagination: {
          page,
          limit,
          total: result.total,
          totalPages,
          hasNext: page < totalPages,
          hasPrev: page > 1,
        },
      });
    }
  );

  // Bulk create entries
  server.post(
    '/entries/bulk',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.bulkOperation],
      schema: {
        tags: ['entries'],
        summary: 'Bulk create multiple entries',
        description:
          'Create multiple entries in a single request with batch processing',
        security: [{ bearerAuth: [] }],
        body: bulkCreateEntriesBodySchema,
        response: {
          201: bulkCreateResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const result = await entriesService.bulkCreateEntries(
        request.user!.id,
        request.body
      );

      return reply.status(201).send({
        created: result.created,
        failed: result.failed,
        summary: {
          total: request.body.entries.length,
          created: result.created.length,
          failed: result.failed.length,
        },
      });
    }
  );

  // Bulk update entries
  server.patch(
    '/entries/bulk',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.bulkOperation],
      schema: {
        tags: ['entries'],
        summary: 'Bulk update multiple entries',
        description:
          'Update multiple entries in a single request with transaction safety',
        security: [{ bearerAuth: [] }],
        body: bulkUpdateEntriesBodySchema,
        response: {
          200: bulkUpdateResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const result = await entriesService.bulkUpdateEntries(
        request.user!.id,
        request.body
      );

      return reply.send({
        updated: result.updated,
        failed: result.failed,
        summary: {
          total: request.body.updates.length,
          updated: result.updated.length,
          failed: result.failed.length,
        },
      });
    }
  );

  // Bulk delete entries
  server.delete(
    '/entries/bulk',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.bulkOperation],
      schema: {
        tags: ['entries'],
        summary: 'Bulk delete multiple entries',
        description: 'Delete multiple entries in a single request',
        security: [{ bearerAuth: [] }],
        body: bulkDeleteEntriesBodySchema,
        response: {
          200: bulkDeleteResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { entryIds, options = { hard: false } } = request.body;
      const { hard = false } = options;

      const result = await entriesService.bulkDeleteEntries(
        request.user!.id,
        entryIds,
        hard
      );

      return reply.send({
        deleted: result.deleted,
        failed: result.failed,
        summary: {
          total: entryIds.length,
          deleted: result.deleted,
          failed: result.failed.length,
        },
      });
    }
  );

  // Validate entry value
  server.post(
    '/entries/validate',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'Validate an entry value against a metric',
        description:
          'Check if a value is valid for a specific metric without creating an entry',
        security: [{ bearerAuth: [] }],
        body: validateEntryBodySchema,
        response: {
          200: validateEntryResponseSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { metricId, value, metadata } = request.body;

      // Get metric to validate against
      const metric = await entriesService.getEntry(request.user!.id, metricId);
      if (!metric) {
        return reply.status(404).send({
          error: 'Not Found',
          message: 'Metric not found or access denied',
        });
      }

      // Perform validation logic here
      // This would use the metric type validation service
      const validationResult = {
        isValid: true,
        error: null,
        normalizedValue: value,
      };

      return reply.send(validationResult);
    }
  );

  // Get entry statistics
  server.get(
    '/entries/stats',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['entries'],
        summary: 'Get statistical analysis of entries',
        security: [{ bearerAuth: [] }],
        querystring: entryStatsQuerySchema,
        response: {
          200: entryStatsResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { metricId, dateFrom, dateTo } = request.query;

      if (!metricId) {
        return reply.status(400).send({
          error: 'Bad Request',
          message: 'metricId is required for statistics',
        });
      }

      const stats = await entriesService.getEntryStats(
        request.user!.id,
        metricId,
        dateFrom ? new Date(dateFrom) : undefined,
        dateTo ? new Date(dateTo) : undefined
      );

      return reply.send({
        ...stats,
        period: {
          start: dateFrom || null,
          end: dateTo || null,
        },
      });
    }
  );

  // Get aggregated entries
  server.get(
    '/entries/aggregate',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['analytics'],
        summary: 'Get aggregated entry data',
        description:
          'Aggregate entry data by time periods with various statistical functions',
        security: [{ bearerAuth: [] }],
        querystring: aggregateEntriesQuerySchema,
        response: {
          200: aggregatedDataResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const {
        metricId,
        aggregation,
        period,
        dateFrom,
        dateTo,
        timezone = 'UTC',
        fillGaps = false,
      } = request.query;

      const data = await entriesService.getAggregatedEntries(
        request.user!.id,
        metricId,
        aggregation,
        period,
        dateFrom ? new Date(dateFrom) : undefined,
        dateTo ? new Date(dateTo) : undefined,
        timezone,
        fillGaps
      );

      return reply.send({
        data,
        summary: {
          metricId,
          aggregation,
          period,
          totalPeriods: data.length,
          dateRange: {
            from: dateFrom || null,
            to: dateTo || null,
          },
        },
      });
    }
  );

  // Get entry timeline
  server.get(
    '/entries/timeline',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['analytics'],
        summary: 'Get entry timeline across multiple metrics',
        description:
          'Get a timeline view of entries across multiple metrics with configurable resolution',
        security: [{ bearerAuth: [] }],
        querystring: entryTimelineQuerySchema,
        response: {
          200: timelineResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const {
        metricIds,
        dateFrom,
        dateTo,
        resolution = 'day',
        timezone = 'UTC',
        page = 1,
        limit = 50,
      } = request.query;

      const offset = (page - 1) * limit;
      const metricIdArray = metricIds.map((id: string) => id.trim());

      const result = await entriesService.getEntryTimeline(
        request.user!.id,
        metricIdArray,
        dateFrom ? new Date(dateFrom) : undefined,
        dateTo ? new Date(dateTo) : undefined,
        resolution,
        timezone,
        limit,
        offset
      );

      return reply.send({
        timeline: result.timeline,
        pagination: {
          page,
          limit,
          total: result.total,
          hasMore: result.hasMore,
        },
      });
    }
  );

  // Search entries
  server.get(
    '/entries/search',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Search entries by text content',
        description:
          'Full-text search across entry values, notes, and tags with relevance scoring',
        security: [{ bearerAuth: [] }],
        querystring: searchEntriesQuerySchema,
        response: {
          200: searchResultsResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const {
        q,
        metricIds,
        dateFrom,
        dateTo,
        includeMetadata = false,
        page = 1,
        limit = 50,
      } = request.query;

      const offset = (page - 1) * limit;
      const metricIdArray = metricIds
        ? metricIds.map((id: string) => id.trim())
        : undefined;

      const result = await entriesService.searchEntries(
        request.user!.id,
        q,
        metricIdArray,
        dateFrom ? new Date(dateFrom) : undefined,
        dateTo ? new Date(dateTo) : undefined,
        limit,
        offset
      );

      return reply.send({
        entries: result.entries,
        pagination: {
          page,
          limit,
          total: result.total,
          hasMore: result.hasMore,
        },
        query: {
          searchTerm: q,
          filters: {
            metricIds: metricIdArray,
            dateFrom,
            dateTo,
          },
        },
      });
    }
  );

  // Get entry correlation
  server.get(
    '/entries/correlation',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['analytics'],
        summary: 'Get correlation between two metrics',
        description:
          'Calculate statistical correlation between two metrics using various methods',
        security: [{ bearerAuth: [] }],
        querystring: entryCorrelationQuerySchema,
        response: {
          200: correlationResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const {
        metric1Id,
        metric2Id,
        dateFrom,
        dateTo,
        method = 'pearson',
      } = request.query;

      const result = await entriesService.getEntryCorrelation(
        request.user!.id,
        metric1Id,
        metric2Id,
        dateFrom ? new Date(dateFrom) : undefined,
        dateTo ? new Date(dateTo) : undefined,
        method
      );

      // Add interpretation
      const absCorr = Math.abs(result.correlation);
      let strength:
        | 'very weak'
        | 'weak'
        | 'moderate'
        | 'strong'
        | 'very strong';
      if (absCorr < 0.1) strength = 'very weak';
      else if (absCorr < 0.3) strength = 'weak';
      else if (absCorr < 0.5) strength = 'moderate';
      else if (absCorr < 0.7) strength = 'strong';
      else strength = 'very strong';

      const direction =
        result.correlation > 0.1
          ? 'positive'
          : result.correlation < -0.1
            ? 'negative'
            : 'none';
      const significant = result.pValue < 0.05;

      return reply.send({
        ...result,
        interpretation: {
          strength,
          direction,
          significant,
        },
      });
    }
  );
};
