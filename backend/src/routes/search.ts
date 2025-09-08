import { FastifyPluginAsyncZod } from 'fastify-type-provider-zod';
import { searchService } from '../services/search';
import { requireAuth } from '../middleware/auth';
import { rateLimitMiddlewares } from '../middleware/rate-limit';
import {
  basicSearchQuerySchema,
  advancedSearchBodySchema,
  saveSearchBodySchema,
  executeSavedSearchParamsSchema,
  executeSavedSearchQuerySchema,
  searchByDateRangeQuerySchema,
  searchByTagsQuerySchema,
  tagSuggestionsQuerySchema,
  basicSearchResultSchema,
  advancedSearchResultSchema,
  savedSearchSchema,
  savedSearchesListSchema,
  tagSuggestionsResponseSchema,
  errorResponseSchema,
} from '../schemas/search-fastify';

export const searchRoutes: FastifyPluginAsyncZod = async server => {
  // Basic search
  server.get(
    '/search',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Search entries with basic filters',
        description:
          'Search entries using text query, date ranges, tags, and other basic filters',
        security: [{ bearerAuth: [] }],
        querystring: basicSearchQuerySchema,
        response: {
          200: basicSearchResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = (request as any).user;
      const query = request.query;

      // Transform query to filters and options
      const filters = {
        query: query.q,
        metricIds: query.metricIds
          ? query.metricIds.map(id => id.trim())
          : undefined,
        tags: query.tags ? query.tags.map(tag => tag.trim()) : undefined,
        dateFrom: query.dateFrom ? new Date(query.dateFrom) : undefined,
        dateTo: query.dateTo ? new Date(query.dateTo) : undefined,
        metricTypes: query.metricTypes
          ? query.metricTypes.split(',').map(type => type.trim())
          : undefined,
        categories: query.categories
          ? query.categories.split(',').map(cat => cat.trim())
          : undefined,
        valueRange:
          query.minValue !== undefined || query.maxValue !== undefined
            ? {
                min: query.minValue,
                max: query.maxValue,
              }
            : undefined,
        confidence:
          query.minConfidence !== undefined || query.maxConfidence !== undefined
            ? {
                min: query.minConfidence,
                max: query.maxConfidence,
              }
            : undefined,
        sources: query.sources
          ? query.sources.split(',').map(src => src.trim())
          : undefined,
        hasLocation: query.hasLocation,
        hasNotes: query.hasNotes,
      };

      const options = {
        limit: query.limit,
        offset: (query.page - 1) * query.limit,
        sortBy: query.sortBy,
        sortOrder: query.sortOrder,
        includeMetadata: query.includeMetadata,
        fuzzySearch: query.fuzzySearch,
        highlightTerms: query.highlightTerms,
      };

      const result = await searchService.search(user.id, filters, options);

      // Transform result to match response schema
      const transformedResult = {
        ...result,
        entries: result.entries.map(entry => ({
          ...entry,
          timestamp: entry.timestamp,
          createdAt: entry.createdAt,
          updatedAt: entry.updatedAt,
        })),
      };

      return reply.send(transformedResult);
    }
  );

  // Advanced search with complex filters
  server.post(
    '/search/advanced',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Advanced search with complex filters',
        description:
          'Perform advanced search with complex filtering and options',
        security: [{ bearerAuth: [] }],
        body: advancedSearchBodySchema,
        response: {
          200: advancedSearchResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = (request as any).user;
      const { filters, options } = request.body;

      // Convert date strings to Date objects
      const processedFilters = {
        ...filters,
        dateFrom: filters.dateFrom ? new Date(filters.dateFrom) : undefined,
        dateTo: filters.dateTo ? new Date(filters.dateTo) : undefined,
      };

      const result = await searchService.search(
        user.id,
        processedFilters,
        options
      );

      // Transform result to match response schema
      const transformedResult = {
        ...result,
        entries: result.entries.map(entry => ({
          ...entry,
          timestamp: entry.timestamp,
          createdAt: entry.createdAt,
          updatedAt: entry.updatedAt,
        })),
      };

      return reply.send(transformedResult);
    }
  );

  // Save a search
  server.post(
    '/search/saved',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Save a search for later use',
        security: [{ bearerAuth: [] }],
        body: saveSearchBodySchema,
        response: {
          201: savedSearchSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const user = (request as any).user;
        const { name, description, filters, options, isPublic } = request.body;

        const savedSearch = await searchService.saveSearch(
          user.id,
          name,
          description,
          filters,
          options
        );

        // Transform result to match response schema
        const transformedResult = {
          ...savedSearch,
          createdAt: savedSearch.createdAt,
        };

        return reply.status(201).send(transformedResult);
      } catch (error) {
        request.log.error('Save search error:', error);

        if (error instanceof Error && error.message.includes('unique')) {
          return reply.status(400).send({
            error: 'Duplicate Name',
            message: 'A saved search with this name already exists',
          });
        }

        throw error;
      }
    }
  );

  // Get saved searches
  server.get(
    '/search/saved',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Get user saved searches',
        security: [{ bearerAuth: [] }],
        response: {
          200: savedSearchesListSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = (request as any).user;
      const savedSearches = await searchService.getSavedSearches(user.id);

      // Transform result to match response schema
      const transformedSearches = savedSearches.map(search => ({
        ...search,
        createdAt: search.createdAt,
        lastUsed: search.lastUsed ? search.lastUsed : null,
      }));

      return reply.send({ savedSearches: transformedSearches });
    }
  );

  // Execute a saved search
  server.get(
    '/search/saved/:searchId/execute',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Execute a saved search',
        security: [{ bearerAuth: [] }],
        params: executeSavedSearchParamsSchema,
        querystring: executeSavedSearchQuerySchema,
        response: {
          200: advancedSearchResultSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const user = (request as any).user;
        const { searchId } = request.params;
        const query = request.query;

        const overrideOptions = {
          limit: query.limit,
          offset: query.offset,
        };

        const result = await searchService.executeSavedSearch(
          user.id,
          searchId,
          overrideOptions
        );

        // Transform result to match response schema
        const transformedResult = {
          ...result,
          entries: result.entries.map(entry => ({
            ...entry,
            timestamp: entry.timestamp,
            createdAt: entry.createdAt,
            updatedAt: entry.updatedAt,
          })),
        };

        return reply.send(transformedResult);
      } catch (error) {
        request.log.error('Execute saved search error:', error);

        if (error instanceof Error && error.message.includes('not found')) {
          return reply.status(404).send({
            error: 'Not Found',
            message: 'Saved search not found',
          });
        }

        throw error;
      }
    }
  );

  // Search by date range
  server.get(
    '/search/by-date',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Search entries by date range',
        security: [{ bearerAuth: [] }],
        querystring: searchByDateRangeQuerySchema,
        response: {
          200: basicSearchResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = (request as any).user;
      const { dateFrom, dateTo, metricIds, includeMetadata, page, limit } =
        request.query;

      const filters = {
        dateFrom: new Date(dateFrom),
        dateTo: new Date(dateTo),
        metricIds: metricIds ? metricIds.map(id => id.trim()) : undefined,
      };

      const options = {
        limit,
        offset: (page - 1) * limit,
        includeMetadata,
        sortBy: 'timestamp' as const,
        sortOrder: 'desc' as const,
      };

      const result = await searchService.search(user.id, filters, options);

      // Transform result to match response schema
      const transformedResult = {
        ...result,
        entries: result.entries.map(entry => ({
          ...entry,
          timestamp: entry.timestamp,
          createdAt: entry.createdAt,
          updatedAt: entry.updatedAt,
        })),
      };

      return reply.send(transformedResult);
    }
  );

  // Search by tags
  server.get(
    '/search/by-tags',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Search entries by tags',
        security: [{ bearerAuth: [] }],
        querystring: searchByTagsQuerySchema,
        response: {
          200: basicSearchResultSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = (request as any).user;
      const { tags, matchAll, includeMetadata, page, limit } = request.query;

      const filters = { tags: tags.map(tag => tag.trim()) };
      const options = {
        limit,
        offset: (page - 1) * limit,
        includeMetadata,
        sortBy: 'timestamp' as const,
        sortOrder: 'desc' as const,
      };

      const result = await searchService.search(user.id, filters, options);

      // Transform result to match response schema
      const transformedResult = {
        ...result,
        entries: result.entries.map(entry => ({
          ...entry,
          timestamp: entry.timestamp,
          createdAt: entry.createdAt,
          updatedAt: entry.updatedAt,
        })),
      };

      return reply.send(transformedResult);
    }
  );

  // Get tag suggestions
  server.get(
    '/search/suggestions/tags',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['search'],
        summary: 'Get tag suggestions',
        security: [{ bearerAuth: [] }],
        querystring: tagSuggestionsQuerySchema,
        response: {
          200: tagSuggestionsResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = (request as any).user;
      const { partial, limit } = request.query;

      // For now, return empty suggestions - this needs to be implemented in the service
      const suggestions: Array<{ tag: string; count: number }> = [];

      return reply.send({
        suggestions,
      });
    }
  );
};
