import { FastifyPluginAsyncZod } from 'fastify-type-provider-zod';
import { z } from 'zod';
import { metricsService, METRIC_TYPES, CreateMetricInputGeneric, UpdateMetricInputGeneric } from '../services/metrics';
import { metricTypeValidationService } from '../services/metric-types';
import {
  metricTemplateService,
  METRIC_CATEGORIES,
} from '../services/metric-templates';
import { requireAuth } from '../middleware/auth';
import { rateLimitMiddlewares } from '../middleware/rate-limit';
import {
  metricParamsSchema,
  metricListSchema,
  createMetricBodySchema,
  updateMetricBodySchema,
  reorderMetricsBodySchema,
  metricTypeParamsSchema,
  validateConfigBodySchema,
  validateValueBodySchema,
  templateQuerySchema,
  templateParamsSchema,
  instantiateTemplateBodySchema,
  popularTemplatesQuerySchema,
  metricResponseSchema,
  metricsListResponseSchema,
  metricsByCategoryResponseSchema,
  deleteMetricResponseSchema,
  reorderMetricsResponseSchema,
  metricTypesResponseSchema,
  metricTypeSchemaResponseSchema,
  validateConfigResponseSchema,
  validateValueResponseSchema,
  templateResponseSchema,
  templatesListResponseSchema,
  templatesByCategoryResponseSchema,
  popularTemplatesResponseSchema,
  instantiatedMetricResponseSchema,
  templateStatsResponseSchema,
  errorResponseSchema,
} from '../schemas/metrics-fastify';
import { metricConfigSchemas } from '../services/metric-types';

export const metricsRoutes: FastifyPluginAsyncZod = async server => {
  // Get all metrics for the authenticated user
  server.get(
    '/metrics',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Get user metrics with filtering and pagination',
        security: [{ bearerAuth: [] }],
        querystring: metricListSchema,
        response: {
          200: metricsListResponseSchema,
          401: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const options = request.query;
      const result = await metricsService.getMetrics(request.user!.id, options);

      const response = {
        metrics: result.metrics.map(metric => ({
          id: metric.id,
          userId: metric.userId,
          name: metric.name,
          type: metric.type,
          config: metric.config,
          isTemplate: metric.isTemplate,
          isActive: metric.isActive,
          category: metric.category ?? null,
          icon: metric.icon ?? null,
          color: metric.color,
          sortOrder: metric.sortOrder,
          createdAt: metric.createdAt,
          updatedAt: metric.updatedAt,
        })),
        pagination: {
          total: result.total,
          limit: options.limit,
          offset: options.offset,
          hasMore: result.hasMore,
        },
      };

      return reply.send(response);
    }
  );

  // Get metrics grouped by category
  server.get(
    '/metrics/by-category',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Get metrics grouped by category',
        security: [{ bearerAuth: [] }],
        response: {
          200: metricsByCategoryResponseSchema,
          401: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const categorizedMetrics = await metricsService.getMetricsByCategory(
        request.user!.id
      );

      const response: Record<string, any[]> = {};
      Object.entries(categorizedMetrics).forEach(([category, metrics]) => {
        response[category] = metrics.map(metric => ({
          id: metric.id,
          name: metric.name,
          type: metric.type,
          config: metric.config,
          icon: metric.icon,
          color: metric.color,
          sortOrder: metric.sortOrder,
        }));
      });

      return reply.send(response);
    }
  );

  // Get a single metric by ID
  server.get(
    '/metrics/:id',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Get a specific metric by ID',
        security: [{ bearerAuth: [] }],
        params: metricParamsSchema,
        response: {
          200: metricResponseSchema,
          404: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { id } = request.params;
      const metric = await metricsService.getMetric(request.user!.id, id);

      if (!metric) {
        return reply.status(404).send({
          error: 'Not Found',
          message: 'Metric not found',
        });
      }

      return reply.send({
        id: metric.id,
        userId: metric.userId,
        name: metric.name,
        type: metric.type,
        config: metric.config,
        isTemplate: metric.isTemplate,
        isActive: metric.isActive,
        category: metric.category ?? null,
        icon: metric.icon ?? null,
        color: metric.color,
        sortOrder: metric.sortOrder,
        createdAt: metric.createdAt,
        updatedAt: metric.updatedAt,
      });
    }
  );

  // Create a new metric
  server.post(
    '/metrics',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Create a new metric',
        security: [{ bearerAuth: [] }],
        body: createMetricBodySchema,
        response: {
          201: metricResponseSchema,
          400: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const input = request.body as CreateMetricInputGeneric;
        const metric = await metricsService.createMetric(
          request.user!.id,
          input
        );

        return reply.status(201).send({
          id: metric.id,
          userId: metric.userId,
          name: metric.name,
          type: metric.type,
          config: metric.config,
          isTemplate: metric.isTemplate,
          isActive: metric.isActive,
          category: metric.category ?? null,
          icon: metric.icon ?? null,
          color: metric.color,
          sortOrder: metric.sortOrder,
          createdAt: metric.createdAt,
          updatedAt: metric.updatedAt,
        });
      } catch (error) {
        request.log.error('Create metric error:', error);

        if (
          error instanceof Error &&
          error.message.includes('already exists')
        ) {
          return reply.status(400).send({
            error: 'Duplicate Metric',
            message: error.message,
          });
        }

        throw error;
      }
    }
  );

  // Update a metric
  server.put(
    '/metrics/:id',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Update a metric',
        security: [{ bearerAuth: [] }],
        params: metricParamsSchema,
        body: updateMetricBodySchema,
        response: {
          200: metricResponseSchema,
          404: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const { id } = request.params;
        const input = request.body as UpdateMetricInputGeneric;

        const metric = await metricsService.updateMetric(
          request.user!.id,
          id,
          input
        );

        if (!metric) {
          return reply.status(404).send({
            error: 'Not Found',
            message: 'Metric not found',
          });
        }

        return reply.send({
          id: metric.id,
          userId: metric.userId,
          name: metric.name,
          type: metric.type,
          config: metric.config,
          isTemplate: metric.isTemplate,
          isActive: metric.isActive,
          category: metric.category ?? null,
          icon: metric.icon ?? null,
          color: metric.color,
          sortOrder: metric.sortOrder,
          createdAt: metric.createdAt,
          updatedAt: metric.updatedAt,
        });
      } catch (error) {
        request.log.error('Update metric error:', error);

        if (
          error instanceof Error &&
          error.message.includes('already exists')
        ) {
          return reply.status(400).send({
            error: 'Duplicate Metric',
            message: error.message,
          });
        }

        throw error;
      }
    }
  );

  // Delete a metric (soft delete)
  server.delete(
    '/metrics/:id',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Delete a metric (soft delete)',
        security: [{ bearerAuth: [] }],
        params: metricParamsSchema,
        response: {
          200: deleteMetricResponseSchema,
          404: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { id } = request.params;
      const deleted = await metricsService.deleteMetric(request.user!.id, id);

      if (!deleted) {
        return reply.status(404).send({
          error: 'Not Found',
          message: 'Metric not found',
        });
      }

      return reply.send({
        message: 'Metric deleted successfully',
      });
    }
  );

  // Reorder metrics
  server.post(
    '/metrics/reorder',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics'],
        summary: 'Reorder metrics by updating sort order',
        security: [{ bearerAuth: [] }],
        body: reorderMetricsBodySchema,
        response: {
          200: reorderMetricsResponseSchema,
          401: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { metricOrders } = request.body;
      await metricsService.reorderMetrics(request.user!.id, metricOrders);

      return reply.send({
        message: 'Metrics reordered successfully',
      });
    }
  );

  // Get metric type information
  server.get(
    '/metric-types',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'types'],
        summary: 'Get available metric types and their descriptions',
        response: {
          200: metricTypesResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (_request, reply) => {
      const types = METRIC_TYPES.map(type => ({
        type,
        description: metricTypeValidationService.getTypeDescription(type),
        defaultConfig: metricTypeValidationService.getDefaultConfig(type),
      }));

      return reply.send({ types });
    }
  );

  // Get configuration schema for a specific metric type
  server.get(
    '/metric-types/:type/schema',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'types'],
        summary: 'Get configuration schema for a specific metric type',
        params: metricTypeParamsSchema,
        response: {
          200: metricTypeSchemaResponseSchema,
          400: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { type } = request.params;

      const schema =
        metricConfigSchemas[type as keyof typeof metricConfigSchemas];
      const defaultConfig = metricTypeValidationService.getDefaultConfig(type);
      const description = metricTypeValidationService.getTypeDescription(type);

      return reply.send({
        type,
        schema: schema.shape,
        defaultConfig,
        description,
      });
    }
  );

  // Validate metric configuration
  server.post(
    '/metric-types/:type/validate-config',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'types'],
        summary: 'Validate configuration for a specific metric type',
        params: metricTypeParamsSchema,
        body: validateConfigBodySchema,
        response: {
          200: validateConfigResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { type } = request.params;
      const config = request.body;

      const validation = metricTypeValidationService.validateConfig(
        type,
        config
      );
      const rules = metricTypeValidationService.getValidationRules(
        type,
        validation.validatedConfig
      );

      return reply.send({
        isValid: validation.isValid,
        validatedConfig: validation.validatedConfig,
        errors: validation.errors,
        validationRules: rules,
      });
    }
  );

  // Validate metric value
  server.post(
    '/metric-types/:type/validate-value',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'types'],
        summary:
          'Validate a value for a specific metric type and configuration',
        params: metricTypeParamsSchema,
        body: validateValueBodySchema,
        response: {
          200: validateValueResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { type } = request.params;
      const { value, config } = request.body;

      const validation = metricTypeValidationService.validateValue(
        type,
        value,
        config
      );

      return reply.send({
        isValid: validation.isValid,
        normalizedValue: validation.normalizedValue,
        errors: validation.errors,
      });
    }
  );

  // Get metric templates
  server.get(
    '/templates',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'templates'],
        summary: 'Get metric templates with filtering and search',
        querystring: templateQuerySchema,
        response: {
          200: templatesListResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const options = request.query;
      const result = metricTemplateService.getTemplates(options);

      return reply.send({
        templates: result.templates.map(template => ({
          ...template,
          icon: template.icon ?? '',
        })),
        pagination: {
          total: result.total,
          limit: options.limit,
          offset: options.offset,
          hasMore: result.hasMore,
        },
      });
    }
  );

  // Get templates by category
  server.get(
    '/templates/by-category',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'templates'],
        summary: 'Get templates grouped by category',
        response: {
          200: templatesByCategoryResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (_request, reply) => {
      const categorizedTemplates =
        metricTemplateService.getTemplatesByCategory();

      const response: Record<string, any[]> = {};
      Object.entries(categorizedTemplates).forEach(([category, templates]) => {
        response[category] = templates.map(template => ({
          id: template.id,
          name: template.name,
          description: template.description,
          type: template.type,
          icon: template.icon ?? '',
          color: template.color,
          isPopular: template.isPopular,
        }));
      });

      return reply.send(response);
    }
  );

  // Get popular templates
  server.get(
    '/templates/popular',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'templates'],
        summary: 'Get popular metric templates',
        querystring: popularTemplatesQuerySchema,
        response: {
          200: popularTemplatesResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { limit } = request.query;
      const templates = metricTemplateService.getPopularTemplates(limit);

      return reply.send({
        templates: templates.map(template => ({
          id: template.id,
          name: template.name,
          description: template.description,
          category: template.category,
          type: template.type,
          icon: template.icon ?? '',
          color: template.color,
          usageCount: template.usageCount,
        })),
      });
    }
  );

  // Get single template
  server.get(
    '/templates/:templateId',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'templates'],
        summary: 'Get a specific template by ID',
        params: templateParamsSchema,
        response: {
          200: templateResponseSchema,
          404: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { templateId } = request.params;
      const template = metricTemplateService.getTemplate(templateId);

      if (!template) {
        return reply.status(404).send({
          error: 'Not Found',
          message: 'Template not found',
        });
      }

      return reply.send({
        ...template,
        icon: template.icon ?? '',
      });
    }
  );

  // Create metric from template
  server.post(
    '/templates/:templateId/instantiate',
    {
      preHandler: [requireAuth(), rateLimitMiddlewares.apiCall],
      schema: {
        tags: ['metrics', 'templates'],
        summary: 'Create a metric from a template',
        security: [{ bearerAuth: [] }],
        params: templateParamsSchema,
        body: instantiateTemplateBodySchema,
        response: {
          201: instantiatedMetricResponseSchema,
          404: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        const { templateId } = request.params;
        const { name } = request.body;

        const metricInput = metricTemplateService.templateToMetricInput(
          templateId,
          name
        );
        if (!metricInput) {
          return reply.status(404).send({
            error: 'Not Found',
            message: 'Template not found',
          });
        }

        const metric = await metricsService.createMetric(
          request.user!.id,
          metricInput
        );

        metricTemplateService.incrementUsageCount(templateId);

        return reply.status(201).send({
          id: metric.id,
          name: metric.name,
          type: metric.type,
          config: metric.config,
          category: metric.category ?? null,
          icon: metric.icon ?? null,
          color: metric.color,
          createdAt: metric.createdAt,
        });
      } catch (error) {
        request.log.error('Instantiate template error:', error);

        if (
          error instanceof Error &&
          error.message.includes('already exists')
        ) {
          return reply.status(400).send({
            error: 'Duplicate Metric',
            message: error.message,
          });
        }

        throw error;
      }
    }
  );

  // Get template statistics
  server.get(
    '/templates/stats',
    {
      preHandler: rateLimitMiddlewares.apiCall,
      schema: {
        tags: ['metrics', 'templates'],
        summary: 'Get template usage statistics',
        response: {
          200: templateStatsResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (_request, reply) => {
      const stats = metricTemplateService.getTemplateStats();
      return reply.send(stats);
    }
  );
};
