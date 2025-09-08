import { z } from 'zod';
import {
  uuidSchema,
  paginationQuerySchema,
  sortOrderSchema,
  dateStringSchema,
} from './common';

/**
 * Entry-related validation schemas
 */

// Entry value schemas based on metric types
export const numberValueSchema = z
  .number()
  .finite('Value must be a finite number');

export const scaleValueSchema = z
  .number()
  .int('Scale value must be an integer');

export const booleanValueSchema = z.boolean();

export const textValueSchema = z
  .string()
  .max(10000, 'Text value must not exceed 10,000 characters');

export const durationValueSchema = z
  .number()
  .min(0, 'Duration must be non-negative')
  .finite('Duration must be a finite number');

export const choiceValueSchema = z.union([
  z.string().max(100, 'Choice value must not exceed 100 characters'),
  z.array(z.string().max(100)).max(10, 'Maximum 10 choices allowed'),
]);

// Generic entry value (will be validated against metric type)
export const entryValueSchema = z.union([
  numberValueSchema,
  scaleValueSchema,
  booleanValueSchema,
  textValueSchema,
  durationValueSchema,
  choiceValueSchema,
]);

// Entry metadata schema
export const entryMetadataSchema = z
  .object({
    location: z
      .object({
        latitude: z.number().min(-90).max(90),
        longitude: z.number().min(-180).max(180),
        accuracy: z.number().min(0),
        address: z.string().max(500).optional(),
      })
      .optional(),
    mood: z
      .enum(['very_poor', 'poor', 'neutral', 'good', 'very_good'])
      .optional(),
    energy: z
      .enum(['very_low', 'low', 'moderate', 'high', 'very_high'])
      .optional(),
    stress: z
      .enum(['very_low', 'low', 'moderate', 'high', 'very_high'])
      .optional(),
    weather: z
      .object({
        condition: z.enum(['sunny', 'cloudy', 'rainy', 'snowy', 'stormy']).optional(),
        temperature: z.number().optional(),
        humidity: z.number().min(0).max(100).optional(),
      })
      .optional(),
    tags: z
      .array(z.string().max(50))
      .max(20, 'Maximum 20 tags allowed')
      .default([])
      .optional(),
    notes: z
      .string()
      .max(1000, 'Notes must not exceed 1,000 characters')
      .optional(),
    source: z.enum(['manual', 'import', 'api', 'automated']).default('manual'),
    confidence: z.number().min(0).max(1).optional(),
  })
  .strict();

// Create entry schema
export const createEntrySchema = z.object({
  body: z.object({
    metricId: uuidSchema,
    value: entryValueSchema,
    timestamp: dateStringSchema.optional(), // Defaults to current time if not provided
    metadata: entryMetadataSchema.default(() => ({
      tags: [],
      source: 'manual' as const,
    })),
  }),
});

// Update entry schema
export const updateEntrySchema = z.object({
  params: z.object({
    entryId: uuidSchema,
  }),
  body: z
    .object({
      value: entryValueSchema.optional(),
      timestamp: dateStringSchema.optional(),
      metadata: entryMetadataSchema.optional(),
    })
    .refine(data => Object.keys(data).length > 0, {
      message: 'At least one field must be provided for update',
    }),
});

// Get entry schema
export const getEntrySchema = z.object({
  params: z.object({
    entryId: uuidSchema,
  }),
});

// Delete entry schema
export const deleteEntrySchema = z.object({
  params: z.object({
    entryId: uuidSchema,
  }),
});

// List entries schema
export const listEntriesSchema = z.object({
  query: z.object({
    ...paginationQuerySchema.shape,
    metricId: uuidSchema.optional(),
    metricIds: z
      .string()
      .transform(val => val.split(',').map(id => id.trim()))
      .optional(),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    period: z.enum(['day', 'week', 'month', 'quarter', 'year']).optional(),
    tags: z
      .string()
      .transform(val => val.split(',').map(tag => tag.trim()))
      .optional(),
    source: z.enum(['manual', 'import', 'api', 'automated']).optional(),
    sortBy: z
      .enum(['timestamp', 'createdAt', 'updatedAt', 'value'])
      .default('timestamp'),
    sortOrder: sortOrderSchema,
    includeMetadata: z.coerce.boolean().default(false),
    minConfidence: z.coerce.number().min(0).max(1).optional(),
  }),
});

// Bulk create entries schema
export const bulkCreateEntriesSchema = z.object({
  body: z.object({
    entries: z
      .array(
        z.object({
          metricId: uuidSchema,
          value: entryValueSchema,
          timestamp: dateStringSchema.optional(),
          metadata: entryMetadataSchema.default(() => ({
            tags: [],
            source: 'manual' as const,
          })),
        })
      )
      .min(1, 'At least one entry is required')
      .max(1000, 'Maximum 1000 entries allowed per bulk operation'),
    options: z
      .object({
        skipInvalid: z.boolean().default(true),
        validateValues: z.boolean().default(true),
        allowDuplicates: z.boolean().default(false),
      })
      .default(() => ({
        skipInvalid: true,
        validateValues: true,
        allowDuplicates: false,
      })),
  }),
});

// Bulk update entries schema
export const bulkUpdateEntriesSchema = z.object({
  body: z.object({
    updates: z
      .array(
        z.object({
          entryId: uuidSchema,
          value: entryValueSchema.optional(),
          timestamp: dateStringSchema.optional(),
          metadata: entryMetadataSchema.optional(),
        })
      )
      .min(1, 'At least one update is required')
      .max(500, 'Maximum 500 updates allowed per bulk operation'),
    options: z
      .object({
        skipInvalid: z.boolean().default(true),
        validateValues: z.boolean().default(true),
      })
      .default(() => ({
        skipInvalid: true,
        validateValues: true,
      })),
  }),
});

// Bulk delete entries schema
export const bulkDeleteEntriesSchema = z.object({
  body: z.object({
    entryIds: z
      .array(uuidSchema)
      .min(1, 'At least one entry ID is required')
      .max(500, 'Maximum 500 entries allowed per bulk delete'),
    options: z
      .object({
        skipMissing: z.boolean().default(true),
        hard: z.boolean().default(false), // Soft delete by default
      })
      .default(() => ({
        skipMissing: true,
        hard: false,
      })),
  }),
});

// Import entries schema
export const importEntriesSchema = z.object({
  body: z.object({
    source: z.enum([
      'csv',
      'json',
      'xlsx',
      'fitbit',
      'googlefit',
      'apple_health',
    ]),
    data: z.any(), // Will be validated based on source type
    metricMapping: z.record(z.string(), uuidSchema).optional(), // Map source fields to metric IDs
    options: z
      .object({
        overwrite: z.boolean().default(false),
        skipInvalid: z.boolean().default(true),
        dryRun: z.boolean().default(false),
        validateValues: z.boolean().default(true),
        defaultTimezone: z.string().optional(),
      })
      .default(() => ({
        overwrite: false,
        skipInvalid: true,
        dryRun: false,
        validateValues: true,
      })),
  }),
});

// Export entries schema
export const exportEntriesSchema = z.object({
  query: z.object({
    format: z.enum(['csv', 'json', 'xlsx']).default('json'),
    metricIds: z
      .string()
      .transform(val => val.split(',').map(id => id.trim()))
      .optional(),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    includeMetadata: z.coerce.boolean().default(true),
    includeMetrics: z.coerce.boolean().default(true),
    timezone: z.string().optional(),
  }),
});

// Entry statistics schema
export const getEntryStatsSchema = z.object({
  query: z.object({
    metricId: uuidSchema.optional(),
    metricIds: z
      .string()
      .transform(val => val.split(',').map(id => id.trim()))
      .optional(),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    period: z
      .enum(['day', 'week', 'month', 'quarter', 'year'])
      .default('month'),
    aggregation: z
      .enum(['count', 'sum', 'avg', 'min', 'max', 'median'])
      .default('count'),
    groupBy: z.enum(['day', 'week', 'month', 'metric', 'tag']).optional(),
  }),
});

// Entry search schema
export const searchEntriesSchema = z.object({
  query: z.object({
    q: z.string().min(1, 'Search query cannot be empty').max(200),
    metricIds: z
      .string()
      .transform(val => val.split(',').map(id => id.trim()))
      .optional(),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    includeMetadata: z.coerce.boolean().default(false),
    ...paginationQuerySchema.shape,
  }),
});

// Entry validation schema
export const validateEntrySchema = z.object({
  body: z.object({
    metricId: uuidSchema,
    value: entryValueSchema,
    metadata: entryMetadataSchema.optional(),
  }),
});

// Entry aggregation schema
export const aggregateEntriesSchema = z.object({
  query: z.object({
    metricId: uuidSchema,
    aggregation: z.enum([
      'count',
      'sum',
      'avg',
      'min',
      'max',
      'median',
      'mode',
    ]),
    period: z.enum(['hour', 'day', 'week', 'month', 'quarter', 'year']),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    timezone: z.string().optional(),
    fillGaps: z.coerce.boolean().default(false),
    fillValue: z.number().optional(),
  }),
});

// Entry timeline schema
export const getEntryTimelineSchema = z.object({
  query: z.object({
    metricIds: z.string().transform(val => val.split(',').map(id => id.trim())),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    resolution: z.enum(['hour', 'day', 'week', 'month']).default('day'),
    timezone: z.string().optional(),
    ...paginationQuerySchema.shape,
  }),
});

// Entry correlation schema
export const getEntryCorrelationSchema = z.object({
  query: z.object({
    metric1Id: uuidSchema,
    metric2Id: uuidSchema,
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    method: z.enum(['pearson', 'spearman', 'kendall']).default('pearson'),
    window: z.coerce.number().int().min(1).max(365).optional(), // Days window for correlation
  }),
});

// Entry trends schema
export const getEntryTrendsSchema = z.object({
  query: z.object({
    metricId: uuidSchema,
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    period: z.enum(['day', 'week', 'month', 'quarter', 'year']).default('week'),
    trendType: z
      .enum(['linear', 'polynomial', 'exponential'])
      .default('linear'),
    confidence: z.coerce.number().min(0).max(1).default(0.95),
  }),
});

// Entry patterns schema
export const getEntryPatternsSchema = z.object({
  query: z.object({
    metricId: uuidSchema,
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    patternType: z
      .enum(['daily', 'weekly', 'monthly', 'seasonal'])
      .default('weekly'),
    minOccurrences: z.coerce.number().int().min(1).default(3),
  }),
});

// Entry anomalies schema
export const getEntryAnomaliesSchema = z.object({
  query: z.object({
    metricId: uuidSchema,
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    sensitivity: z.coerce.number().min(0.1).max(5).default(2), // Standard deviations
    method: z.enum(['zscore', 'iqr', 'isolation_forest']).default('zscore'),
  }),
});

// Export types for TypeScript
export type CreateEntryInput = z.infer<typeof createEntrySchema>['body'];
export type UpdateEntryInput = z.infer<typeof updateEntrySchema>['body'];
export type ListEntriesQuery = z.infer<typeof listEntriesSchema>['query'];
export type BulkCreateEntriesInput = z.infer<
  typeof bulkCreateEntriesSchema
>['body'];
export type BulkUpdateEntriesInput = z.infer<
  typeof bulkUpdateEntriesSchema
>['body'];
export type BulkDeleteEntriesInput = z.infer<
  typeof bulkDeleteEntriesSchema
>['body'];
export type ImportEntriesInput = z.infer<typeof importEntriesSchema>['body'];
export type ExportEntriesQuery = z.infer<typeof exportEntriesSchema>['query'];
export type GetEntryStatsQuery = z.infer<typeof getEntryStatsSchema>['query'];
export type SearchEntriesQuery = z.infer<typeof searchEntriesSchema>['query'];
export type ValidateEntryInput = z.infer<typeof validateEntrySchema>['body'];
export type AggregateEntriesQuery = z.infer<
  typeof aggregateEntriesSchema
>['query'];
export type GetEntryTimelineQuery = z.infer<
  typeof getEntryTimelineSchema
>['query'];
export type GetEntryCorrelationQuery = z.infer<
  typeof getEntryCorrelationSchema
>['query'];
export type GetEntryTrendsQuery = z.infer<typeof getEntryTrendsSchema>['query'];
export type GetEntryPatternsQuery = z.infer<
  typeof getEntryPatternsSchema
>['query'];
export type GetEntryAnomaliesQuery = z.infer<
  typeof getEntryAnomaliesSchema
>['query'];

// Entry value type definitions
export type EntryValue = z.infer<typeof entryValueSchema>;
export type EntryMetadata = z.infer<typeof entryMetadataSchema>;
