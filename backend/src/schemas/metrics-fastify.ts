import { z } from 'zod';
import { METRIC_TYPES } from '../services/metrics';
import { METRIC_CATEGORIES } from '../services/metric-templates';
import { metricConfigSchemas } from '../services/metric-types';

// UUID schema
const uuidSchema = z.uuid();

// Common schemas
const metricTypeSchema = z.enum(METRIC_TYPES);
const metricCategorySchema = z.enum(METRIC_CATEGORIES);

// Metric params schema
export const metricParamsSchema = z.object({
  id: uuidSchema,
});

// List metrics query schema
export const metricListSchema = z.object({
  includeInactive: z.coerce.boolean().default(false),
  includeTemplates: z.coerce.boolean().default(false),
  category: z.string().optional(),
  type: metricTypeSchema.optional(),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  offset: z.coerce.number().int().min(0).default(0),
  sortBy: z.enum(['name', 'created_at', 'sort_order']).default('sort_order'),
  sortOrder: z.enum(['asc', 'desc']).default('asc'),
});

// Create metric body schema
export const createMetricBodySchema = z
  .object({
    name: z.string().min(1).max(255),
    type: metricTypeSchema,
    config: z.record(z.string(), z.any()).default({}),
    category: z.string().max(100).optional(),
    icon: z.string().max(100).optional(),
    color: z
      .string()
      .regex(/^#[0-9A-Fa-f]{6}$/)
      .default('#3B82F6'),
    isTemplate: z.boolean().default(false),
    sortOrder: z.number().int().min(0).default(0),
  })
  .superRefine((data, ctx) => {
    // Validate config based on metric type
    const configSchema = metricConfigSchemas[data.type];
    if (!configSchema) return; // If no schema defined for type, allow any config
    
    try {
      configSchema.parse(data.config);
    } catch (error) {
      if (error instanceof z.ZodError) {
        // Add detailed error messages for each config field
        error.issues.forEach((issue) => {
          ctx.addIssue({
            code: z.ZodIssueCode.custom,
            message: issue.message,
            path: ['config', ...issue.path],
          });
        });
      } else {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          message: 'Invalid configuration for the specified metric type',
          path: ['config'],
        });
      }
    }
  });

// Update metric body schema
export const updateMetricBodySchema = z
  .object({
    name: z.string().min(1).max(255).optional(),
    type: metricTypeSchema.optional(),
    config: z.record(z.string(), z.any()).optional(),
    category: z.string().max(100).optional(),
    icon: z.string().max(100).optional(),
    color: z
      .string()
      .regex(/^#[0-9A-Fa-f]{6}$/)
      .optional(),
    isActive: z.boolean().optional(),
    isTemplate: z.boolean().optional(),
    sortOrder: z.number().int().min(0).optional(),
  })
  .superRefine((data, ctx) => {
    // If config is provided, validate it based on the type
    if (data.config && data.type) {
      const configSchema = metricConfigSchemas[data.type];
      if (!configSchema) return;
      
      try {
        configSchema.parse(data.config);
      } catch (error) {
        if (error instanceof z.ZodError) {
          // Add detailed error messages for each config field
          error.issues.forEach((issue) => {
            ctx.addIssue({
              code: z.ZodIssueCode.custom,
              message: issue.message,
              path: ['config', ...issue.path],
            });
          });
        } else {
          ctx.addIssue({
            code: z.ZodIssueCode.custom,
            message: 'Invalid configuration for the specified metric type',
            path: ['config'],
          });
        }
      }
    }
  });

// Reorder metrics body schema
export const reorderMetricsBodySchema = z.object({
  metricOrders: z
    .array(
      z.object({
        id: uuidSchema,
        sortOrder: z.number().int().min(0),
      })
    )
    .min(1),
});

// Metric type params schema
export const metricTypeParamsSchema = z.object({
  type: metricTypeSchema,
});

// Validate config body schema
export const validateConfigBodySchema = z.record(z.string(), z.any());

// Validate value body schema
export const validateValueBodySchema = z.object({
  value: z.any(),
  config: z.record(z.string(), z.any()).optional(),
});

// Template query schema
export const templateQuerySchema = z.object({
  category: metricCategorySchema.optional(),
  type: metricTypeSchema.optional(),
  popularOnly: z.coerce.boolean().default(false),
  search: z.string().optional(),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  offset: z.coerce.number().int().min(0).default(0),
});

// Template params schema
export const templateParamsSchema = z.object({
  templateId: z.string(),
});

// Instantiate template body schema
export const instantiateTemplateBodySchema = z.object({
  name: z.string().min(1).max(255).optional(),
});

// Popular templates query schema
export const popularTemplatesQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(50).default(10),
});

// Response schemas
export const metricResponseSchema = z.object({
  id: z.uuid(),
  userId: z.uuid(),
  name: z.string(),
  type: metricTypeSchema,
  config: z.record(z.string(), z.any()),
  isTemplate: z.boolean(),
  isActive: z.boolean(),
  category: z.string().nullable(),
  icon: z.string().nullable(),
  color: z.string(),
  sortOrder: z.number(),
  createdAt: z.date(),
  updatedAt: z.date(),
});

export const metricsListResponseSchema = z.object({
  metrics: z.array(metricResponseSchema),
  pagination: z.object({
    total: z.number(),
    limit: z.number(),
    offset: z.number(),
    hasMore: z.boolean(),
  }),
});

export const metricsByCategoryResponseSchema = z.record(
  z.string(),
  z.array(
    z.object({
      id: z.uuid(),
      name: z.string(),
      type: z.string(),
      config: z.record(z.string(), z.any()),
      icon: z.string().nullable(),
      color: z.string(),
      sortOrder: z.number(),
    })
  )
);

export const deleteMetricResponseSchema = z.object({
  message: z.string(),
});

export const reorderMetricsResponseSchema = z.object({
  message: z.string(),
});

export const metricTypesResponseSchema = z.object({
  types: z.array(
    z.object({
      type: z.string(),
      description: z.string(),
      defaultConfig: z.record(z.string(), z.any()),
    })
  ),
});

export const metricTypeSchemaResponseSchema = z.object({
  type: z.string(),
  schema: z.any(),
  defaultConfig: z.record(z.string(), z.any()),
  description: z.string(),
});

export const validateConfigResponseSchema = z.object({
  isValid: z.boolean(),
  validatedConfig: z.record(z.string(), z.any()),
  errors: z.array(z.string()).optional(),
  validationRules: z.array(z.string()),
});

export const validateValueResponseSchema = z.object({
  isValid: z.boolean(),
  normalizedValue: z.any(),
  errors: z.array(z.string()).optional(),
});

export const templateResponseSchema = z.object({
  id: z.uuid(),
  name: z.string(),
  description: z.string(),
  category: z.string(),
  type: z.string(),
  config: z.record(z.string(), z.any()),
  icon: z.string(),
  color: z.string(),
  tags: z.array(z.string()),
  isPopular: z.boolean(),
  usageCount: z.number(),
});

export const templatesListResponseSchema = z.object({
  templates: z.array(templateResponseSchema),
  pagination: z.object({
    total: z.number(),
    limit: z.number(),
    offset: z.number(),
    hasMore: z.boolean(),
  }),
});

export const templatesByCategoryResponseSchema = z.record(
  z.string(),
  z.array(
    z.object({
      id: z.uuid(),
      name: z.string(),
      description: z.string(),
      type: z.string(),
      icon: z.string(),
      color: z.string(),
      isPopular: z.boolean(),
    })
  )
);

export const popularTemplatesResponseSchema = z.object({
  templates: z.array(
    z.object({
      id: z.uuid(),
      name: z.string(),
      description: z.string(),
      category: z.string(),
      type: z.string(),
      icon: z.string(),
      color: z.string(),
      usageCount: z.number(),
    })
  ),
});

export const instantiatedMetricResponseSchema = z.object({
  id: z.uuid(),
  name: z.string(),
  type: z.string(),
  config: z.record(z.string(), z.any()),
  category: z.string().nullable(),
  icon: z.string().nullable(),
  color: z.string(),
  createdAt: z.date(),
});

export const templateStatsResponseSchema = z.object({
  totalTemplates: z.number(),
  categoryCounts: z.record(z.string(), z.number()),
  typeCounts: z.record(z.string(), z.number()),
  popularCount: z.number(),
});

// Error response schemas
export const errorResponseSchema = z.object({
  error: z.string(),
  message: z.string(),
  statusCode: z.number().optional(),
  details: z.array(z.object({
    field: z.string(),
    message: z.string(),
    keyword: z.string().optional(),
    params: z.any().optional(),
  })).optional(),
  validation: z.array(z.any()).optional(),
  issues: z.array(z.any()).optional(),
});
