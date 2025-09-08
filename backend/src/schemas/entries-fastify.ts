import { z } from 'zod';

// Base entry value schema - flexible to support different types
const entryValueSchema = z.union([
  z.number(),
  z.boolean(),
  z.string(),
  z.array(z.string()),
]);

// Metadata schemas
const locationSchema = z.object({
  latitude: z.number().min(-90).max(90),
  longitude: z.number().min(-180).max(180),
  accuracy: z.number().min(0),
  address: z.string().max(500).optional(),
});

const weatherSchema = z.object({
  condition: z.enum(['sunny', 'cloudy', 'rainy', 'snowy', 'stormy']).optional(),
  temperature: z.number().optional(),
  humidity: z.number().min(0).max(100).optional(),
});

const metadataSchema = z
  .object({
    location: locationSchema.optional(),
    mood: z
      .enum(['very_poor', 'poor', 'neutral', 'good', 'very_good'])
      .optional(),
    energy: z
      .enum(['very_low', 'low', 'moderate', 'high', 'very_high'])
      .optional(),
    stress: z
      .enum(['very_low', 'low', 'moderate', 'high', 'very_high'])
      .optional(),
    weather: weatherSchema.optional(),
    tags: z.array(z.string().max(50)).max(20).optional(),
    notes: z.string().max(1000).optional(),
    source: z.enum(['manual', 'import', 'api', 'automated']).default('manual'),
    confidence: z.number().min(0).max(1).optional(),
  })
  .optional();

// Request schemas
export const createEntryBodySchema = z.object({
  metricId: z.uuid(),
  value: entryValueSchema,
  timestamp: z.date().optional(),
  metadata: metadataSchema,
});

export const entryParamsSchema = z.object({
  entryId: z.uuid(),
});

export const updateEntryBodySchema = z.object({
  value: entryValueSchema.optional(),
  timestamp: z.date().optional(),
  metadata: metadataSchema,
});

export const listEntriesQuerySchema = z.object({
  metricId: z.uuid().optional(),
  metricIds: z.array(z.uuid()).optional(),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  tags: z.array(z.string()).optional(),
  source: z.enum(['manual', 'import', 'api', 'automated']).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  sortBy: z
    .enum(['timestamp', 'createdAt', 'updatedAt', 'value'])
    .default('timestamp'),
  sortOrder: z.enum(['asc', 'desc']).default('desc'),
  includeMetadata: z.coerce.boolean().default(false),
  minConfidence: z.coerce.number().min(0).max(1).optional(),
});

export const bulkCreateEntriesBodySchema = z.object({
  entries: z
    .array(
      z.object({
        metricId: z.uuid(),
        value: entryValueSchema,
        timestamp: z.date().optional(),
        metadata: metadataSchema,
      })
    )
    .min(1)
    .max(1000),
  options: z
    .object({
      skipInvalid: z.boolean().default(true),
      validateValues: z.boolean().default(true),
      allowDuplicates: z.boolean().default(false),
    })
    .optional(),
});

export const bulkUpdateEntriesBodySchema = z.object({
  updates: z
    .array(
      z.object({
        entryId: z.uuid(),
        value: entryValueSchema.optional(),
        timestamp: z.date().optional(),
        metadata: metadataSchema,
      })
    )
    .min(1)
    .max(500),
  options: z
    .object({
      skipInvalid: z.boolean().default(true),
      validateValues: z.boolean().default(true),
    })
    .optional(),
});

export const bulkDeleteEntriesBodySchema = z.object({
  entryIds: z.array(z.uuid()).min(1).max(500),
  options: z
    .object({
      skipMissing: z.boolean().default(true),
      hard: z.boolean().default(false),
    })
    .optional(),
});

export const validateEntryBodySchema = z.object({
  metricId: z.uuid(),
  value: entryValueSchema,
  metadata: metadataSchema,
});

export const entryStatsQuerySchema = z.object({
  metricId: z.uuid().optional(),
  metricIds: z.array(z.string()).optional(),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  period: z.enum(['day', 'week', 'month', 'quarter', 'year']).default('month'),
  aggregation: z
    .enum(['count', 'sum', 'avg', 'min', 'max', 'median'])
    .default('count'),
  groupBy: z.enum(['day', 'week', 'month', 'metric', 'tag']).optional(),
});

export const aggregateEntriesQuerySchema = z.object({
  metricId: z.uuid(),
  aggregation: z.enum(['count', 'sum', 'avg', 'min', 'max', 'median']),
  period: z.enum(['hour', 'day', 'week', 'month', 'quarter', 'year']),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  timezone: z.string().default('UTC'),
  fillGaps: z.coerce.boolean().default(false),
});

export const entryTimelineQuerySchema = z.object({
  metricIds: z.array(z.string()),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  resolution: z.enum(['hour', 'day', 'week', 'month']).default('day'),
  timezone: z.string().default('UTC'),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

export const searchEntriesQuerySchema = z.object({
  q: z.string().min(1).max(200),
  metricIds: z.array(z.string()).optional(),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  includeMetadata: z.coerce.boolean().default(false),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

export const entryCorrelationQuerySchema = z.object({
  metric1Id: z.uuid(),
  metric2Id: z.uuid(),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  method: z.enum(['pearson', 'spearman', 'kendall']).default('pearson'),
  window: z.coerce.number().int().min(1).max(365).optional(),
});

// Response schemas
export const entryResponseSchema = z.object({
  id: z.uuid(),
  userId: z.uuid(),
  metricId: z.uuid(),
  value: entryValueSchema,
  timestamp: z.date(),
  metadata: z.record(z.string(), z.any()),
  createdAt: z.date(),
  updatedAt: z.date(),
});

export const entriesListResponseSchema = z.object({
  entries: z.array(entryResponseSchema),
  total: z.number(),
  hasMore: z.boolean(),
  pagination: z.object({
    page: z.number(),
    limit: z.number(),
    total: z.number(),
    totalPages: z.number(),
    hasNext: z.boolean(),
    hasPrev: z.boolean(),
  }),
});

export const bulkCreateResultSchema = z.object({
  created: z.array(entryResponseSchema),
  failed: z.array(
    z.object({
      index: z.number(),
      error: z.string(),
    })
  ),
  summary: z.object({
    total: z.number(),
    created: z.number(),
    failed: z.number(),
  }),
});

export const bulkUpdateResultSchema = z.object({
  updated: z.array(entryResponseSchema),
  failed: z.array(
    z.object({
      index: z.number(),
      error: z.string(),
    })
  ),
  summary: z.object({
    total: z.number(),
    updated: z.number(),
    failed: z.number(),
  }),
});

export const bulkDeleteResultSchema = z.object({
  deleted: z.number(),
  failed: z.array(
    z.object({
      entryId: z.uuid(),
      error: z.string(),
    })
  ),
  summary: z.object({
    total: z.number(),
    deleted: z.number(),
    failed: z.number(),
  }),
});

export const validateEntryResponseSchema = z.object({
  isValid: z.boolean(),
  error: z.string().nullable(),
  normalizedValue: entryValueSchema.optional(),
});

export const entryStatsResponseSchema = z.object({
  count: z.number(),
  sum: z.number().optional(),
  avg: z.number().optional(),
  min: z.number().optional(),
  max: z.number().optional(),
  median: z.number().optional(),
  variance: z.number().optional(),
  stdDev: z.number().optional(),
  period: z.object({
    start: z.date().nullable(),
    end: z.date().nullable(),
  }),
});

export const aggregatedDataResponseSchema = z.object({
  data: z.array(
    z.object({
      period: z.string(),
      value: z.number(),
      count: z.number(),
    })
  ),
  summary: z.object({
    metricId: z.uuid(),
    aggregation: z.string(),
    period: z.string(),
    totalPeriods: z.number(),
    dateRange: z.object({
      from: z.date().nullable(),
      to: z.date().nullable(),
    }),
  }),
});

export const timelineResponseSchema = z.object({
  timeline: z.array(
    z.object({
      timestamp: z.date(),
      entries: z.array(
        z.object({
          metricId: z.uuid(),
          value: entryValueSchema,
          metadata: z.record(z.string(), z.any()).optional(),
        })
      ),
    })
  ),
  pagination: z.object({
    page: z.number(),
    limit: z.number(),
    total: z.number(),
    hasMore: z.boolean(),
  }),
});

export const searchResultsResponseSchema = z.object({
  entries: z.array(entryResponseSchema),
  pagination: z.object({
    page: z.number(),
    limit: z.number(),
    total: z.number(),
    hasMore: z.boolean(),
  }),
  query: z.object({
    searchTerm: z.string(),
    filters: z.record(z.string(), z.any()),
  }),
});

export const correlationResponseSchema = z.object({
  correlation: z.number().min(-1).max(1),
  pValue: z.number().min(0).max(1),
  sampleSize: z.number(),
  method: z.string(),
  interpretation: z.object({
    strength: z.enum([
      'very weak',
      'weak',
      'moderate',
      'strong',
      'very strong',
    ]),
    direction: z.enum(['positive', 'negative', 'none']),
    significant: z.boolean(),
  }),
});

export const errorResponseSchema = z.object({
  error: z.string(),
  message: z.string(),
});
