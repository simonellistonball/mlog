import { z } from 'zod';
import {
  uuidSchema,
  nameSchema,
  descriptionSchema,
  colorSchema,
  paginationQuerySchema,
  searchQuerySchema,
  stringArraySchema,
  sortOrderSchema,
} from './common';

/**
 * Metric-related validation schemas
 */

// Metric type enum
const metricTypeSchema = z.enum([
  'NUMBER',
  'SCALE',
  'BOOLEAN',
  'TEXT',
  'DURATION',
  'CHOICE',
]);

// Metric category enum (from template service)
const metricCategorySchema = z.enum([
  'Health',
  'Fitness',
  'Mood',
  'Sleep',
  'Nutrition',
  'Habits',
  'Productivity',
  'Finance',
  'Social',
  'Learning',
  'Work',
  'Personal',
]);

// Base metric configuration schemas for each type
export const numberMetricConfigSchema = z.object({
  unit: z.string().max(20).optional(),
  precision: z.number().int().min(0).max(10).default(2),
  min: z.number().optional(),
  max: z.number().optional(),
  step: z.number().positive().optional(),
  displayFormat: z
    .enum(['decimal', 'integer', 'currency', 'percentage'])
    .default('decimal'),
  defaultValue: z.number().optional(),
});

export const scaleMetricConfigSchema = z
  .object({
    min: z.number().int(),
    max: z.number().int(),
    step: z.number().int().positive().default(1),
    labels: z
      .object({
        min: z.string().max(50).optional(),
        max: z.string().max(50).optional(),
        middle: z.string().max(50).optional(),
      })
      .optional(),
    showNumbers: z.boolean().default(true),
    orientation: z.enum(['horizontal', 'vertical']).default('horizontal'),
    color: colorSchema.optional(),
  })
  .refine(data => data.max > data.min, {
    message: 'Maximum value must be greater than minimum value',
  });

export const booleanMetricConfigSchema = z.object({
  labels: z
    .object({
      true: z.string().max(50).default('Yes'),
      false: z.string().max(50).default('No'),
    })
    .default({ true: 'Yes', false: 'No' }),
  displayStyle: z.enum(['checkbox', 'toggle', 'radio']).default('checkbox'),
  defaultValue: z.boolean().optional(),
});

export const textMetricConfigSchema = z
  .object({
    maxLength: z.number().int().min(1).max(10000).default(500),
    minLength: z.number().int().min(0).default(0),
    multiline: z.boolean().default(false),
    placeholder: z.string().max(200).optional(),
    validation: z
      .object({
        pattern: z.string().optional(),
        patternMessage: z.string().max(200).optional(),
      })
      .optional(),
    allowEmpty: z.boolean().default(true),
  })
  .refine(data => data.maxLength >= data.minLength, {
    message: 'Maximum length must be greater than or equal to minimum length',
  });

export const durationMetricConfigSchema = z.object({
  unit: z.enum(['seconds', 'minutes', 'hours', 'days']).default('minutes'),
  precision: z.enum(['seconds', 'minutes', 'hours']).default('minutes'),
  format: z.enum(['decimal', 'time', 'human']).default('time'),
  min: z.number().min(0).default(0),
  max: z.number().positive().optional(),
  allowZero: z.boolean().default(true),
});

export const choiceMetricConfigSchema = z
  .object({
    options: z
      .array(
        z.object({
          value: z.string().max(100),
          label: z.string().max(100),
          color: colorSchema.optional(),
          icon: z.string().max(50).optional(),
        })
      )
      .min(2, 'At least 2 options are required')
      .max(20, 'Maximum 20 options allowed'),
    allowMultiple: z.boolean().default(false),
    allowOther: z.boolean().default(false),
    otherLabel: z.string().max(50).default('Other'),
  })
  .refine(
    data => {
      const values = data.options.map(opt => opt.value);
      return new Set(values).size === values.length;
    },
    {
      message: 'Option values must be unique',
    }
  );

// Create metric schema
export const createMetricSchema = z.object({
  body: z.object({
    name: nameSchema,
    description: descriptionSchema,
    type: metricTypeSchema,
    config: z.record(z.string(), z.any()), // Will be validated by metric type service
    category: metricCategorySchema.optional(),
    icon: z.string().max(50).optional(),
    color: colorSchema.optional(),
    isTemplate: z.boolean().default(false),
    sortOrder: z.number().int().min(0).default(0),
    tags: stringArraySchema,
    isPrivate: z.boolean().default(false),
  }),
});

// Update metric schema
export const updateMetricSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
  }),
  body: z
    .object({
      name: nameSchema.optional(),
      description: descriptionSchema,
      config: z.record(z.string(), z.any()).optional(), // Will be validated by metric type service
      category: metricCategorySchema.optional(),
      icon: z.string().max(50).optional(),
      color: colorSchema.optional(),
      sortOrder: z.number().int().min(0).optional(),
      tags: stringArraySchema.optional(),
      isPrivate: z.boolean().optional(),
      isActive: z.boolean().optional(),
    })
    .refine(data => Object.keys(data).length > 0, {
      message: 'At least one field must be provided for update',
    }),
});

// Get metric schema
export const getMetricSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
  }),
});

// Delete metric schema
export const deleteMetricSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
  }),
});

// List metrics schema
export const listMetricsSchema = z.object({
  query: z.object({
    ...paginationQuerySchema.shape,
    type: metricTypeSchema.optional(),
    category: metricCategorySchema.optional(),
    isTemplate: z.coerce.boolean().optional(),
    isPrivate: z.coerce.boolean().optional(),
    isActive: z.coerce.boolean().optional(),
    tags: z
      .string()
      .transform(val => val.split(',').map(tag => tag.trim()))
      .optional(),
    sortBy: z
      .enum(['name', 'createdAt', 'updatedAt', 'sortOrder', 'category'])
      .default('sortOrder'),
    sortOrder: sortOrderSchema,
    search: z.string().max(200).optional(),
  }),
});

// Validate metric config schema
export const validateMetricConfigSchema = z.object({
  body: z.object({
    type: metricTypeSchema,
    config: z.record(z.string(), z.any()),
  }),
});

// Validate metric value schema
export const validateMetricValueSchema = z.object({
  body: z.object({
    metricId: uuidSchema,
    value: z.any(), // Will be validated based on metric type
  }),
});

// Bulk create metrics schema
export const bulkCreateMetricsSchema = z.object({
  body: z.object({
    metrics: z
      .array(
        z.object({
          name: nameSchema,
          description: descriptionSchema,
          type: metricTypeSchema,
          config: z.record(z.string(), z.any()),
          category: metricCategorySchema.optional(),
          icon: z.string().max(50).optional(),
          color: colorSchema.optional(),
          sortOrder: z.number().int().min(0).default(0),
          tags: stringArraySchema,
          isPrivate: z.boolean().default(false),
        })
      )
      .min(1, 'At least one metric is required')
      .max(50, 'Maximum 50 metrics allowed per bulk operation'),
  }),
});

// Bulk update metrics schema
export const bulkUpdateMetricsSchema = z.object({
  body: z.object({
    updates: z
      .array(
        z.object({
          metricId: uuidSchema,
          name: nameSchema.optional(),
          description: descriptionSchema,
          config: z.record(z.string(), z.any()).optional(),
          category: metricCategorySchema.optional(),
          icon: z.string().max(50).optional(),
          color: colorSchema.optional(),
          sortOrder: z.number().int().min(0).optional(),
          tags: stringArraySchema.optional(),
          isPrivate: z.boolean().optional(),
          isActive: z.boolean().optional(),
        })
      )
      .min(1, 'At least one update is required')
      .max(50, 'Maximum 50 updates allowed per bulk operation'),
  }),
});

// Reorder metrics schema
export const reorderMetricsSchema = z.object({
  body: z.object({
    metrics: z
      .array(
        z.object({
          metricId: uuidSchema,
          sortOrder: z.number().int().min(0),
        })
      )
      .min(1, 'At least one metric is required'),
  }),
});

// Import metrics schema
export const importMetricsSchema = z.object({
  body: z.object({
    source: z.enum(['csv', 'json', 'template']),
    data: z.any(), // Will be validated based on source type
    options: z
      .object({
        overwrite: z.boolean().default(false),
        skipInvalid: z.boolean().default(true),
        dryRun: z.boolean().default(false),
      })
      .default(() => ({
        overwrite: false,
        skipInvalid: true,
        dryRun: false,
      })),
  }),
});

// Export metrics schema
export const exportMetricsSchema = z.object({
  query: z.object({
    format: z.enum(['csv', 'json', 'xlsx']).default('json'),
    metricIds: z
      .string()
      .transform(val => val.split(',').map(id => id.trim()))
      .optional(),
    includeEntries: z.coerce.boolean().default(false),
    dateFrom: z.date().optional(),
    dateTo: z.date().optional(),
  }),
});

// Get metric statistics schema
export const getMetricStatsSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
  }),
  query: z.object({
    period: z
      .enum(['day', 'week', 'month', 'quarter', 'year', 'all'])
      .default('month'),
    dateFrom: z.date().optional(),
    dateTo: z.date().optional(),
  }),
});

// Get metrics summary schema
export const getMetricsSummarySchema = z.object({
  query: z.object({
    period: z
      .enum(['day', 'week', 'month', 'quarter', 'year'])
      .default('month'),
    dateFrom: z.date().optional(),
    dateTo: z.date().optional(),
    categories: z
      .string()
      .transform(val => val.split(',').map(cat => cat.trim()))
      .optional(),
  }),
});

// Metric template schemas
export const getTemplatesSchema = z.object({
  query: z.object({
    category: metricCategorySchema.optional(),
    type: metricTypeSchema.optional(),
    popularOnly: z.coerce.boolean().default(false),
    search: z.string().max(200).optional(),
    limit: z.coerce.number().int().min(1).max(100).default(50),
    offset: z.coerce.number().int().min(0).default(0),
  }),
});

export const getTemplateSchema = z.object({
  params: z.object({
    templateId: z.string().min(1),
  }),
});

export const instantiateTemplateSchema = z.object({
  params: z.object({
    templateId: z.string().min(1),
  }),
  body: z.object({
    name: nameSchema.optional(),
    customConfig: z.record(z.string(), z.any()).optional(),
  }),
});

export const searchTemplatesSchema = z.object({
  query: z.object({
    ...searchQuerySchema.shape,
    category: metricCategorySchema.optional(),
    type: metricTypeSchema.optional(),
  }),
});

// Metric sharing schemas
export const shareMetricSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
  }),
  body: z.object({
    emails: z
      .array(z.string().email())
      .min(1, 'At least one email is required')
      .max(10, 'Maximum 10 emails allowed'),
    message: z.string().max(500).optional(),
    permissions: z.enum(['view', 'edit']).default('view'),
    expiresAt: z.date().optional(),
  }),
});

export const getSharedMetricsSchema = z.object({
  query: z.object({
    ...paginationQuerySchema.shape,
    permissions: z.enum(['view', 'edit']).optional(),
    sharedBy: z.string().email().optional(),
  }),
});

export const updateMetricSharingSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
    shareId: uuidSchema,
  }),
  body: z.object({
    permissions: z.enum(['view', 'edit']).optional(),
    expiresAt: z.date().optional(),
  }),
});

export const revokeMetricSharingSchema = z.object({
  params: z.object({
    metricId: uuidSchema,
    shareId: uuidSchema,
  }),
});

// Export types for TypeScript
export type CreateMetricInput = z.infer<typeof createMetricSchema>['body'];
export type UpdateMetricInput = z.infer<typeof updateMetricSchema>['body'];
export type ListMetricsQuery = z.infer<typeof listMetricsSchema>['query'];
export type ValidateMetricConfigInput = z.infer<
  typeof validateMetricConfigSchema
>['body'];
export type ValidateMetricValueInput = z.infer<
  typeof validateMetricValueSchema
>['body'];
export type BulkCreateMetricsInput = z.infer<
  typeof bulkCreateMetricsSchema
>['body'];
export type BulkUpdateMetricsInput = z.infer<
  typeof bulkUpdateMetricsSchema
>['body'];
export type ReorderMetricsInput = z.infer<typeof reorderMetricsSchema>['body'];
export type ImportMetricsInput = z.infer<typeof importMetricsSchema>['body'];
export type ExportMetricsQuery = z.infer<typeof exportMetricsSchema>['query'];
export type GetMetricStatsQuery = z.infer<typeof getMetricStatsSchema>['query'];
export type GetMetricsSummaryQuery = z.infer<
  typeof getMetricsSummarySchema
>['query'];
export type GetTemplatesQuery = z.infer<typeof getTemplatesSchema>['query'];
export type InstantiateTemplateInput = z.infer<
  typeof instantiateTemplateSchema
>['body'];
export type SearchTemplatesQuery = z.infer<
  typeof searchTemplatesSchema
>['query'];
export type ShareMetricInput = z.infer<typeof shareMetricSchema>['body'];
export type GetSharedMetricsQuery = z.infer<
  typeof getSharedMetricsSchema
>['query'];
export type UpdateMetricSharingInput = z.infer<
  typeof updateMetricSharingSchema
>['body'];

// Metric type configuration schemas export
export type NumberMetricConfig = z.infer<typeof numberMetricConfigSchema>;
export type ScaleMetricConfig = z.infer<typeof scaleMetricConfigSchema>;
export type BooleanMetricConfig = z.infer<typeof booleanMetricConfigSchema>;
export type TextMetricConfig = z.infer<typeof textMetricConfigSchema>;
export type DurationMetricConfig = z.infer<typeof durationMetricConfigSchema>;
export type ChoiceMetricConfig = z.infer<typeof choiceMetricConfigSchema>;
