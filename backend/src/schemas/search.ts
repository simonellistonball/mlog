import { z } from 'zod';
import { 
  uuidSchema, 
  nameSchema, 
  descriptionSchema, 
  paginationQuerySchema,
  dateStringSchema 
} from './common';

/**
 * Search-related validation schemas
 */

// Search filters schema
export const searchFiltersSchema = z.object({
  query: z.string().max(500, 'Search query must not exceed 500 characters').optional(),
  metricIds: z.array(uuidSchema).max(50, 'Maximum 50 metric IDs allowed').optional(),
  tags: z.array(z.string().max(50)).max(20, 'Maximum 20 tags allowed').optional(),
  dateFrom: dateStringSchema.optional(),
  dateTo: dateStringSchema.optional(),
  metricTypes: z.array(z.enum(['NUMBER', 'SCALE', 'BOOLEAN', 'TEXT', 'DURATION', 'CHOICE'])).optional(),
  categories: z.array(z.string().max(50)).optional(),
  valueRange: z.object({
    min: z.number().optional(),
    max: z.number().optional(),
  }).optional(),
  confidence: z.object({
    min: z.number().min(0).max(1).optional(),
    max: z.number().min(0).max(1).optional(),
  }).refine(data => !data.min || !data.max || data.min <= data.max, {
    message: 'Minimum confidence must be less than or equal to maximum confidence'
  }).optional(),
  sources: z.array(z.enum(['manual', 'import', 'api', 'automated'])).optional(),
  hasLocation: z.boolean().optional(),
  hasNotes: z.boolean().optional(),
});

// Search options schema
export const searchOptionsSchema = z.object({
  limit: z.number().int().min(1).max(100).default(50),
  offset: z.number().int().min(0).default(0),
  sortBy: z.enum(['relevance', 'timestamp', 'createdAt']).default('relevance'),
  sortOrder: z.enum(['asc', 'desc']).default('desc'),
  includeMetadata: z.boolean().default(false),
  fuzzySearch: z.boolean().default(false),
  highlightTerms: z.boolean().default(false),
});

// Basic search schema
export const basicSearchSchema = z.object({
  query: z.object({
    q: z.string().min(1, 'Search query cannot be empty').max(500, 'Search query must not exceed 500 characters').optional(),
    metricIds: z.string().transform(val => val.split(',').map(id => id.trim())).optional(),
    tags: z.string().transform(val => val.split(',').map(tag => tag.trim())).optional(),
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    metricTypes: z.string().transform(val => val.split(',').map(type => type.trim())).optional(),
    categories: z.string().transform(val => val.split(',').map(cat => cat.trim())).optional(),
    minValue: z.coerce.number().optional(),
    maxValue: z.coerce.number().optional(),
    minConfidence: z.coerce.number().min(0).max(1).optional(),
    maxConfidence: z.coerce.number().min(0).max(1).optional(),
    sources: z.string().transform(val => val.split(',').map(src => src.trim())).optional(),
    hasLocation: z.coerce.boolean().optional(),
    hasNotes: z.coerce.boolean().optional(),
    sortBy: z.enum(['relevance', 'timestamp', 'createdAt']).default('relevance'),
    sortOrder: z.enum(['asc', 'desc']).default('desc'),
    includeMetadata: z.coerce.boolean().default(false),
    fuzzySearch: z.coerce.boolean().default(false),
    highlightTerms: z.coerce.boolean().default(false),
    ...paginationQuerySchema.shape,
  }),
});

// Advanced search schema
export const advancedSearchSchema = z.object({
  body: z.object({
    filters: searchFiltersSchema,
    options: searchOptionsSchema,
  }),
});

// Save search schema
export const saveSearchSchema = z.object({
  body: z.object({
    name: nameSchema,
    description: descriptionSchema,
    filters: searchFiltersSchema,
    options: searchOptionsSchema,
    isPublic: z.boolean().default(false),
  }),
});

// Update saved search schema
export const updateSavedSearchSchema = z.object({
  params: z.object({
    searchId: uuidSchema,
  }),
  body: z.object({
    name: nameSchema.optional(),
    description: descriptionSchema,
    filters: searchFiltersSchema.optional(),
    options: searchOptionsSchema.optional(),
    isPublic: z.boolean().optional(),
  }).refine(data => Object.keys(data).length > 0, {
    message: 'At least one field must be provided for update'
  }),
});

// Get saved search schema
export const getSavedSearchSchema = z.object({
  params: z.object({
    searchId: uuidSchema,
  }),
});

// Execute saved search schema
export const executeSavedSearchSchema = z.object({
  params: z.object({
    searchId: uuidSchema,
  }),
  query: z.object({
    ...searchOptionsSchema.shape,
    overrideFilters: z.string().transform(val => {
      try {
        return JSON.parse(val);
      } catch {
        return {};
      }
    }).optional(),
  }),
});

// Delete saved search schema
export const deleteSavedSearchSchema = z.object({
  params: z.object({
    searchId: uuidSchema,
  }),
});

// Search suggestions schema
export const searchSuggestionsSchema = z.object({
  query: z.object({
    q: z.string().min(1, 'Query parameter is required').max(100),
    type: z.enum(['tags', 'values', 'notes', 'all']).default('all'),
    limit: z.coerce.number().int().min(1).max(20).default(10),
  }),
});

// Search analytics schema
export const searchAnalyticsSchema = z.object({
  body: z.object({
    queryText: z.string().max(500).optional(),
    filters: searchFiltersSchema.optional(),
    resultsCount: z.number().int().min(0),
    searchTimeMs: z.number().int().min(0),
    clickedResultId: uuidSchema.optional(),
    clickedPosition: z.number().int().min(0).optional(),
    sessionId: z.string().max(255).optional(),
  }),
});

// Get search analytics schema
export const getSearchAnalyticsSchema = z.object({
  query: z.object({
    dateFrom: dateStringSchema.optional(),
    dateTo: dateStringSchema.optional(),
    aggregation: z.enum(['day', 'week', 'month']).default('day'),
    ...paginationQuerySchema.shape,
  }),
});

// Tag suggestions schema
export const tagSuggestionsSchema = z.object({
  query: z.object({
    partial: z.string().min(1, 'Partial tag is required').max(50),
    limit: z.coerce.number().int().min(1).max(20).default(10),
  }),
});

// Popular searches schema
export const popularSearchesSchema = z.object({
  query: z.object({
    period: z.enum(['day', 'week', 'month', 'all']).default('week'),
    limit: z.coerce.number().int().min(1).max(20).default(10),
  }),
});

// Search by date range schema
export const searchByDateRangeSchema = z.object({
  query: z.object({
    dateFrom: dateStringSchema,
    dateTo: dateStringSchema,
    metricIds: z.string().transform(val => val.split(',').map(id => id.trim())).optional(),
    includeMetadata: z.coerce.boolean().default(false),
    ...paginationQuerySchema.shape,
  }),
});

// Search by tags schema
export const searchByTagsSchema = z.object({
  query: z.object({
    tags: z.string().transform(val => val.split(',').map(tag => tag.trim())),
    matchAll: z.coerce.boolean().default(false), // true = AND, false = OR
    includeMetadata: z.coerce.boolean().default(false),
    ...paginationQuerySchema.shape,
  }),
});

// Search facets schema
export const searchFacetsSchema = z.object({
  query: z.object({
    baseFilters: z.string().transform(val => {
      try {
        return JSON.parse(val);
      } catch {
        return {};
      }
    }).optional(),
  }),
});

// Export types for TypeScript
export type SearchFilters = z.infer<typeof searchFiltersSchema>;
export type SearchOptions = z.infer<typeof searchOptionsSchema>;
export type BasicSearchQuery = z.infer<typeof basicSearchSchema>['query'];
export type AdvancedSearchInput = z.infer<typeof advancedSearchSchema>['body'];
export type SaveSearchInput = z.infer<typeof saveSearchSchema>['body'];
export type UpdateSavedSearchInput = z.infer<typeof updateSavedSearchSchema>['body'];
export type ExecuteSavedSearchQuery = z.infer<typeof executeSavedSearchSchema>['query'];
export type SearchSuggestionsQuery = z.infer<typeof searchSuggestionsSchema>['query'];
export type SearchAnalyticsInput = z.infer<typeof searchAnalyticsSchema>['body'];
export type GetSearchAnalyticsQuery = z.infer<typeof getSearchAnalyticsSchema>['query'];
export type TagSuggestionsQuery = z.infer<typeof tagSuggestionsSchema>['query'];
export type PopularSearchesQuery = z.infer<typeof popularSearchesSchema>['query'];
export type SearchByDateRangeQuery = z.infer<typeof searchByDateRangeSchema>['query'];
export type SearchByTagsQuery = z.infer<typeof searchByTagsSchema>['query'];
export type SearchFacetsQuery = z.infer<typeof searchFacetsSchema>['query'];